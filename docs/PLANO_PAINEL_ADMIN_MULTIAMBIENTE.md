# Planejamento — Painel de Administração e Múltiplos Ambientes

> Status: proposta para discussão · Dezembro/2026
> Contexto: preparar o Jornada do Conhecimento para o piloto em escolas (Toledo-PR), permitindo
> configurar acessos técnicos sem editar código e distribuir escolas entre servidores diferentes.
>
> **Plataforma prioritária: Web/PWA** (`jornadadoconhecimento.app.br`). Novas features são pensadas,
> implementadas e testadas primeiro para o navegador. Windows/Android não são foco agora: continuam
> funcionando com a URL padrão, mas não recebem trabalho específico neste plano.

## Situação da implementação (16/12/2026)

| Fase | Situação | Onde |
| --- | --- | --- |
| 0 – Segurança (JWT, posse de sala, papel admin, limites) | ✅ pronta | `jornada-api/src/auth` |
| 1 – Configurações por servidor + painel `/admin` | ✅ pronta | `jornada-api/src/configuracoes`, `jornada-api/src/admin` |
| 2 – Escola/servidor pelo link `?escola=` na versão Web | ✅ pronta | `deploy/web/index.template.html`, `scripts/ApiClient.gd` |
| 3 – Diretório central de escolas e servidores | ✅ pronta | `jornada-api/src/diretorio` |
| 4.1 – Polling 8 s (tabuleiro) e 10 s (painel do professor) | ✅ pronta | `scripts/game.gd`, `scripts/painel_professor.gd` |
| 4.2+ – Postgres, vários processos, teste de carga realista | ⏳ pendente | produção ainda usa SQLite |
| 5 – Observabilidade | ⏳ pendente | |

### Como usar

1. **Criar o primeiro administrador** (no servidor, com um professor já cadastrado):
   `npm run admin:promover -- email@escola.com` (para retirar: `--remover`).
2. **Abrir o painel:** `https://<servidor-da-api>/admin` e entrar com essa conta.
3. **Chave do Gemini:** aba *Inteligência artificial* → colar a chave → *Salvar* → *Testar agora*.
   Os segredos são cifrados com `CONFIG_MASTER_KEY` (ou `JWT_SECRET`): defina essa variável no `.env`
   antes; trocá-la depois exige informar a chave do Gemini de novo.
4. **Escolas:** aba *Escolas e servidores* → cadastrar o servidor (endereço da API) → cadastrar a escola
   com um código → *Copiar link* ou *QR Code*. O link fica `<jogo>/?escola=<código>`.
5. **Modo obrigatório:** quando todos usarem a versão do jogo com token, aba *Segurança* →
   `obrigatorio`.

### Publicar a versão Web

```bash
godot --headless --path . --export-release "Web" build/web/jornada-AAAAMMDDHH.html   # Godot 4.6.1
node deploy/web/montar-release.mjs build/web jornada-AAAAMMDDHH                      # DIRETORIO_URL opcional
```

A pasta `build/web` fica pronta para ir para `~/jornada-web-homologacao/releases/<release>` no S10.
O fonte da build publicada em 03/12 (jornada-2026120308) não estava versionado; foi recuperado da própria
build e conferido (decompilado igual ao publicado, exceto pelo token e pelo polling).

## 1. Objetivo

1. **Painel de administração** para configurar itens técnicos hoje fixos em código ou no `.env`:
   chave da API Gemini, modelo, IA ligada/desligada, URL do backend.
2. **Ambientes separados**: cada escola (ou rede) pode apontar para um servidor/banco próprio,
   para que uma escola com muitos acessos não derrube as outras.
3. **Capacidade**: saber quantos alunos simultâneos cada servidor aguenta e reduzir o consumo
   antes de multiplicar servidores.

## 2. Como está hoje

