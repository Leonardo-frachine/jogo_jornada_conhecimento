import {
  BadRequestException,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { AuditoriaService } from './auditoria.service';
import { cifrar, cofreDisponivel, decifrar, mascarar } from './cofre';
import { Configuracao } from './configuracao.entity';
import {
  CATALOGO,
  CONFIG,
  obterDefinicao,
  type ChaveConfiguracao,
  type DefinicaoConfiguracao,
} from './configuracoes.catalogo';

export type OrigemValor = 'painel' | 'servidor' | 'padrao';

export type ConfiguracaoParaPainel = Omit<
  DefinicaoConfiguracao,
  'env' | 'padraoTexto'
> & {
  valor: string;
  origem: OrigemValor;
  configurado: boolean;
  atualizadoEm: Date | null;
};

type ValorResolvido = { valor: string; origem: OrigemValor };

const TEMPO_CACHE_MS = 30_000;

/**
 * Le e grava as configuracoes tecnicas da instancia.
 * Ordem de precedencia: valor salvo pelo painel > variavel de ambiente > padrao do catalogo.
 */
@Injectable()
export class ConfiguracoesService {
  private readonly logger = new Logger(ConfiguracoesService.name);
  private cache: {
    linhas: Map<string, Configuracao>;
    expiraEm: number;
  } | null = null;

  constructor(
    @InjectRepository(Configuracao)
    private readonly repositorio: Repository<Configuracao>,
    private readonly auditoria: AuditoriaService,
  ) {}

  async obter(chave: ChaveConfiguracao): Promise<string> {
    return (await this.resolver(chave)).valor;
  }

  async obterBooleano(chave: ChaveConfiguracao): Promise<boolean> {
    return (await this.obter(chave)).trim().toLowerCase() === 'true';
  }

  async obterInteiro(chave: ChaveConfiguracao): Promise<number> {
    const valor = Number.parseInt(await this.obter(chave), 10);
    return Number.isFinite(valor) ? valor : 0;
  }

  async modoAutenticacao(): Promise<'transicao' | 'obrigatorio'> {
    return (await this.obter(CONFIG.AUTH_MODO)) === 'obrigatorio'
      ? 'obrigatorio'
      : 'transicao';
  }

  async listarParaPainel(): Promise<ConfiguracaoParaPainel[]> {
    const linhas = await this.carregar();
    const lista: ConfiguracaoParaPainel[] = [];
    for (const definicao of CATALOGO) {
      // A variavel de ambiente e a expressao de validacao ficam so no servidor.
      const publica = {
        chave: definicao.chave,
        grupo: definicao.grupo,
        titulo: definicao.titulo,
        descricao: definicao.descricao,
        tipo: definicao.tipo,
        padrao: definicao.padrao,
        opcoes: definicao.opcoes,
        minimo: definicao.minimo,
        maximo: definicao.maximo,
        tamanhoMaximo: definicao.tamanhoMaximo,
      };
      const resolvido = await this.resolver(
        definicao.chave as ChaveConfiguracao,
      );
      lista.push({
        ...publica,
        valor:
          definicao.tipo === 'segredo'
            ? mascarar(resolvido.valor)
            : resolvido.valor,
        origem: resolvido.origem,
        configurado: resolvido.valor !== '',
        atualizadoEm: linhas.get(definicao.chave)?.atualizadoEm ?? null,
      });
    }
    return lista;
  }

  async definir(
    chave: string,
    valorInformado: unknown,
    professorId: number,
  ): Promise<ConfiguracaoParaPainel> {
    const definicao = this.exigirDefinicao(chave);
    const valor = this.validar(definicao, valorInformado);
    const linha = this.repositorio.create({
      chave,
      valor: definicao.tipo === 'segredo' ? this.cifrarSegredo(valor) : valor,
      criptografado: definicao.tipo === 'segredo',
      atualizadoPor: professorId,
    });
    await this.repositorio.save(linha);
    this.cache = null;
    await this.auditoria.registrar(professorId, 'configuracao.definir', chave);
    return this.itemDoPainel(chave);
  }

  async restaurar(
    chave: string,
    professorId: number,
  ): Promise<ConfiguracaoParaPainel> {
    this.exigirDefinicao(chave);
    await this.repositorio.delete({ chave });
    this.cache = null;
    await this.auditoria.registrar(
      professorId,
      'configuracao.restaurar',
      chave,
    );
    return this.itemDoPainel(chave);
  }

  private async itemDoPainel(chave: string): Promise<ConfiguracaoParaPainel> {
    const item = (await this.listarParaPainel()).find((c) => c.chave === chave);
    if (!item) {
      throw new NotFoundException('Configuracao nao encontrada.');
    }
    return item;
  }

  private async resolver(chave: ChaveConfiguracao): Promise<ValorResolvido> {
    const definicao = this.exigirDefinicao(chave);
    const linha = (await this.carregar()).get(chave);
    if (linha) {
      const valor = linha.criptografado ? decifrar(linha.valor) : linha.valor;
      if (valor !== undefined) {
        return { valor, origem: 'painel' };
      }
      this.logger.warn(
        `Nao foi possivel decifrar "${chave}". A chave mestra mudou? Usando o valor do servidor.`,
      );
    }
    const doAmbiente = definicao.env
      ? process.env[definicao.env]?.trim()
      : undefined;
    if (doAmbiente) {
      return { valor: doAmbiente, origem: 'servidor' };
    }
    return { valor: definicao.padrao, origem: 'padrao' };
  }

  private async carregar(): Promise<Map<string, Configuracao>> {
    if (this.cache && this.cache.expiraEm > Date.now()) {
      return this.cache.linhas;
    }
    const linhas = new Map(
      (await this.repositorio.find()).map((linha) => [linha.chave, linha]),
    );
    this.cache = { linhas, expiraEm: Date.now() + TEMPO_CACHE_MS };
    return linhas;
  }

  private exigirDefinicao(chave: string): DefinicaoConfiguracao {
    const definicao = obterDefinicao(chave);
    if (!definicao) {
      throw new NotFoundException('Configuracao desconhecida.');
    }
    return definicao;
  }

  private cifrarSegredo(valor: string): string {
    if (!cofreDisponivel()) {
      throw new BadRequestException(
        'Configure CONFIG_MASTER_KEY (ou JWT_SECRET) no servidor antes de salvar segredos.',
      );
    }
    return cifrar(valor);
  }

  private validar(definicao: DefinicaoConfiguracao, entrada: unknown): string {
    const invalido = (motivo: string) =>
      new BadRequestException(`${definicao.titulo}: ${motivo}`);

    switch (definicao.tipo) {
      case 'booleano':
        if (typeof entrada === 'boolean') {
          return String(entrada);
        }
        if (entrada === 'true' || entrada === 'false') {
          return entrada;
        }
        throw invalido('use verdadeiro ou falso.');
      case 'inteiro': {
        const numero = Number(entrada);
        if (
          !Number.isInteger(numero) ||
          numero < (definicao.minimo ?? 0) ||
          numero > (definicao.maximo ?? Number.MAX_SAFE_INTEGER)
        ) {
          throw invalido(
            `informe um numero inteiro entre ${definicao.minimo ?? 0} e ${definicao.maximo}.`,
          );
        }
        return String(numero);
      }
      case 'opcao':
        if (
          typeof entrada === 'string' &&
          definicao.opcoes?.includes(entrada)
        ) {
          return entrada;
        }
        throw invalido(
          `escolha uma destas opcoes: ${definicao.opcoes?.join(', ')}.`,
        );
      case 'texto':
      case 'segredo': {
        const texto = typeof entrada === 'string' ? entrada.trim() : '';
        if (!texto) {
          throw invalido('informe um valor.');
        }
        if (/[\r\n]/.test(texto)) {
          throw invalido('nao pode ter quebra de linha.');
        }
        if (definicao.tamanhoMaximo && texto.length > definicao.tamanhoMaximo) {
          throw invalido(
            `use no maximo ${definicao.tamanhoMaximo} caracteres.`,
          );
        }
        if (definicao.padraoTexto && !definicao.padraoTexto.test(texto)) {
          throw invalido('formato invalido.');
        }
        return texto;
      }
    }
  }
}
