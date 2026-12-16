import { Controller, Get, Header, Param } from '@nestjs/common';
import { DiretorioService } from './diretorio.service';

/** Rota publica consultada pela pagina do jogo antes de carregar. */
@Controller('diretorio')
export class DiretorioController {
  constructor(private readonly diretorioService: DiretorioService) {}

  @Get('escolas/:slug')
  // O Cloudflare pode guardar a resposta por 5 minutos, aliviando o servidor central.
  @Header('Cache-Control', 'public, max-age=300')
  resolverEscola(@Param('slug') slug: string) {
    return this.diretorioService.resolverEscola(slug);
  }
}