| Item | Onde fica hoje | Problema para o piloto |
| --- | --- | --- |
| Chave Gemini | `GEMINI_API_KEY` no `.env` do servidor (`perguntas-ai.service.ts`) | Trocar exige SSH + reiniciar a API; uma única chave/cota para todas as escolas |
| IA ligada/desligada e modelo | `IA_ENABLED` / `GEMINI_MODEL` no `.env` | Mesmo problema |
| URL do backend | Fixa no build: `application/config/api_base_url` em `project.godot` e `DEFAULT_BASE_URL` em `scripts/ApiClient.gd` | Todo cliente fala com `api.nathanmariotto.com.br`; trocar exige novo build/deploy |
| Autenticação | **Não existe.** O login devolve os dados do professor e as rotas confiam no `professorId` enviado pelo cliente (ex.: `relatorios.controller.ts`, `salas/professor/:id`) | Qualquer pessoa que conheça a API consegue ler/alterar dados de outra sala. Um painel admin em cima disso exporia a chave Gemini |
| Infra | 1 VPS, `systemd` + Nginx, 1 processo Node | Sem redundância; 1 processo usa 1 núcleo |

### O que o teste de carga mostrou (`jornada-api/tools/resultados`, 04/12/2026)

- Vazão estabiliza em **~100 req/s** independentemente da concorrência (60 → 87 → 96 → 102 → 109 → 84).
  Isso é sinal de gargalo único (1 processo Node e/ou banco serializando escritas).
- Com 100 usuários virtuais começam timeouts (2,1% de erro, p99 = 15 s); com 200 quebra.
- O teste **não tem pausa entre ações**, então 1 usuário virtual ≈ 10 alunos reais.

**Estimativa de um aluno real:** o jogo consulta os jogadores da sala a cada **3 s**
(`ROOM_PLAYERS_REFRESH_SECONDS` em `game.gd`) = 0,33 req/s, mais ~0,1 req/s de pergunta + progresso.
≈ **0,43 req/s por aluno**. O painel do professor atualiza a cada 5 s (0,2 req/s).

➡️ **Capacidade atual estimada: ~200 alunos jogando ao mesmo tempo por servidor** (≈ 7 turmas de 30).
Três quartos dessa carga vêm do polling de 3 s — é a melhoria mais barata de todas (ver Fase 4).

## 3. Arquitetura proposta

Separar em dois papéis:

```text
                    ┌──────────────────────────────────────────┐
                    │  PAINEL CENTRAL (control plane)          │
                    │  - cadastro de escolas e ambientes       │
                    │  - escola → URL da instância             │
                    │  - saúde de cada instância               │
                    │  GET /diretorio/escolas/:slug  (público, │
                    │      cacheado no Cloudflare)             │
                    └───────────────┬──────────────────────────┘
       1. "qual servidor da escola X?" │
┌──────────────┐ ◄─────────────────────┘
│ Versão Web   │  2. guarda a URL no navegador (localStorage) e passa
│ (PWA)        │     a falar só com a instância da escola
└──────┬───────┘
       │ HTTP/JSON
       ▼
┌────────────────────────┐   ┌────────────────────────┐
│ Instância A            │   │ Instância B            │   ... (data plane)
│ jornada-api + Postgres │   │ jornada-api + Postgres │
│ escolas municipais     │   │ colégio particular     │
│ config própria:        │   │ config própria:        │
│  chave Gemini, modelo, │   │  chave Gemini, modelo, │
│  limites de IA         │   │  limites de IA         │
└────────────────────────┘   └────────────────────────┘
```

Princípios:

- **A chave Gemini nunca vai para o cliente.** Fica só no servidor, criptografada no banco
  (AES-256-GCM, chave-mestra no `.env`), exibida mascarada no painel (`••••••a9F2`), com botão "Testar chave".
  O `.env` continua valendo como fallback.
- **A URL do backend é configuração do cliente**, então não pode ficar dentro do backend que o cliente ainda
  não sabe acessar — por isso existe o **diretório** central.
- **Os dados já são por sala/escola**, então dividir escolas entre instâncias é natural (não precisa
  sincronizar bancos).
- **Começar sem infraestrutura nova:** a instância principal atual também faz o papel de painel central
  (módulo `admin` + tabela `escolas`). Se crescer, o diretório vira um Cloudflare Worker/KV.

