#!/usr/bin/env node
// Monta uma release da versão Web no formato servido pelo S10 (jornadadoconhecimento.app.br).
//
// Uso:
//   godot --headless --path . --export-release "Web" build/web/<release>.html
//   node deploy/web/montar-release.mjs build/web <release>
//
// <release> segue o padrão jornada-AAAAMMDDHH. O Godot gera o motor (.js/.wasm), o pacote (.pck)
// e os ícones; esta etapa substitui a página, o manifest, o service worker e a página offline
// pelos modelos desta pasta, que são os mesmos da build publicada em 03/12/2026.
// Ao final, a pasta contém index.html e <release>.pck.gz, prontos para enviar ao servidor.

import { createReadStream, createWriteStream, existsSync, readFileSync, statSync, writeFileSync, copyFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { pipeline } from 'node:stream/promises';
import { createGzip, constants } from 'node:zlib';

const modelos = dirname(fileURLToPath(import.meta.url));
const [destino, release] = process.argv.slice(2);
// Servidor que responde /diretorio/escolas/:codigo (o painel central).
const diretorio = (process.env.DIRETORIO_URL || 'https://api.nathanmariotto.com.br').replace(/\/+$/, '');

if (!destino || !/^jornada-\d{10}$/.test(release ?? '')) {
  console.error('Uso: node deploy/web/montar-release.mjs <pasta-do-build> jornada-AAAAMMDDHH');
  process.exit(2);
}

const arquivo = (sufixo) => join(destino, `${release}${sufixo}`);
for (const sufixo of ['.js', '.wasm', '.pck']) {
  if (!existsSync(arquivo(sufixo))) {
    console.error(`Arquivo exportado nao encontrado: ${arquivo(sufixo)}`);
    process.exit(1);
  }
}

const preencher = (modelo, valores) =>
  Object.entries(valores).reduce(
    (texto, [chave, valor]) => texto.split(`{{${chave}}}`).join(valor),
    readFileSync(join(modelos, modelo), 'utf8'),
  );

// O carregador do Godot usa os tamanhos para mostrar o progresso do download.
const tamanhos = JSON.stringify({
  [`${release}.pck`]: statSync(arquivo('.pck')).size,
  [`${release}.wasm`]: statSync(arquivo('.wasm')).size,
});

const pagina = preencher('index.template.html', {
  RELEASE: release,
  FILE_SIZES: tamanhos,
  DIRETORIO_URL: diretorio,
});
writeFileSync(arquivo('.html'), pagina);
writeFileSync(join(destino, 'index.html'), pagina);
writeFileSync(arquivo('.service.worker.js'), preencher('service-worker.template.js', { RELEASE: release }));
writeFileSync(arquivo('.manifest.json'), preencher('manifest.template.json', { RELEASE: release }));
copyFileSync(join(modelos, 'offline.html'), arquivo('.offline.html'));
copyFileSync(join(modelos, 'icone-192.png'), arquivo('.192x192.png'));
// Ícone reduzido (96 px): também aparece como logo na tela de carregamento.
copyFileSync(join(modelos, 'icone-96.png'), arquivo('.icon.png'));

// O servidor entrega o .pck comprimido quando o navegador aceita gzip.
await pipeline(
  createReadStream(arquivo('.pck')),
  createGzip({ level: constants.Z_BEST_COMPRESSION }),
  createWriteStream(arquivo('.pck.gz')),
);

console.log(`Release ${release} montada em ${destino}.`);
