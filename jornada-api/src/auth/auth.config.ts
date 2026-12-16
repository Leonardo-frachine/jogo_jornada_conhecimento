import { Logger } from '@nestjs/common';
import { randomBytes } from 'crypto';

/**
 * "transicao" (padrao): requisicoes sem token continuam aceitas, como antes da autenticacao,
 * para nao quebrar clientes antigos em cache (PWA). Com token, a identidade e a posse da sala
 * sao sempre conferidas.
 * "obrigatorio": rotas do professor exigem token valido.
 */
export type ModoAutenticacao = 'transicao' | 'obrigatorio';

export function obterModoAutenticacao(): ModoAutenticacao {
  return process.env.AUTH_MODE?.trim().toLowerCase() === 'obrigatorio'
    ? 'obrigatorio'
    : 'transicao';
}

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