### Como o navegador descobre a escola (Web-first)

1. **Link por escola**: `jornadadoconhecimento.app.br/?escola=colegio-x` — o professor divulga o link
   ou um QR Code na sala/laboratório. Funciona igual em computador, tablet e celular.
2. O shell `web/jornada-web.html` lê o parâmetro **antes de iniciar o Godot**, consulta o diretório e
   entrega a URL da instância ao jogo (via `JavaScriptBridge` / `window.jornadaConfig`).
3. A escolha fica salva no `localStorage`; com o PWA instalado na tela inicial, o aluno abre direto na
   escola certa, sem digitar nada.
4. Sem parâmetro e sem escola salva: a página mostra um campo "Código da escola" (HTML simples, antes do
   carregamento do jogo).
5. Se o diretório cair, o jogo usa a última URL salva. Trocar de escola fica atrás de um PIN de
   administração (evita aluno mudando a escola do tablet da turma).

> Windows/Android: fora do escopo por agora — continuam usando a URL padrão de `project.godot`.

## 4. Fases

### Fase 0 — Segurança mínima (pré-requisito) · ~1 semana

Sem isso o painel admin não deve ir para produção.

- Login de professor passa a devolver um **token JWT** (`@nestjs/jwt`), enviado pelo `ApiClient.gd` no header
  `Authorization`.
- Guard global; rotas do aluno (entrar na sala, pergunta, progresso) continuam públicas por código de sala.
- O `professorId` passa a vir do token, não da query/body; checagem de dono em salas, perguntas e relatórios.
- Papel `admin` na entidade `Professor` (ou tabela `administradores`), criado por comando de CLI
  (`npm run admin:criar`), nunca por cadastro público.
- Rate limit (`@nestjs/throttler`) em login e geração por IA.

### Fase 1 — Configuração por instância + painel admin mínimo · ~1 semana

- Tabela `configuracoes` (chave, valor, criptografado, atualizadoPor, atualizadoEm) e um `ConfigService`
  com cache em memória (TTL ~30 s) — `perguntas-ai.service.ts` passa a ler dele, com fallback no `.env`.
- Itens configuráveis: chave Gemini, modelo, IA on/off, **limite de gerações por professor/dia**,
  origens CORS permitidas, mensagem de manutenção.
- Endpoints `GET/PUT /admin/configuracoes`, `POST /admin/configuracoes/gemini/testar`, `GET /admin/status`
  (versão, uptime, banco, contagem de salas/alunos ativos).
- Interface: **página web simples servida pela própria API em `/admin`** (HTML + JS estático), separada do
  jogo. Godot continua focado em aluno/professor.
- Log de auditoria: quem alterou o quê e quando (sem gravar o valor da chave).

### Fase 2 — Versão Web com escola/URL dinâmica · ~1 semana

- `web/jornada-web.html`: ler `?escola=`, consultar o diretório, salvar no `localStorage` e expor a URL
  ao jogo antes de criar o `Engine`; tela HTML "Código da escola" quando não houver nenhuma.
- `ApiClient.gd`: ordem de resolução da URL → configuração vinda da página (Web) → `project.godot`
  (padrão atual, usado também por Windows/Android). Mantém a feature `teste_local`.
- `GET /` de cada instância passa a devolver `{nome, versao, ambiente}`; a tela inicial mostra o nome da
  escola para o professor confirmar que está no lugar certo.
- Gerador de link + QR Code por escola no painel admin.
- PWA: garantir que o service worker não faça cache das respostas do diretório/API; o `manifest` pode
  usar `start_url` com o parâmetro da escola para o atalho instalado abrir direto nela.
- Testar em Chrome (computador e Android), Safari (iPad/iPhone) e no modo PWA instalado.

### Fase 3 — Diretório central e gestão de ambientes · ~1 semana

- Tabela `escolas` (slug, nome, instanciaUrl, ativo, contato) e `instancias` (nome, url, região, capacidade).
- Endpoint público `GET /diretorio/escolas/:slug` com `Cache-Control` para o Cloudflare segurar.
- Telas no painel: cadastrar escola, mover escola de instância, ver saúde de cada instância (ping periódico
  em `GET /` de cada uma), gerar link/QR Code da escola.
