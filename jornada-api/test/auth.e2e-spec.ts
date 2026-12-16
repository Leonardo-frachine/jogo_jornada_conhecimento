import { INestApplication } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import request from 'supertest';
import { App } from 'supertest/types';
import { Repository } from 'typeorm';
import { configureApp } from '../src/app.config';
import { AppModule } from '../src/app.module';
import { Professor } from '../src/professores/professor.entity';

type Sessao = { token: string; professor: { id: number; papel: string } };

describe('Autenticacao e posse de sala (e2e)', () => {
  let app: INestApplication<App>;
  let dona: Sessao;
  let outra: Sessao;
  let salaId: number;
  const modoOriginal = process.env.AUTH_MODE;

  const cadastrar = async (email: string): Promise<Sessao> => {
    const resposta = await request(app.getHttpServer())
      .post('/professores/cadastro')
      .send({ nome: email, email, senha: 'senha-segura' })
      .expect(201);
    return resposta.body as Sessao;
  };

  const bearer = (sessao: Sessao) => `Bearer ${sessao.token}`;

  beforeAll(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleFixture.createNestApplication();
    configureApp(app);
    await app.init();

    dona = await cadastrar('dona-auth@example.com');
    outra = await cadastrar('outra-auth@example.com');
    const sala = await request(app.getHttpServer())
      .post('/salas')
      .set('Authorization', bearer(dona))
      .send({ professorId: dona.professor.id, nome: 'Sala Auth' })
      .expect(201);
    salaId = (sala.body as { sala: { id: number } }).sala.id;
  });

  afterEach(() => {
    process.env.AUTH_MODE = modoOriginal;
  });

  afterAll(async () => {
    await app?.close();
  });

  it('login e cadastro devolvem token e papel', async () => {
    const resposta = await request(app.getHttpServer())
      .post('/professores/login')
      .send({ email: 'dona-auth@example.com', senha: 'senha-segura' })
      .expect(201);
    const sessao = resposta.body as Sessao & { expiraEm: string };
    expect(typeof sessao.token).toBe('string');
    expect(sessao.token.length).toBeGreaterThan(20);
    expect(typeof sessao.expiraEm).toBe('string');
    expect(sessao.professor.papel).toBe('professor');
    expect(sessao.professor).not.toHaveProperty('senhaHash');
  });

  it('modo transicao aceita cliente antigo sem token', () => {
    process.env.AUTH_MODE = 'transicao';
    return request(app.getHttpServer())
      .get(`/salas/${salaId}/dashboard`)
      .expect(200);
  });

  it('modo obrigatorio recusa rota do professor sem token', () => {
    process.env.AUTH_MODE = 'obrigatorio';
    return request(app.getHttpServer())
      .get(`/salas/${salaId}/dashboard`)
      .expect(401);
  });

  it('rotas do aluno continuam publicas no modo obrigatorio', async () => {
    process.env.AUTH_MODE = 'obrigatorio';
    await request(app.getHttpServer())
      .get(`/salas/${salaId}/alunos`)
      .expect(200);
    await request(app.getHttpServer())
      .get(`/salas/${salaId}/ranking`)
      .expect(200);
  });

  it('dona da sala acessa; outro professor recebe 403', async () => {
    await request(app.getHttpServer())
      .get(`/salas/${salaId}/dashboard`)
      .set('Authorization', bearer(dona))
      .expect(200);
    await request(app.getHttpServer())
      .get(`/salas/${salaId}/dashboard`)
      .set('Authorization', bearer(outra))
      .expect(403);
    await request(app.getHttpServer())
      .get(`/perguntas?salaId=${salaId}`)
      .set('Authorization', bearer(outra))
      .expect(403);
    await request(app.getHttpServer())
      .get(
        `/salas/${salaId}/relatorios/turma.pdf?professorId=${outra.professor.id}`,
      )
      .set('Authorization', bearer(outra))
      .expect(403);
    await request(app.getHttpServer())
      .delete(`/salas/${salaId}`)
      .set('Authorization', bearer(outra))
      .expect(403);
  });

  it('nao permite listar ou criar salas em nome de outro professor', async () => {
    await request(app.getHttpServer())
      .get(`/salas/professor/${dona.professor.id}`)
      .set('Authorization', bearer(outra))
      .expect(403);
    await request(app.getHttpServer())
      .post('/salas')
      .set('Authorization', bearer(outra))
      .send({ professorId: dona.professor.id, nome: 'Sala Invadida' })
      .expect(403);
  });

  it('token invalido e recusado mesmo no modo transicao', () => {
    process.env.AUTH_MODE = 'transicao';
    return request(app.getHttpServer())
      .get(`/salas/${salaId}/dashboard`)
      .set('Authorization', 'Bearer token-falso')
      .expect(401);
  });

  it('rotas de administrador exigem token com papel admin', async () => {
    await request(app.getHttpServer()).get('/jogadores').expect(401);
    await request(app.getHttpServer())
      .get('/jogadores')
      .set('Authorization', bearer(outra))
      .expect(403);

    await app
      .get<Repository<Professor>>(getRepositoryToken(Professor))
      .update(outra.professor.id, { papel: 'admin' });
    const login = await request(app.getHttpServer())
      .post('/professores/login')
      .send({ email: 'outra-auth@example.com', senha: 'senha-segura' })
      .expect(201);
    const admin = login.body as Sessao;
    expect(admin.professor.papel).toBe('admin');

    await request(app.getHttpServer())
      .get('/jogadores')
      .set('Authorization', bearer(admin))
      .expect(200);
    // Administrador tambem enxerga salas de outros professores.
    await request(app.getHttpServer())
      .get(`/salas/${salaId}/dashboard`)
      .set('Authorization', bearer(admin))
      .expect(200);
  });
});
