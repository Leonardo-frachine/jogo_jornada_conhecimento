import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { DiretorioController } from './diretorio.controller';
import { DiretorioService } from './diretorio.service';
import { Escola } from './escola.entity';
import { InstanciaServidor } from './instancia-servidor.entity';

@Module({
  imports: [TypeOrmModule.forFeature([Escola, InstanciaServidor])],
  controllers: [DiretorioController],
  providers: [DiretorioService],
  exports: [DiretorioService],
})
export class DiretorioModule {}
