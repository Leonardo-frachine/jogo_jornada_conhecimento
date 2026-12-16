import {
  createParamDecorator,
  ExecutionContext,
  SetMetadata,
} from '@nestjs/common';
import { REGRA_ACESSO } from './acesso.guard';
import type {
  OrigemIdentificador,
  ProfessorToken,
  RegraAcesso,
  RequisicaoAutenticada,
} from './auth.types';

const regra = (valor: RegraAcesso) => SetMetadata(REGRA_ACESSO, valor);

/** Qualquer professor autenticado. */
export const ExigeProfessor = () => regra({ tipo: 'professor' });

/** Somente administradores (sempre exige token, inclusive no modo transicao). */
export const ExigeAdmin = () => regra({ tipo: 'admin' });

/** Professor dono da sala indicada (administradores tambem passam). */
export const ExigeDonoDaSala = (origem: OrigemIdentificador) =>
  regra({ tipo: 'dono-sala', origem });

/** O identificador informado precisa ser o do proprio professor do token. */
export const ExigeProprioProfessor = (origem: OrigemIdentificador) =>
  regra({ tipo: 'proprio-professor', origem });

/** Professor do token; `undefined` quando o cliente antigo nao enviou token (modo transicao). */
export const ProfessorAtual = createParamDecorator(
  (_dados: unknown, context: ExecutionContext): ProfessorToken | undefined =>
    context.switchToHttp().getRequest<RequisicaoAutenticada>().professor,
);
