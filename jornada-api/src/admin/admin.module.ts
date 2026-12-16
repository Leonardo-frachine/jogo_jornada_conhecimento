import { Module } from '@nestjs/common';
import { DiretorioModule } from '../diretorio/diretorio.module';
import { PerguntasModule } from '../perguntas/perguntas.module';
import { AdminController } from './admin.controller';
import { AdminService } from './admin.service';
import { InstanciaController } from './instancia.controller';

@Module({
  imports: [DiretorioModule, PerguntasModule],
  controllers: [AdminController, InstanciaController],
  providers: [AdminService],
})
export class AdminModule {}
