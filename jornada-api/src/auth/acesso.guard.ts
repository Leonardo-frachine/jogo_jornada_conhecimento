import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { Sala } from '../salas/sala.entity';
import { ConfiguracoesService } from '../configuracoes/configuracoes.service';
import { AuthService } from './auth.service';
import {
  PAPEIS,
  type OrigemIdentificador,
  type RegraAcesso,
  type RequisicaoAutenticada,
} from './auth.types';

export const REGRA_ACESSO = 'regraAcesso';

/**
 * Aplica a regra declarada na rota (ver acesso.decorators.ts).
 * Rotas sem regra continuam publicas: fluxo do aluno por codigo de sala.
 */
@Injectable()
export class AcessoGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly authService: AuthService,
    private readonly configuracoes: ConfiguracoesService,
    @InjectRepository(Sala)
    private readonly salaRepository: Repository<Sala>,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const regra = this.reflector.getAllAndOverride<RegraAcesso | undefined>(
      REGRA_ACESSO,
      [context.getHandler(), context.getClass()],
    );
    if (!regra) {
      return true;
    }

    const requisicao = context
      .switchToHttp()
      .getRequest<RequisicaoAutenticada>();
    const token = extrairBearer(requisicao.headers.authorization);

    if (token) {
      requisicao.professor = this.authService.validarToken(token);
    } else if (
      regra.tipo === 'admin' ||
      (await this.configuracoes.modoAutenticacao()) === 'obrigatorio'
    ) {
      throw new UnauthorizedException(
        'Entre com sua conta de professor para continuar.',
      );
    } else {
      // Modo transicao: cliente antigo sem token mantem o comportamento anterior.
      return true;
    }

    const professor = requisicao.professor;
    const ehAdmin = professor.papel === PAPEIS.ADMIN;

    switch (regra.tipo) {
      case 'professor':
        return true;
      case 'admin':
        if (!ehAdmin) {
          throw new ForbiddenException('Acesso restrito a administradores.');
        }
        return true;
      case 'proprio-professor': {
        const professorId = lerIdentificador(requisicao, regra.origem);
        if (
          professorId !== undefined &&
          professorId !== professor.id &&
          !ehAdmin
        ) {
          throw new ForbiddenException(
            'Voce so pode acessar os dados da sua conta.',
          );
        }
        return true;
      }
      case 'dono-sala': {
        const salaId = lerIdentificador(requisicao, regra.origem);
        // Identificador ausente ou invalido fica para os pipes/servicos responderem 400/404.
        if (salaId === undefined || ehAdmin) {
          return true;
        }
        const sala = await this.salaRepository.findOne({
          where: { id: salaId },
          select: { id: true, professorId: true },
        });
        if (sala && sala.professorId !== professor.id) {
          throw new ForbiddenException('Esta sala pertence a outro professor.');
        }
        return true;
      }
    }
  }
}

export function extrairBearer(
  cabecalho: string | undefined,
): string | undefined {
  const [esquema, token] = (cabecalho ?? '').trim().split(/\s+/);
  return esquema?.toLowerCase() === 'bearer' && token ? token : undefined;
}

function lerIdentificador(
  requisicao: RequisicaoAutenticada,
  origem: OrigemIdentificador,
): number | undefined {
  const [fonte, campo] = origem.split('.') as [
    'params' | 'query' | 'body',
    string,
  ];
  const conteudo = requisicao[fonte] as Record<string, unknown> | undefined;
  const valor = Number(conteudo?.[campo]);
  return Number.isInteger(valor) && valor > 0 ? valor : undefined;
}
