// Teste de estresse da API do Jornada do Conhecimento.
// Uso: node tools/stress-test.mjs [baseUrl]
// Cria um professor, uma sala e perguntas de teste, simula alunos jogando em
// estagios de concorrencia crescente e para no primeiro estagio que "quebrar".
// Os dados criados NAO sao apagados, para inspecao posterior.

import { writeFileSync } from 'node:fs';

const BASE = (process.argv[2] || process.env.STRESS_BASE_URL || 'https://api.nathanmariotto.com.br').replace(/\/$/, '');
const STAGES = (process.env.STRESS_STAGES || '5,10,25,50,100,200,300,500').split(',').map(Number);
const STAGE_SECONDS = Number(process.env.STRESS_STAGE_SECONDS || 30);
const PDF_STAGES = (process.env.STRESS_PDF_STAGES || '1,5,10,20').split(',').map(Number);
const PDF_STAGE_SECONDS = Number(process.env.STRESS_PDF_STAGE_SECONDS || 15);
const TIMEOUT_MS = 15000;
const MAX_ERROR_RATE = 0.1;
const MAX_P95_MS = 5000;
const RUN_ID = new Date().toISOString().replace(/[-:T]/g, '').slice(0, 12);

const MATERIAS = ['Matematica', 'Portugues', 'Ciencias', 'Historia', 'Geografia'];
const NOMES = ['Ana', 'Bruno', 'Carla', 'Diego', 'Eva', 'Felipe', 'Gabi', 'Hugo', 'Iris', 'Joao', 'Lara', 'Miguel'];

