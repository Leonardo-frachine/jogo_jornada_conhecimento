# Versão Web — build e publicação

A versão Web (HTML5/WebAssembly) é gerada a partir deste repositório e publicada em
**https://jornadadoconhecimento.app.br**. O build exportado **não é versionado** (`/build/` está no
`.gitignore`): ele é gerado a cada publicação.

> Este repositório centraliza o que antes estava em `Mariott0/jornada-web` (build publicado),
> `Mariott0/jornada-web-claude` (scripts do servidor) e `Mariott0/jornada-api` (API, em `jornada-api/`).

## Arquivos envolvidos

| Caminho | Função |
| --- | --- |
| `export_presets.cfg` → preset **Web** | Exportação sem threads (dispensa cabeçalhos COOP/COEP), PWA ligado |
| `web/jornada-web.html` | Shell HTML personalizado da página do jogo |
| `web/offline.html` | Página exibida pelo PWA sem conexão |
| `web/_headers` | Cabeçalhos de cache usados pelo Cloudflare Pages |
| `.github/workflows/web.yml` | Exporta pelo Godot e publica no Cloudflare Pages |
| `deploy/termux/` | Alternativa: servidor estático próprio atrás de um Cloudflare Tunnel |

## Publicação automática (GitHub Actions + Cloudflare Pages)

A cada push na `main` (exceto mudanças só na API ou na documentação) — ou manualmente em
**Actions → Web (Cloudflare Pages) → Run workflow** — o workflow:

1. instala o Godot 4.6.1 e os templates de exportação;
2. exporta o preset **Web** como `jornada-<AAAAMMDDHH>.*` e copia a página para `index.html`
   (o nome versionado permite cache longo sem servir arquivos antigos);
3. publica a pasta no projeto `jornada-do-conhecimento` do Cloudflare Pages.

### Configuração inicial (uma vez)

1. Cloudflare → **My Profile → API Tokens → Create Token** com a permissão
   *Account → Cloudflare Pages → Edit*.
2. GitHub → **Settings → Secrets and variables → Actions** do repositório:
   - `CLOUDFLARE_API_TOKEN` — o token acima;
   - `CLOUDFLARE_ACCOUNT_ID` — ID da conta (aparece em Workers & Pages).
3. Rodar o workflow uma vez e conferir em `https://jornada-do-conhecimento.pages.dev`.
4. Cloudflare → **Workers & Pages → jornada-do-conhecimento → Custom domains**: adicionar
   `jornadadoconhecimento.app.br` e `www.jornadadoconhecimento.app.br`.
   Antes, remover essas duas rotas do túnel `jornada-api` (Networking → Tunnels → Routes),
   senão os registros DNS entram em conflito.

## Build local

```bash
godot --headless --path . --export-release "Web" build/web/index.html
```

O preset **Web (teste local)** gera em `build/web-teste/` com a feature `teste_local`.
A página só inicia em contexto seguro (HTTPS ou `localhost`).

## Alternativa: servidor próprio (Termux/Linux atrás de Cloudflare Tunnel)

```
Navegador ──HTTPS──> Cloudflare ──túnel──> 127.0.0.1:8090 (deploy/termux/serve.py)
```

- Pasta no servidor: `~/jornada-web/`
  - `releases/<data-hora>/` — uma pasta por versão; `current` → link para a ativa
  - `serve.py` — copiado de `deploy/termux/serve.py` (porta via `JORNADA_WEB_PORT`, padrão 8090)
- Serviço runit (Termux): copiar `deploy/termux/runit/` para `$PREFIX/var/service/jornada-web/`
  e usar `sv status|restart jornada-web`.

Publicar uma versão:

```bash
REL=$(date +%Y%m%d-%H%M%S)
ssh -p 8022 <usuario>@<servidor> "mkdir -p ~/jornada-web/releases/$REL"
scp -P 8022 build/web/* <usuario>@<servidor>:jornada-web/releases/$REL/
ssh -p 8022 <usuario>@<servidor> "cd ~/jornada-web && ln -sfn releases/$REL current"
```
