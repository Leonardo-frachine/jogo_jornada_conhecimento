import { Injectable, UnauthorizedException } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import {
  PAPEIS,
  type ConteudoToken,
  type Papel,
  type ProfessorToken,
} from './auth.types';

@Injectable()
export class AuthService {
  constructor(private readonly jwtService: JwtService) {}

  emitirToken(professor: { id: number; papel?: string | null }): string {
    const conteudo: ConteudoToken = {
      sub: professor.id,
      papel: normalizarPapel(professor.papel),
    };
    return this.jwtService.sign(conteudo);
  }

  validarToken(token: string): ProfessorToken {
    try {
      const conteudo = this.jwtService.verify<ConteudoToken>(token);
      const id = Number(conteudo.sub);
      if (!Number.isInteger(id) || id <= 0) {
        throw new Error('Identificador invalido no token.');
      }
      return { id, papel: normalizarPapel(conteudo.papel) };
    } catch {
      throw new UnauthorizedException(
        'Sua sessao expirou. Entre novamente para continuar.',
      );
    }
  }
}

export function normalizarPapel(papel: unknown): Papel {
  return papel === PAPEIS.ADMIN ? PAPEIS.ADMIN : PAPEIS.PROFESSOR;
}