- **Mover uma escola de servidor** exige migrar os dados dela: script de exportação/importação por escola
  (professores, salas, perguntas, jogadores, progresso). Para o piloto, a regra simples é:
  *decidir a instância antes da escola começar a usar*.

### Fase 4 — Capacidade (pode começar em paralelo à Fase 0) · ~1 semana

Em ordem de custo/benefício:

1. **Polling**: jogadores da sala de 3 s → 8 s e pausar quando a aba não estiver visível
   (`document.visibilitychange` na Web — comum em celular/tablet, quando o aluno troca de app); painel do
   professor de 5 s → 10 s. Sozinho isso deve **mais que dobrar** a capacidade.
2. **Confirmar o banco em produção.** Se a VPS estiver em SQLite, migrar para Postgres (SQLite serializa
   escritas — combina com o teto de ~100 req/s).
3. **Vários processos Node** (PM2 em modo cluster ou várias unidades `systemd` atrás do Nginx) — só com
   Postgres.
4. Cache em memória de perguntas por sala (mudam pouco) e índices em `progresso(jogadorId)`,
   `jogadores(salaId)`.
5. Reescrever o `stress-test.mjs` com **perfil realista** (pausa de leitura da pergunta, polling de 8 s) e
   definir a meta: *N alunos simultâneos por instância com p95 < 1 s*.
6. Kit "subir nova instância": `docker-compose` (API + Postgres) ou script de provisionamento da VPS +
   `.env` modelo + passo a passo em `docs/`. Uma instância nova deve subir em < 30 min.
7. Futuro: trocar polling por Server-Sent Events.

### Fase 5 — Observabilidade (opcional para o piloto)

- Logs estruturados com o slug da escola, endpoint de métricas, alerta simples (UptimeRobot/Cloudflare)
  quando uma instância cair.

## 5. Ordem sugerida

```text
Semana 1  Fase 0 (segurança)        + Fase 4.1/4.2 (polling, confirmar banco)
Semana 2  Fase 1 (config + /admin)  + Fase 4.5 (teste de carga realista)
Semana 3  Fase 2 (escola/URL dinâmica na versão Web + QR Code)
Semana 4  Fase 3 (diretório + ambientes) + Fase 4.6 (kit nova instância)
```

Com as Fases 0, 1 e 4.1–4.2 prontas já dá para iniciar o piloto em **uma** instância com segurança;
as Fases 2 e 3 entram quando houver a segunda escola/servidor.

## 6. Decisões em aberto (para a equipe)

1. **Uma instância por escola ou por rede?** Sugestão: uma para a rede municipal + uma por escola particular
   grande; escolas pequenas compartilham.
2. **Chave Gemini por instância ou única?** Chave por instância divide cota e custo (cada escola/rede pode
   ter a sua); chave única é mais simples no começo.
3. **Quem é administrador?** Só a equipe técnica, ou também um coordenador por escola com acesso limitado
   (ex.: só limites de IA)?
4. **Endereço da escola na Web**: link com parâmetro (proposto, zero infraestrutura) ou subdomínio
   (`colegio-x.jornadadoconhecimento.app.br`, mais bonito, mas exige domínio personalizado por escola no
   Cloudflare Pages).
5. **Orçamento de infraestrutura**: quantas VPS para o piloto e quem paga cada uma.
6. Qual banco a VPS de produção usa hoje (SQLite ou Postgres)?

## 7. Riscos

| Risco | Mitigação |
| --- | --- |
| Expor a chave Gemini | Fase 0 antes do painel; chave só no servidor, criptografada, mascarada, com auditoria |
| Diretório central cair | Cache no Cloudflare + URL salva no dispositivo |
| Escola precisar mudar de servidor com dados | Decidir instância antes do uso; script de migração por escola |
| Custos de IA sem controle | Limite diário por professor e IA desligável por instância |
| Versões diferentes entre instâncias | Mesmo build/tag em todas; `GET /` informa a versão; atualizar todas juntas |
