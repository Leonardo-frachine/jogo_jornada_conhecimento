import { Global, Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { AuditoriaAdmin } from './auditoria-admin.entity';
import { AuditoriaService } from './auditoria.service';
import { Configuracao } from './configuracao.entity';
import { ConfiguracoesService } from './configuracoes.service';

/** Global: autenticacao, IA e painel consultam as configuracoes da instancia. */
@Global()
@Module({
  imports: [TypeOrmModule.forFeature([Configuracao, AuditoriaAdmin])],
  providers: [ConfiguracoesService, AuditoriaService],
  exports: [ConfiguracoesService, AuditoriaService],
})
export class ConfiguracoesModule {}
