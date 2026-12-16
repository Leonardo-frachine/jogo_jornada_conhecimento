import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { AuditoriaAdmin } from './auditoria-admin.entity';

@Injectable()
export class AuditoriaService {
  constructor(
    @InjectRepository(AuditoriaAdmin)
    private readonly repositorio: Repository<AuditoriaAdmin>,
  ) {}

  async registrar(
    professorId: number | null,
    acao: string,
    alvo: string,
  ): Promise<void> {
    await this.repositorio.insert({
      professorId,
      acao,
      alvo: alvo.slice(0, 160),
    });
  }

  listarRecentes(limite = 50): Promise<AuditoriaAdmin[]> {
    return this.repositorio.find({
      order: { criadoEm: 'DESC', id: 'DESC' },
      take: Math.min(Math.max(limite, 1), 200),
    });
  }
}
