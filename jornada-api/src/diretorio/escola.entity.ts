import {
  Column,
  CreateDateColumn,
  Entity,
  JoinColumn,
  ManyToOne,
  PrimaryGeneratedColumn,
  UpdateDateColumn,
} from 'typeorm';
import { InstanciaServidor } from './instancia-servidor.entity';

/** Escola (ou rede) e o servidor que a atende. O slug vai no link: ?escola=<slug>. */
@Entity('escolas')
export class Escola {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ unique: true, length: 40 })
  slug: string;

  @Column({ length: 120 })
  nome: string;

  @Column({ type: 'integer' })
  instanciaId: number;

  @ManyToOne(() => InstanciaServidor, { onDelete: 'RESTRICT' })
  @JoinColumn({ name: 'instanciaId' })
  instancia?: InstanciaServidor;

  @Column({ default: true })
  ativo: boolean;

  @Column({ type: 'varchar', length: 160, nullable: true })
  contato?: string | null;

  @CreateDateColumn()
  criadoEm: Date;

  @UpdateDateColumn()
  atualizadoEm: Date;
}
