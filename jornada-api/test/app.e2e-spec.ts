import { Test, TestingModule } from '@nestjs/testing';
import { INestApplication } from '@nestjs/common';
import request from 'supertest';
import { App } from 'supertest/types';
import * as XLSX from 'xlsx';
import { getRepositoryToken } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { Professor } from '../src/professores/professor.entity';
import { configureApp } from '../src/app.config';
import { AppModule } from '../src/app.module';

describe('AppController (e2e)', () => {
  let app: INestApplication<App>;
  let professorId: number;
  let adminToken: string;
  let salaId: number;
  const originalIaEnabled = process.env.IA_ENABLED;
  const originalGeminiApiKey = process.env.GEMINI_API_KEY;

  beforeAll(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleFixture.createNestApplication();
    configureApp(app);
    await app.init();

    const professorResponse = await request(app.getHttpServer())
      .post('/professores/cadastro')
      .send({
        nome: 'Professora E2E',
        email: 'professora-e2e@example.com',
        senha: 'senha-segura',
      })
      .expect(201);
    const professorBody = professorResponse.body as {
      professor: { id: number };
    };
    professorId = professorBody.professor.id;

    // Rotas globais de progresso sao exclusivas de administradores.
    await app
      .get<Repository<Professor>>(getRepositoryToken(Professor))
      .update(professorId, { papel: 'admin' });
    const loginResponse = await request(app.getHttpServer())
      .post('/professores/login')
      .send({ email: 'professora-e2e@example.com', senha: 'senha-segura' })
      .expect(201);
    adminToken = (loginResponse.body as { token: string }).token;
    const salaResponse = await request(app.getHttpServer())
      .post('/salas')
      .send({ professorId, nome: 'Sala E2E' })
      .expect(201);
    const salaBody = salaResponse.body as { sala: { id: number } };
    salaId = salaBody.sala.id;
  });

  afterEach(() => {
    process.env.IA_ENABLED = originalIaEnabled;
    process.env.GEMINI_API_KEY = originalGeminiApiKey;
  });

  it('/ (GET)', () => {
    return request(app.getHttpServer())
      .get('/')
      .expect(200)
      .expect(/API do Jornada do Conhecimento esta rodando/);
  });

  it('valida parametros numericos antes de consultar o banco', () => {
    return request(app.getHttpServer()).get('/jogadores/abc').expect(400);
  });

  it('registra jogador, pergunta, progresso e relatorio sem inconsistir pontuacao', async () => {
    const jogadorResponse = await request(app.getHttpServer())
      .post('/jogadores')
      .send({ nome: '  Ana Teste  ', salaId })
      .expect(201);

    const jogador = jogadorResponse.body as { id: number; nome: string };
    expect(jogador.nome).toBe('Ana Teste');

    const perguntaResponse = await request(app.getHttpServer())
      .post('/perguntas')
      .send({
        salaId,
        titulo: 'Godot',
        enunciado: 'Qual linguagem e usada na Godot?',
        alternativaA: 'Python',
        alternativaB: 'GDScript',
        alternativaC: 'Java',
        alternativaD: 'PHP',
        respostaCorreta: 'b',
        dificuldade: '2',
        pontuacao: 250,
        tempoLimite: 30,
      })
      .expect(201);

    const pergunta = perguntaResponse.body as {
      id: number;
      respostaCorreta: string;
      pontuacao: number;
    };
    expect(pergunta.respostaCorreta).toBe('B');
    expect(pergunta.pontuacao).toBe(250);

    const progressoResponse = await request(app.getHttpServer())
      .post('/progresso')
      .send({
        jogadorId: jogador.id,
        perguntaId: pergunta.id,
        acertou: true,
        respostaEscolhida: 'B',
        fase: 2,
        pontuacaoGanha: 9999,
        salaId,
      })
      .expect(201);

    expect(progressoResponse.body).toMatchObject({
      jogadorId: jogador.id,
      perguntaId: pergunta.id,
      acertou: true,
      fase: 2,
      pontuacaoGanha: 250,
    });

    const jogadorAtualizadoResponse = await request(app.getHttpServer())
      .get(`/jogadores/${jogador.id}`)
      .expect(200);

    expect(jogadorAtualizadoResponse.body).toMatchObject({
      id: jogador.id,
      pontuacao: 250,
      faseAtual: 2,
    });

    const jogadorRecalculadoResponse = await request(app.getHttpServer())
      .patch(`/jogadores/${jogador.id}/pontuacao`)
      .expect(200);

    expect(jogadorRecalculadoResponse.body).toMatchObject({
      pontuacao: 250,
      faseAtual: 2,
    });

    const relatorioResponse = await request(app.getHttpServer())
      .get(`/progresso/relatorios/jogador/${jogador.id}`)
      .set('Authorization', `Bearer ${adminToken}`)
      .expect(200);

    const relatorio = relatorioResponse.body as {
      resumo: {
        jogadorId: number;
        pontuacao: number;
        respostas: number;
        acertos: number;
        erros: number;
        aproveitamento: number;
      };
    };

    expect(relatorio.resumo).toMatchObject({
      jogadorId: jogador.id,
      pontuacao: 250,
      respostas: 1,
      acertos: 1,
      erros: 0,
      aproveitamento: 100,
    });

    const pdfResponse = await request(app.getHttpServer())
      .get(
        `/salas/${salaId}/relatorios/alunos/${jogador.id}/pdf?professorId=${professorId}`,
      )
      .expect(200)
      .expect('Content-Type', /application\/pdf/);
    expect(Buffer.from(pdfResponse.body).subarray(0, 5).toString('ascii')).toBe(
      '%PDF-',
    );
    expect(pdfResponse.headers['content-disposition']).toContain(
      'relatorio_ana_teste',
    );

    const pdfTurmaResponse = await request(app.getHttpServer())
      .get(`/salas/${salaId}/relatorios/turma.pdf?professorId=${professorId}`)
      .expect(200)
      .expect('Content-Type', /application\/pdf/);
    expect(
      Buffer.from(pdfTurmaResponse.body).subarray(0, 5).toString('ascii'),
    ).toBe('%PDF-');
    expect(pdfTurmaResponse.headers['content-disposition']).toContain(
      'relatorio_turma_sala_e2e',
    );

    const csvResponse = await request(app.getHttpServer())
      .get(
        `/salas/${salaId}/relatorios/respostas.csv?professorId=${professorId}`,
      )
      .expect(200)
      .expect('Content-Type', /text\/csv/);
    expect(csvResponse.text).toContain('resposta_escolhida_letra');
    expect(csvResponse.text).toContain(',B,GDScript,B,GDScript,true,');
  });

  it('importa e exporta perguntas em CSV', async () => {
    const csv = [
      'Título,Descrição,A,B,C,D,Correta (A-D),Dificuldade (1-6),Pontuação,Tempo,Matéria',
      'Matematica,Quanto e 2 + 2?,3,4,5,6,B,1,100,20,Matematica',
    ].join('\n');

    const importacaoResponse = await request(app.getHttpServer())
      .post('/perguntas/importar-csv')
      .send({ csv, salaId })
      .expect(201);

    const importacao = importacaoResponse.body as { total: number };
    expect(importacao.total).toBe(1);

    const exportacaoResponse = await request(app.getHttpServer())
      .get('/perguntas/exportar-csv')
      .query({ salaId })
      .expect(200);

    expect(exportacaoResponse.text).toContain('Correta (A-D)');
    expect(exportacaoResponse.text).toContain('Quanto e 2 + 2?');
  });

  it('importa perguntas por planilha CSV e XLSX', async () => {
    const csv = [
      'id,enunciado,alternativaA,alternativaB,alternativaC,alternativaD,respostaCorreta,materia,dificuldade,titulo,pontuacao,tempoLimite',
      '999,Qual numero vem antes do 11?,10,11,12,13,A,Matematica,1,Sequencia numerica,120,25',
    ].join('\n');

    const importacaoCsvResponse = await request(app.getHttpServer())
      .post('/perguntas/importar-planilha')
      .send({
        salaId,
        fileName: 'perguntas-importacao.csv',
        contentBase64: Buffer.from(csv, 'utf-8').toString('base64'),
      })
      .expect(201);

    const importacaoCsvBody = importacaoCsvResponse.body as {
      total: number;
      formato: string;
      perguntas: Array<{
        id: number;
        respostaCorreta: string;
        materia: string;
        pontuacao: number;
      }>;
    };

    expect(importacaoCsvBody).toMatchObject({
      total: 1,
      formato: 'csv',
    });
    expect(importacaoCsvBody.perguntas[0]).toMatchObject({
      respostaCorreta: 'A',
      materia: 'Matematica',
      pontuacao: 120,
    });
    expect(importacaoCsvBody.perguntas[0].id).not.toBe(999);

    const workbook = XLSX.utils.book_new();
    const worksheet = XLSX.utils.aoa_to_sheet([
      [
        'id',
        'enunciado',
        'alternativaA',
        'alternativaB',
        'alternativaC',
        'alternativaD',
        'respostaCorreta',
        'materia',
        'dificuldade',
        'titulo',
        'pontuacao',
        'tempoLimite',
      ],
      [
        500,
        'Qual planeta habitamos?',
        'Terra',
        'Marte',
        'Venus',
        'Jupiter',
        'A',
        'Ciencias',
        '2',
        'Planeta Terra',
        220,
        30,
      ],
    ]);
    XLSX.utils.book_append_sheet(workbook, worksheet, 'Perguntas');
    const xlsxResult: unknown = XLSX.write(workbook, {
      type: 'base64',
      bookType: 'xlsx',
    });
    if (typeof xlsxResult !== 'string') {
      throw new TypeError('A planilha XLSX de teste nao foi serializada.');
    }
    const xlsxBase64 = xlsxResult;

    const importacaoXlsxResponse = await request(app.getHttpServer())
      .post('/perguntas/importar-planilha')
      .send({
        salaId,
        fileName: 'perguntas-importacao.xlsx',
        contentBase64: xlsxBase64,
      })
      .expect(201);

    const importacaoXlsxBody = importacaoXlsxResponse.body as {
      total: number;
      formato: string;
      perguntas: Array<{
        id: number;
        respostaCorreta: string;
        materia: string;
        pontuacao: number;
      }>;
    };

    expect(importacaoXlsxBody).toMatchObject({
      total: 1,
      formato: 'xlsx',
    });
    expect(importacaoXlsxBody.perguntas[0]).toMatchObject({
      respostaCorreta: 'A',
      materia: 'Ciencias',
      pontuacao: 220,
    });
    expect(importacaoXlsxBody.perguntas[0].id).not.toBe(500);
  });

  it('retorna erro amigavel quando a geracao por IA esta desativada', async () => {
    process.env.IA_ENABLED = 'false';
    delete process.env.GEMINI_API_KEY;

    const response = await request(app.getHttpServer())
      .post('/perguntas/gerar-ia')
      .send({
        salaId,
        tema: 'Sistema Solar',
        materia: 'Ciencias',
        dificuldade: 'Medio',
        quantidade: 2,
        pontuacao: 100,
        tempoLimite: 30,
      })
      .expect(503);

    const responseBody = response.body as { message: string };
    expect(responseBody.message).toBe(
      'A geracao por IA esta desativada no servidor.',
    );
  });

  it('retorna erro amigavel quando a chave do Gemini nao esta configurada', async () => {
    process.env.IA_ENABLED = 'true';
    delete process.env.GEMINI_API_KEY;

    const response = await request(app.getHttpServer())
      .post('/perguntas/gerar-ia')
      .send({
        salaId,
        tema: 'Sistema Solar',
        materia: 'Ciencias',
        dificuldade: 'Medio',
        quantidade: 2,
        pontuacao: 100,
        tempoLimite: 30,
      })
      .expect(503);

    const responseBody = response.body as { message: string };
    expect(responseBody.message).toBe(
      'Chave da API Gemini nao configurada no servidor.',
    );
  });

  it('salva apenas as perguntas aprovadas enviadas pelo professor', async () => {
    const response = await request(app.getHttpServer())
      .post('/perguntas/salvar-geradas')
      .query({ salaId })
      .send([
        {
          titulo: 'Sistema Solar',
          enunciado: 'Qual planeta e conhecido como planeta vermelho?',
          alternativaA: 'Marte',
          alternativaB: 'Venus',
          alternativaC: 'Jupiter',
          alternativaD: 'Saturno',
          respostaCorreta: 'A',
          materia: 'Ciencias',
          dificuldade: 'Facil',
          pontuacao: 100,
          tempoLimite: 30,
        },
        {
          titulo: 'Oceanos',
          enunciado: 'Qual oceano banha a costa leste do Brasil?',
          alternativaA: 'Pacifico',
          alternativaB: 'Atlantico',
          alternativaC: 'Indico',
          alternativaD: 'Artico',
          respostaCorreta: 'B',
          materia: 'Geografia',
          dificuldade: 'Medio',
          pontuacao: 150,
        },
      ])
      .expect(201);

    const responseBody = response.body as {
      total: number;
      perguntas: Array<{ id: number }>;
    };
    expect(responseBody).toMatchObject({
      total: 2,
    });
    expect(responseBody.perguntas[0].id).toBeGreaterThan(0);
    expect(responseBody.perguntas[1].id).toBeGreaterThan(0);

    const perguntasResponse = await request(app.getHttpServer())
      .get('/perguntas')
      .query({ salaId })
      .expect(200);

    const perguntas = perguntasResponse.body as Array<{
      enunciado: string;
      respostaCorreta: string;
      materia: string;
    }>;

    expect(
      perguntas.some(
        (pergunta) =>
          pergunta.enunciado ===
            'Qual planeta e conhecido como planeta vermelho?' &&
          pergunta.respostaCorreta === 'A' &&
          pergunta.materia === 'Ciencias',
      ),
    ).toBe(true);
    expect(
      perguntas.some(
        (pergunta) =>
          pergunta.enunciado === 'Qual oceano banha a costa leste do Brasil?' &&
          pergunta.respostaCorreta === 'B' &&
          pergunta.materia === 'Geografia',
      ),
    ).toBe(true);
  });

  afterAll(async () => {
    if (app) {
      await app.close();
    }
  });
});
