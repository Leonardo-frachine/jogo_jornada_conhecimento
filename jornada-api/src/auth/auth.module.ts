import { Global, Module } from '@nestjs/common';
import { APP_GUARD } from '@nestjs/core';
import { JwtModule } from '@nestjs/jwt';
import { ThrottlerModule } from '@nestjs/throttler';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Sala } from '../salas/sala.entity';
import { AcessoGuard } from './acesso.guard';
import { DURACAO_TOKEN, obterSegredoJwt } from './auth.config';
import { AuthService } from './auth.service';
import { LimiteRequisicoesGuard } from './limite-requisicoes.guard';

@Global()
@Module({
  imports: [
    TypeOrmModule.forFeature([Sala]),
    JwtModule.registerAsync({
      useFactory: () => ({
        secret: obterSegredoJwt(),
        signOptions: { expiresIn: DURACAO_TOKEN as `${number}h` },
      }),
    }),
    // O limite so vale nas rotas que usam LimiteRequisicoesGuard (login, cadastro e IA);
    // o fluxo do aluno nao e limitado, pois uma escola inteira pode compartilhar um IP.
    ThrottlerModule.forRoot([{ name: 'padrao', ttl: 60_000, limit: 20 }]),
  ],
  providers: [
    AuthService,
    LimiteRequisicoesGuard,
    { provide: APP_GUARD, useClass: AcessoGuard },
  ],
  exports: [AuthService, LimiteRequisicoesGuard],
})
export class AuthModule {}
