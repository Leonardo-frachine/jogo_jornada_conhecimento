import type { Request } from 'express';

export const PAPEIS = {
  PROFESSOR: 'professor',
  ADMIN: 'admin',
} as const;

export type Papel = (typeof PAPEIS)[keyof typeof PAPEIS];

/** Identidade extraida de um token valido. */
export type ProfessorToken = {
  id: number;
  papel: Papel;
};

/** Conteudo assinado no JWT. `sub` segue a convencao do padrao. */
export type ConteudoToken = {
  sub: number;
  papel: Papel;
};

export type RequisicaoAutenticada = Request & {
  professor?: ProfessorToken;
};

/**
 * Onde o guard encontra o identificador a conferir, no formato "origem.campo".
 * Guards rodam antes dos pipes, entao os valores chegam como texto e sao convertidos.
 */
export type OrigemIdentificador =
  | `params.${string}`
  | `query.${string}`
  | `body.${string}`;

export type RegraAcesso =
  | { tipo: 'professor' }
  | { tipo: 'admin' }
  | { tipo: 'dono-sala'; origem: OrigemIdentificador }
  | { tipo: 'proprio-professor'; origem: OrigemIdentificador };
