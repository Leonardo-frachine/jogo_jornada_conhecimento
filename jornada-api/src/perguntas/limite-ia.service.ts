import { HttpException, HttpStatus, Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { MoreThan, Repository } from 'typeorm';
import { CONFIG } from '../configuracoes/configuracoes.catalogo';
import { ConfiguracoesService } from '../configuracoes/configuracoes.service';
import { UsoIa } from './uso-ia.entity';

const JANELA_MS = 24 * 60 * 60 * 1000;

/**
 * Limite de geracoes por IA por professor numa janela movel de 24 horas.
 * O professor e o dono da sala, entao o limite vale tambem para clientes sem token.
 */
@Injectable()
export class LimiteIaService {
  constructor(
    @InjectRepository(UsoIa)
    private readonly repositorio: Repository<UsoIa>,
    private readonly configuracoes: ConfiguracoesService,
  ) {}

  async garantirDisponivel(professorId: number): Promise<void> {
    const limite = await this.configuracoes.obterInteiro(CONFIG.IA_LIMITE_24H);
    if (limite <= 0) {
      return;
    }
    const usadas = await this.contarUltimas24h(professorId);
    if (usadas >= limite) {
      throw new HttpException(
        `Limite de ${limite} geracoes por IA em 24 horas atingido. Tente mais tarde ou peca ao administrador para ajustar o limite.`,
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }
  }

  async registrar(
    professorId: number,
    salaId: number,
    quantidadePerguntas: number,
  ): Promise<void> {
    await this.repositorio.insert({ professorId, salaId, quantidadePerguntas });
  }

  contarUltimas24h(professorId?: number): Promise<number> {
    return this.repositorio.count({
      where: {
        ...(professorId ? { professorId } : {}),
        criadoEm: MoreThan(new Date(Date.now() - JANELA_MS)),
      },
    });
  }
}
