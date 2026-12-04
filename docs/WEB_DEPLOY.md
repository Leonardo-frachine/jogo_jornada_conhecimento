# Versão Web — build e publicação

A versão Web (HTML5/WebAssembly) é gerada a partir deste repositório e publicada em
**https://jornadadoconhecimento.app.br**. O build exportado **não é versionado** (`/build/` está no
`.gitignore`): ele é gerado a cada publicação.

> Este repositório centraliza o que antes estava em `Mariott0/jornada-web` (build publicado)
> e `Mariott0/jornada-api` (API, em `jornada-api/`).

## Arquivos envolvidos

| Caminho | Função |
| --- | --- |
| `export_presets.cfg` → preset **Web** | Exportação sem threads (dispensa cabeçalhos COOP/COEP), PWA ligado |
| `web/jornada-web.html` | Shell HTML personalizado da página do jogo |
| `web/offline.html` | Página exibida pelo PWA sem conexão |
| `web/_headers` | Cabeçalhos de cache usados pelo Cloudflare Pages |
| `.github/workflows/web.yml` | Exporta pelo Godot e publica no Cloudflare Pages |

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
