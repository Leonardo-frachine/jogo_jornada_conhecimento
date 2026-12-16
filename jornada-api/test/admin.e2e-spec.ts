import { INestApplication } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import request from 'supertest';
import { App } from 'supertest/types';
import { Repository } from 'typeorm';
import { configureApp } from '../src/app.config';
import { AppModule } from '../src/app.module';
import { Configuracao } from '../src/configuracoes/configuracao.entity';
import { UsoIa } from '../src/perguntas/uso-ia.entity';
import { Professor } from '../src/professores/professor.entity';

type Sessao = { token: string; professor: { id: number; papel: string } };
type ItemConfig = {
  chave: string;
  valor: string;
  origem: string;
  configurado: boolean;
};

describe('Painel de administracao, configuracoes e diretorio (e2e)', () => {
  let app: INestApplication<App>;
  let admin: Sessao;
  let professor: Sessao;
  let salaId: number;
  const chaveMestraOriginal = process.env.CONFIG_MASTER_KEY;

  const http = () => request(app.getHttpServer());
  const bearer = (sessao: Sessao) => `Bearer ${sessao.token}`;
  const cadastrar = async (email: string): Promise<Sessao> =>
    (
      await http()
        .post('/professores/cadastro')
        .send({ nome: email, email, senha: 'senha-segura' })
        .expect(201)
    ).body as Sessao;

  beforeAll(async () => {
    process.env.CONFIG_MASTER_KEY = 'chave-mestra-de-teste';
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleFixture.createNestApplication();
    configureApp(app);
    await app.init();

    professor = await cadastrar('professor-admin-e2e@example.com');
    await cadastrar('chefe-admin-e2e@example.com');
    const repositorio = app.get<Repository<Professor>>(
      getRepositoryToken(Professor),
    );
    const chefe = await repositorio.findOneByOrFail({
      email: 'chefe-admin-e2e@example.com',
    });
    await repositorio.update(chefe.id, { papel: 'admin' });
    admin = (
      await http()
        .post('/professores/login')
        .send({ email: 'chefe-admin-e2e@example.com', senha: 'senha-segura' })
        .expect(201)
    ).body as Sessao;

    const sala = await http()
      .post('/salas')
      .set('Authorization', bearer(professor))
      .send({ professorId: professor.professor.id, nome: 'Sala Admin E2E' })
      .expect(201);
    salaId = (sala.body as { sala: { id: number } }).sala.id;
  });

  afterAll(async () => {
    process.env.CONFIG_MASTER_KEY = chaveMestraOriginal;
    await app?.close();
  });

  it('pagina e identificacao do servidor sao publicas; dados exigem admin', async () => {
    const pagina = await http().get('/admin').expect(200);
    expect(pagina.headers['content-type']).toContain('text/html');
    expect(pagina.headers['content-security-policy']).toContain(
      "frame-ancestors 'none'",
    );
    expect(pagina.text).toContain('Entrar no painel');

    const instancia = await http().get('/instancia').expect(200);
    expect(instancia.body).toMatchObject({ autenticacao: 'transicao' });
    expect(instancia.body).not.toHaveProperty('contagens');

    await http().get('/admin/status').expect(401);
    await http()
      .get('/admin/status')
      .set('Authorization', bearer(professor))
      .expect(403);
    const status = await http()
      .get('/admin/status')
      .set('Authorization', bearer(admin))
      .expect(200);
    expect(
      (status.body as { contagens: { professores: number } }).contagens
        .professores,
    ).toBeGreaterThanOrEqual(2);
  });

  it('guarda a chave do Gemini cifrada e mostra so o final', async () => {
    const segredo = 'AIza-chave-ficticia-9876';
    await http()
      .put('/admin/configuracoes/ia.gemini.chave')
      .set('Authorization', bearer(admin))
      .send({ valor: segredo })
      .expect(200);

    const lista = (
      await http()
        .get('/admin/configuracoes')
        .set('Authorization', bearer(admin))
        .expect(200)
    ).body as ItemConfig[];
    const item = lista.find((c) => c.chave === 'ia.gemini.chave');
    expect(item).toMatchObject({
      valor: '••••••9876',
      origem: 'painel',
      configurado: true,
    });
    expect(JSON.stringify(lista)).not.toContain(segredo);

    const linha = await app
      .get<Repository<Configuracao>>(getRepositoryToken(Configuracao))
      .findOneByOrFail({ chave: 'ia.gemini.chave' });
    expect(linha.criptografado).toBe(true);
    expect(linha.valor).not.toContain(segredo);

    const auditoria = (
      await http()
        .get('/admin/auditoria')
        .set('Authorization', bearer(admin))
        .expect(200)
    ).body as { acao: string; alvo: string }[];
    expect(auditoria[0]).toMatchObject({
      acao: 'configuracao.definir',
      alvo: 'ia.gemini.chave',
    });
    expect(JSON.stringify(auditoria)).not.toContain(segredo);
  });

  it('valida valores e recusa chaves fora do catalogo', async () => {
    await http()
      .put('/admin/configuracoes/auth.modo')
      .set('Authorization', bearer(admin))
      .send({ valor: 'liberado' })
      .expect(400);
    await http()
      .put('/admin/configuracoes/ia.limite_24h_professor')
      .set('Authorization', bearer(admin))
      .send({ valor: -1 })
      .expect(400);
    await http()
      .put('/admin/configuracoes/database.url')
      .set('Authorization', bearer(admin))
      .send({ valor: 'x' })
      .expect(404);
    await http()
      .put('/admin/configuracoes/ia.habilitada')
      .set('Authorization', bearer(professor))
      .send({ valor: true })
      .expect(403);
  });

  it('modo de autenticacao muda pelo painel e pode ser restaurado', async () => {
    await http().get(`/salas/${salaId}/dashboard`).expect(200);
    await http()
      .put('/admin/configuracoes/auth.modo')
      .set('Authorization', bearer(admin))
      .send({ valor: 'obrigatorio' })
      .expect(200);
    await http().get(`/salas/${salaId}/dashboard`).expect(401);
    await http().get(`/salas/${salaId}/alunos`).expect(200);

    const restaurado = await http()
      .delete('/admin/configuracoes/auth.modo')
      .set('Authorization', bearer(admin))
      .expect(200);
    expect((restaurado.body as ItemConfig).origem).not.toBe('painel');
    await http().get(`/salas/${salaId}/dashboard`).expect(200);
  });

  it('aplica o limite de geracoes por IA do dono da sala', async () => {
    for (const [chave, valor] of [
      ['ia.habilitada', true],
      ['ia.limite_24h_professor', 1],
    ] as const) {
      await http()
        .put(`/admin/configuracoes/${chave}`)
        .set('Authorization', bearer(admin))
        .send({ valor })
        .expect(200);
    }
    await app.get<Repository<UsoIa>>(getRepositoryToken(UsoIa)).insert({
      professorId: professor.professor.id,
      salaId,
      quantidadePerguntas: 5,
    });

    // Mesmo sem token (versao antiga do jogo) o limite vale, pelo dono da sala.
    const resposta = await http()
      .post('/perguntas/gerar-ia')
      .send({
        salaId,
        tema: 'Fracoes',
        materia: 'Matematica',
        dificuldade: 'Facil',
        quantidade: 3,
        pontuacao: 100,
      })
      .expect(429);
    expect((resposta.body as { message: string }).message).toContain(
      'Limite de 1',
    );
  });

  it('cadastra servidores e escolas e resolve o diretorio publico', async () => {
    const instancia = (
      await http()
        .post('/admin/instancias')
        .set('Authorization', bearer(admin))
        .send({
          nome: 'Rede municipal',
          url: 'https://api.exemplo.com.br/',
          ambiente: 'producao',
        })
        .expect(201)
    ).body as { id: number; url: string };
    expect(instancia.url).toBe('https://api.exemplo.com.br');

    await http()
      .post('/admin/instancias')
      .set('Authorization', bearer(admin))
      .send({ nome: 'Inseguro', url: 'http://api.exemplo.com.br' })
      .expect(400);

    const escola = (
      await http()
        .post('/admin/escolas')
        .set('Authorization', bearer(admin))
        .send({
          slug: 'colegio-teste',
          nome: 'Colegio Teste',
          instanciaId: instancia.id,
        })
        .expect(201)
    ).body as { id: number };

    await http()
      .post('/admin/escolas')
      .set('Authorization', bearer(admin))
      .send({ slug: 'colegio-teste', nome: 'Outro', instanciaId: instancia.id })
      .expect(409);
    await http()
      .post('/admin/escolas')
      .set('Authorization', bearer(admin))
      .send({
        slug: 'Codigo Invalido!',
        nome: 'Outro',
        instanciaId: instancia.id,
      })
      .expect(400);

    const resolvida = await http()
      .get('/diretorio/escolas/colegio-teste')
      .expect(200);
    expect(resolvida.body).toEqual({
      slug: 'colegio-teste',
      nome: 'Colegio Teste',
      apiUrl: 'https://api.exemplo.com.br',
    });
    expect(resolvida.headers['cache-control']).toContain('max-age=300');

    const lista = (
      await http()
        .get('/admin/escolas')
        .set('Authorization', bearer(admin))
        .expect(200)
    ).body as { link: string }[];
    expect(lista[0].link).toBe(
      'https://jornadadoconhecimento.app.br/?escola=colegio-teste',
    );

    const qr = await http()
      .get(`/admin/escolas/${escola.id}/qrcode.svg`)
      .set('Authorization', bearer(admin))
      .expect(200);
    expect(qr.headers['content-type']).toContain('image/svg+xml');

    await http()
      .delete(`/admin/instancias/${instancia.id}`)
      .set('Authorization', bearer(admin))
      .expect(400);

    await http()
      .patch(`/admin/escolas/${escola.id}`)
      .set('Authorization', bearer(admin))
      .send({
        slug: 'colegio-teste',
        nome: 'Colegio Teste',
        instanciaId: instancia.id,
        ativo: false,
      })
      .expect(200);
    await http().get('/diretorio/escolas/colegio-teste').expect(404);
    await http().get('/diretorio/escolas/nao-existe').expect(404);
    await http()
      .get('/admin/escolas')
      .set('Authorization', bearer(professor))
      .expect(403);
  });
});
