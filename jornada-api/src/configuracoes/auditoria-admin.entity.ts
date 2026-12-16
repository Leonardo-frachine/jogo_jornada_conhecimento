import {
  Column,
  CreateDateColumn,
  Entity,
  Index,
  PrimaryGeneratedColumn,
} from 'typeorm';

/** Registro de quem alterou o que no painel. Valores de segredos nunca sao gravados. */
@Entity('auditoria_admin')
export class AuditoriaAdmin {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ type: 'integer', nullable: true })
  professorId?: number | null;

  @Column({ type: 'varchar', length: 60 })
  acao: string;

  @Column({ type: 'varchar', length: 160 })
  alvo: string;

  @Index()
  @CreateDateColumn()
  criadoEm: Date;
}
