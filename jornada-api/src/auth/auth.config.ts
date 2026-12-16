import { Logger } from '@nestjs/common';
import { randomBytes } from 'crypto';

// O modo de autenticacao (transicao/obrigatorio) fica em ConfiguracoesService (auth.modo),
// alteravel pelo painel de administracao; AUTH_MODE no .env vale ate o painel definir outro.

export const DURACAO_TOKEN = process.env.JWT_EXPIRES_IN?.trim() || '12h';

let segredoGerado: string | undefined;

export function obterSegredoJwt(): string {
  const configurado = process.env.JWT_SECRET?.trim();
  if (configurado) {
    return configurado;
  }

  // Sem segredo configurado a API continua subindo, mas os logins expiram a cada reinicio.
  if (!segredoGerado) {
    segredoGerado = randomBytes(48).toString('hex');
    if (process.env.NODE_ENV !== 'test') {
      new Logger('Autenticacao').warn(
        'JWT_SECRET nao configurado: usando segredo temporario. Professores precisarao entrar de novo apos cada reinicio da API.',
      );
    }
  }
  return segredoGerado;
}
