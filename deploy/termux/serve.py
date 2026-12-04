"""Servidor estatico da versao Web do Jornada do Conhecimento (auto-hospedagem).

Alternativa ao Cloudflare Pages: roda atras de um Cloudflare Tunnel (que fornece
o HTTPS publico) e serve a release apontada pelo link simbolico ``current``.

Variaveis de ambiente opcionais:
  JORNADA_WEB_HOST  endereco de escuta (padrao 127.0.0.1)
  JORNADA_WEB_PORT  porta de escuta   (padrao 8090)
"""
import os
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

BIND = (os.environ.get("JORNADA_WEB_HOST", "127.0.0.1"), int(os.environ.get("JORNADA_WEB_PORT", "8090")))


class JornadaWebHandler(SimpleHTTPRequestHandler):
    extensions_map = {
        **SimpleHTTPRequestHandler.extensions_map,
        ".wasm": "application/wasm",
        ".pck": "application/octet-stream",
        ".js": "text/javascript",
        ".html": "text/html; charset=utf-8",
    }

    def end_headers(self):
        # O navegador revalida (If-Modified-Since) e recebe 304 quando nada mudou.
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()


web_root = Path(__file__).resolve().parent / "current"
handler = partial(JornadaWebHandler, directory=str(web_root))
with ThreadingHTTPServer(BIND, handler) as server:
    server.serve_forever()
