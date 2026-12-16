import { Injectable } from '@nestjs/common';
import { InjectDataSource } from '@nestjs/typeorm';
import * as fs from 'node:fs';
import * as path from 'node:path';
import { DataSource, MoreThan } from 'typeorm';
import { CONFIG } from '../configuracoes/configuracoes.catalogo';
import { ConfiguracoesService } from '../configuracoes/configuracoes.service';
import { Jogador } from '../jogadores/jogador.entity';
import { LimiteIaService } from '../perguntas/limite-ia.service';
import { Pergunta } from '../perguntas/pergunta.entity';
import { Professor } from '../professores/professor.entity';
import { Progresso } from '../progresso/progresso.entity';
import { Sala } from '../salas/sala.entity';

const INICIADO_EM = new Date();

let versaoEmCache: string | undefined;

/** Versao do package.json da API (lida uma vez). */
export function obterVersaoApi(): string {
  if (versaoEmCache === undefined) {
    const candidatos = [
      path.resolve(process.cwd(), 'package.json'),
      path.resolve(__dirname, '..', '..', '..', 'package.json'),
      path.resolve(__dirname, '..', '..', 'package.json'),
    ];
    versaoEmCache = 'desconhecida';
    for (const candidato of candidatos) {
      try {
        const pacote = JSON.parse(fs.readFileSync(candidato, 'utf8')) as {
          name?: string;
          version?: string;
        };
        if (pacote.name === 'jornada-api' && pacote.version) {
          versaoEmCache = pacote.version;
          break;
        }
      } catch {
        // Tenta o proximo caminho.
      }
    }
  }
  return versaoEmCache;
}

@Injectable()
export class AdminService {
  constructor(
    @InjectDataSource() private readonly dataSource: DataSource,
    private readonly configuracoes: ConfiguracoesService,
    private readonly limiteIa: LimiteIaService,
  ) {}

  async instanciaPublica() {
    return {
      nome: await this.configuracoes.obter(CONFIG.INSTANCIA_NOME),
      ambiente: await this.configuracoes.obter(CONFIG.INSTANCIA_AMBIENTE),
      versao: obterVersaoApi(),
      autenticacao: await this.configuracoes.modoAutenticacao(),
    };
  }

  async status() {
    const agora = Date.now();
    const repo = <T extends object>(entidade: new () => T) =>
      this.dataSource.getRepository(entidade);
    const desde = (ms: number) => MoreThan(new Date(agora - ms));

    const respostasRecentes = await repo(Progresso)
      .createQueryBuilder('progresso')
      .select('COUNT(DISTINCT progresso.jogadorId)', 'total')
      .where('progresso.criadoEm > :desde', {
        desde: new Date(agora - 15 * 60 * 1000),
      })
      .getRawOne<{ total: string | number }>();

    return {
      instancia: await this.instanciaPublica(),
      servidor: {
        iniciadoEm: INICIADO_EM,
        tempoNoArSegundos: Math.round(process.uptime()),
        node: process.version,
        banco:
          this.dataSource.options.type === 'postgres' ? 'PostgreSQL' : 'SQLite',
        memoriaMb: Math.round(process.memoryUsage().rss / 1024 / 1024),
      },
      contagens: {
        professores: await repo(Professor).count(),
        salas: await repo(Sala).count(),
        perguntasAtivas: await repo(Pergunta).count({ where: { ativa: true } }),
        jogadores: await repo(Jogador).count(),
        alunosJogandoAgora: Number(respostasRecentes?.total ?? 0),
        respostas24h: await repo(Progresso).count({
          where: { criadoEm: desde(24 * 60 * 60 * 1000) },
        }),
        geracoesIa24h: await this.limiteIa.contarUltimas24h(),
      },
    };
  }
}
