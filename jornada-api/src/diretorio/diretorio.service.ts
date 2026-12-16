import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { AuditoriaService } from '../configuracoes/auditoria.service';
import { SalvarEscolaDto } from './dto/salvar-escola.dto';
import { SalvarInstanciaDto } from './dto/salvar-instancia.dto';
import { Escola } from './escola.entity';
import { InstanciaServidor } from './instancia-servidor.entity';

export type EscolaResolvida = { slug: string; nome: string; apiUrl: string };

export type SaudeInstancia = {
  id: number;
  nome: string;
  url: string;
  ok: boolean;
  ms: number | null;
  detalhe: string;
};

const TEMPO_PING_MS = 5_000;

/**
 * Diretorio central: qual servidor atende cada escola. O jogo Web consulta
 * /diretorio/escolas/:slug uma vez e passa a falar direto com o servidor da escola.
 */
@Injectable()
export class DiretorioService {
  constructor(
    @InjectRepository(Escola)
    private readonly escolas: Repository<Escola>,
    @InjectRepository(InstanciaServidor)
    private readonly instancias: Repository<InstanciaServidor>,
    private readonly auditoria: AuditoriaService,
  ) {}

  async resolverEscola(slug: string): Promise<EscolaResolvida> {
    const escola = await this.escolas.findOne({
      where: { slug: slug.trim().toLowerCase(), ativo: true },
      relations: ['instancia'],
    });
    if (!escola?.instancia?.ativo) {
      throw new NotFoundException('Escola nao encontrada.');
    }
    return {
      slug: escola.slug,
      nome: escola.nome,
      apiUrl: escola.instancia.url,
    };
  }

  listarInstancias(): Promise<InstanciaServidor[]> {
    return this.instancias.find({ order: { nome: 'ASC' } });
  }

  listarEscolas(): Promise<Escola[]> {
    return this.escolas.find({
      order: { nome: 'ASC' },
      relations: ['instancia'],
    });
  }

  async salvarInstancia(
    dto: SalvarInstanciaDto,
    professorId: number,
    id?: number,
  ): Promise<InstanciaServidor> {
    const atual = id
      ? await this.exigirInstancia(id)
      : this.instancias.create();
    const nome = dto.nome.trim();
    const repetida = await this.instancias.findOne({ where: { nome } });
    if (repetida && repetida.id !== atual.id) {
      throw new ConflictException('Ja existe um servidor com este nome.');
    }
    Object.assign(atual, {
      nome,
      url: dto.url.trim().replace(/\/+$/, ''),
      ambiente: dto.ambiente ?? atual.ambiente ?? 'producao',
      ativo: dto.ativo ?? atual.ativo ?? true,
    });
    const salva = await this.instancias.save(atual);
    await this.auditoria.registrar(
      professorId,
      id ? 'instancia.editar' : 'instancia.criar',
      `${salva.nome} (${salva.url})`,
    );
    return salva;
  }

  async removerInstancia(id: number, professorId: number): Promise<void> {
    const instancia = await this.exigirInstancia(id);
    const emUso = await this.escolas.count({ where: { instanciaId: id } });
    if (emUso > 0) {
      throw new BadRequestException(
        'Este servidor ainda atende escolas. Mova as escolas antes de remove-lo.',
      );
    }
    await this.instancias.delete(id);
    await this.auditoria.registrar(
      professorId,
      'instancia.remover',
      instancia.nome,
    );
  }

  async salvarEscola(
    dto: SalvarEscolaDto,
    professorId: number,
    id?: number,
  ): Promise<Escola> {
    const atual = id ? await this.exigirEscola(id) : this.escolas.create();
    await this.exigirInstancia(dto.instanciaId);
    const slug = dto.slug.trim().toLowerCase();
    const repetida = await this.escolas.findOne({ where: { slug } });
    if (repetida && repetida.id !== atual.id) {
      throw new ConflictException('Ja existe uma escola com este codigo.');
    }
    Object.assign(atual, {
      slug,
      nome: dto.nome.trim(),
      instanciaId: dto.instanciaId,
      ativo: dto.ativo ?? atual.ativo ?? true,
      contato: dto.contato?.trim() || null,
    });
    const salva = await this.escolas.save(atual);
    await this.auditoria.registrar(
      professorId,
      id ? 'escola.editar' : 'escola.criar',
      `${salva.slug} -> servidor ${salva.instanciaId}`,
    );
    return this.exigirEscola(salva.id);
  }

  async removerEscola(id: number, professorId: number): Promise<void> {
    const escola = await this.exigirEscola(id);
    await this.escolas.delete(id);
    await this.auditoria.registrar(professorId, 'escola.remover', escola.slug);
  }

  async exigirEscola(id: number): Promise<Escola> {
    const escola = await this.escolas.findOne({
      where: { id },
      relations: ['instancia'],
    });
    if (!escola) {
      throw new NotFoundException('Escola nao encontrada.');
    }
    return escola;
  }

  async verificarSaude(): Promise<SaudeInstancia[]> {
    const lista = await this.instancias.find({ order: { nome: 'ASC' } });
    return Promise.all(lista.map((instancia) => this.pingar(instancia)));
  }

  private async pingar(instancia: InstanciaServidor): Promise<SaudeInstancia> {
    const base = { id: instancia.id, nome: instancia.nome, url: instancia.url };
    const inicio = Date.now();
    try {
      const resposta = await fetch(`${instancia.url}/instancia`, {
        signal: AbortSignal.timeout(TEMPO_PING_MS),
      });
      const ms = Date.now() - inicio;
      if (!resposta.ok) {
        return { ...base, ok: false, ms, detalhe: `HTTP ${resposta.status}` };
      }
      const corpo = (await resposta.json().catch(() => ({}))) as {
        nome?: string;
        versao?: string;
      };
      return {
        ...base,
        ok: true,
        ms,
        detalhe:
          [corpo.nome, corpo.versao && `versao ${corpo.versao}`]
            .filter(Boolean)
            .join(' - ') || 'respondendo',
      };
    } catch (erro) {
      const tempoEsgotado =
        erro instanceof Error && erro.name === 'TimeoutError';
      return {
        ...base,
        ok: false,
        ms: null,
        detalhe: tempoEsgotado ? 'sem resposta em 5 s' : 'inacessivel',
      };
    }
  }

  private async exigirInstancia(id: number): Promise<InstanciaServidor> {
    const instancia = await this.instancias.findOne({ where: { id } });
    if (!instancia) {
      throw new NotFoundException('Servidor nao encontrado.');
    }
    return instancia;
  }
}