// ---------- HTTP + metricas ----------
let stats = null;
function newStats() {
  return { lat: [], ok: 0, err: 0, byStatus: {}, byEndpoint: {} };
}
async function req(method, path, body, tag) {
  const t0 = performance.now();
  let status = 'ERR';
  let data = null;
  try {
    const res = await fetch(BASE + path, {
      method,
      headers: body ? { 'content-type': 'application/json' } : undefined,
      body: body ? JSON.stringify(body) : undefined,
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    status = res.status;
    const buf = await res.arrayBuffer();
    if ((res.headers.get('content-type') || '').includes('json')) {
      try { data = JSON.parse(Buffer.from(buf).toString('utf8')); } catch { /* ignore */ }
    }
  } catch (e) {
    status = e.name === 'TimeoutError' ? 'TIMEOUT' : `NET:${e.cause?.code || e.name}`;
  }
  const ms = performance.now() - t0;
  if (stats) {
    const ok = typeof status === 'number' && status < 400;
    stats.lat.push(ms);
    ok ? stats.ok++ : stats.err++;
    stats.byStatus[status] = (stats.byStatus[status] || 0) + 1;
    const ep = (stats.byEndpoint[tag] ||= { n: 0, err: 0, lat: [] });
    ep.n++; if (!ok) ep.err++; ep.lat.push(ms);
  }
  return { status, data, ms };
}
function pct(arr, p) {
  if (!arr.length) return 0;
  const s = [...arr].sort((a, b) => a - b);
  return Math.round(s[Math.min(s.length - 1, Math.floor((p / 100) * s.length))]);
}
function summarize(name, conc, seconds) {
  const total = stats.ok + stats.err;
  const endpoints = {};
  for (const [k, v] of Object.entries(stats.byEndpoint)) {
    endpoints[k] = { n: v.n, err: v.err, p50: pct(v.lat, 50), p95: pct(v.lat, 95) };
  }
  return {
    name, concurrency: conc, seconds, requests: total,
    rps: +(total / seconds).toFixed(1),
    errorRate: total ? +(stats.err / total).toFixed(4) : 0,
    p50: pct(stats.lat, 50), p95: pct(stats.lat, 95), p99: pct(stats.lat, 99),
    max: Math.round(Math.max(0, ...stats.lat)),
    byStatus: stats.byStatus, endpoints,
  };
}
const must = (r, what) => {
  if (typeof r.status !== 'number' || r.status >= 400) throw new Error(`${what} falhou: ${r.status} ${JSON.stringify(r.data)}`);
  return r.data;
};
const pick = (a) => a[Math.floor(Math.random() * a.length)];

// ---------- Setup (dados persistentes) ----------
async function setup() {
  stats = null;
  const email = `stress.${RUN_ID}@teste-carga.local`;
  const senha = `Stress${RUN_ID}`;
  const prof = must(await req('POST', '/professores/cadastro', { nome: `Professor Teste de Carga ${RUN_ID}`, email, senha }), 'cadastro professor');
  const professorId = prof.id ?? prof.professor?.id;
  const sala = must(await req('POST', '/salas', { professorId, nome: `[STRESS ${RUN_ID}] Turma de Carga` }), 'criar sala');
  const perguntaIds = [];
  for (let i = 1; i <= 30; i++) {
    const materia = MATERIAS[i % MATERIAS.length];
    const p = must(await req('POST', '/perguntas', {
      salaId: sala.id,
      titulo: `Carga ${i}`,
      enunciado: `[Teste de carga] Pergunta ${i} de ${materia}: quanto e ${i} + ${i}?`,
      alternativaA: String(i * 2), alternativaB: String(i * 2 + 1), alternativaC: String(i * 2 - 1), alternativaD: String(i * 3),
      respostaCorreta: 'A', materia, dificuldade: pick(['facil', 'medio', 'dificil']), tempoLimite: 30,
    }), `criar pergunta ${i}`);
    perguntaIds.push(p.id);
  }
  return { email, senha, professorId, salaId: sala.id, salaCodigo: sala.codigo, perguntaIds };
}

// ---------- Cenario: aluno jogando + professor acompanhando ----------
let playerSeq = 0;
async function alunoLoop(ctx, until) {
  while (Date.now() < until) {
    // 10% das iteracoes simulam o professor olhando o painel.
    if (Math.random() < 0.1) {
      const r = Math.random();
      if (r < 0.4) await req('GET', `/salas/${ctx.salaId}/dashboard`, null, 'GET dashboard');
      else if (r < 0.7) await req('GET', `/salas/${ctx.salaId}/ranking`, null, 'GET ranking');
      else await req('GET', `/salas/${ctx.salaId}/alunos`, null, 'GET alunos');
      continue;
    }
    const nome = `${pick(NOMES)} Carga ${RUN_ID}-${++playerSeq}`;
    const j = await req('POST', '/jogadores', { nome, salaCodigo: ctx.salaCodigo }, 'POST jogador');
    const jogadorId = j.data?.id;
    if (!jogadorId) continue;
    let casa = 1;
    const respostas = 5 + Math.floor(Math.random() * 6);
    for (let i = 0; i < respostas && Date.now() < until; i++) {
      const p = await req('GET', `/perguntas/aleatoria?salaId=${ctx.salaId}`, null, 'GET aleatoria');
      const perguntaId = p.data?.id ?? pick(ctx.perguntaIds);
      const acertou = Math.random() < 0.65;
      casa += acertou ? 1 + Math.floor(Math.random() * 6) : 0;
      await req('POST', '/progresso', {
        jogadorId, perguntaId, acertou, respostaEscolhida: acertou ? 'A' : pick(['B', 'C', 'D']),
        fase: 1 + Math.floor(i / 4), casaAtual: casa, salaCodigo: ctx.salaCodigo,
      }, 'POST progresso');
    }
    await req('PATCH', `/jogadores/${jogadorId}/finalizar-partida`, { casaAtual: casa, venceu: casa >= 30 }, 'PATCH finalizar');
  }
}
async function pdfLoop(ctx, until) {
  while (Date.now() < until) {
    await req('GET', `/salas/${ctx.salaId}/relatorios/turma.pdf?professorId=${ctx.professorId}`, null, 'GET turma.pdf');
  }
}

async function runStage(name, conc, seconds, fn, ctx) {
  stats = newStats();
  const until = Date.now() + seconds * 1000;
  await Promise.all(Array.from({ length: conc }, () => fn(ctx, until)));
  const s = summarize(name, conc, seconds);
  stats = null;
  console.log(`[${name}] conc=${conc} req=${s.requests} rps=${s.rps} err=${(s.errorRate * 100).toFixed(1)}% p50=${s.p50}ms p95=${s.p95}ms p99=${s.p99}ms max=${s.max}ms status=${JSON.stringify(s.byStatus)}`);
  return s;
}
const broke = (s) => s.errorRate > MAX_ERROR_RATE || s.p95 > MAX_P95_MS;

async function health() {
  stats = null;
  const r = await req('GET', '/');
  return { status: r.status, ms: Math.round(r.ms) };
}

// ---------- Main ----------
const report = { base: BASE, runId: RUN_ID, startedAt: new Date().toISOString(), criteria: { MAX_ERROR_RATE, MAX_P95_MS, TIMEOUT_MS }, stages: [], pdfStages: [] };
console.log(`Alvo: ${BASE}  run=${RUN_ID}`);
report.healthBefore = await health();
console.log('Saude inicial:', report.healthBefore);
const ctx = await setup();
report.data = ctx;
console.log('Dados criados:', ctx);

for (const c of STAGES) {
  const s = await runStage('jogo', c, STAGE_SECONDS, alunoLoop, ctx);
  report.stages.push(s);
  if (broke(s)) { report.breakingPoint = { scenario: 'jogo', concurrency: c }; console.log(`>> Limite atingido em ${c} usuarios simultaneos. Parando o cenario.`); break; }
  await new Promise((r) => setTimeout(r, 5000));
}

await new Promise((r) => setTimeout(r, 10000));
report.healthMid = await health();
console.log('Saude apos cenario de jogo:', report.healthMid);

for (const c of PDF_STAGES) {
  const s = await runStage('pdf', c, PDF_STAGE_SECONDS, pdfLoop, ctx);
  report.pdfStages.push(s);
  if (broke(s)) { report.pdfBreakingPoint = c; console.log(`>> PDF: limite em ${c} simultaneos.`); break; }
  await new Promise((r) => setTimeout(r, 5000));
}

await new Promise((r) => setTimeout(r, 10000));
report.healthAfter = await health();
console.log('Saude final:', report.healthAfter);
report.finishedAt = new Date().toISOString();
const out = process.env.STRESS_OUT || `stress-report-${RUN_ID}.json`;
writeFileSync(out, JSON.stringify(report, null, 2));
console.log('Relatorio salvo em', out);
