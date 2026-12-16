import { Controller, Get } from '@nestjs/common';
import { AdminService } from './admin.service';

/** Identificacao publica deste servidor (usada pelo painel central para verificar a saude). */
@Controller('instancia')
export class InstanciaController {
  constructor(private readonly adminService: AdminService) {}

  @Get()
  obter() {
    return this.adminService.instanciaPublica();
  }
}
