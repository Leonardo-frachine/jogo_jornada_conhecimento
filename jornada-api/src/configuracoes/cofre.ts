import {
  createCipheriv,
  createDecipheriv,
  createHash,
  randomBytes,
} from 'crypto';

const PREFIXO = 'v1:';

/**
 * Criptografia dos segredos guardados no banco (AES-256-GCM).
 * A chave vem de CONFIG_MASTER_KEY; na falta dela, e derivada de JWT_SECRET.
 * Trocar essa chave torna ilegiveis os segredos ja salvos: eles precisam ser informados de novo.
 */
function obterChaveMestra(): Buffer | undefined {
  const origem =
    process.env.CONFIG_MASTER_KEY?.trim() || process.env.JWT_SECRET?.trim();
  if (!origem) {
    return undefined;
  }
  return createHash('sha256').update(`jornada-config:${origem}`).digest();
}

export function cofreDisponivel(): boolean {
  return obterChaveMestra() !== undefined;
}

export function cifrar(texto: string): string {
  const chave = obterChaveMestra();
  if (!chave) {
    throw new Error('Chave mestra ausente.');
  }
  const iv = randomBytes(12);
  const cifra = createCipheriv('aes-256-gcm', chave, iv);
  const dados = Buffer.concat([cifra.update(texto, 'utf8'), cifra.final()]);
  return (
    PREFIXO + Buffer.concat([iv, cifra.getAuthTag(), dados]).toString('base64')
  );
}

export function decifrar(conteudo: string): string | undefined {
  const chave = obterChaveMestra();
  if (!chave || !conteudo.startsWith(PREFIXO)) {
    return undefined;
  }
  try {
    const bruto = Buffer.from(conteudo.slice(PREFIXO.length), 'base64');
    const decifra = createDecipheriv(
      'aes-256-gcm',
      chave,
      bruto.subarray(0, 12),
    );
    decifra.setAuthTag(bruto.subarray(12, 28));
    return Buffer.concat([
      decifra.update(bruto.subarray(28)),
      decifra.final(),
    ]).toString('utf8');
  } catch {
    return undefined;
  }
}

/** Mostra so o final do segredo, o suficiente para conferir qual chave esta em uso. */
export function mascarar(segredo: string): string {
  if (!segredo) {
    return '';
  }
  return segredo.length <= 4 ? '••••' : `••••••${segredo.slice(-4)}`;
}
