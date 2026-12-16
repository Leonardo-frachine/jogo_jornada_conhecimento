import {
  Column,
  CreateDateColumn,
  Entity,
  PrimaryGeneratedColumn,
  UpdateDateColumn,
} from 'typeorm';

/** Um servidor da API (jornada-api + banco) que atende uma ou mais escolas. */
@Entity('instancias')
export class InstanciaServidor {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ unique: true, length: 80 })
  nome: string;

  // Endereco publico da API, sem barra no final. Ex.: https://api.nathanmariotto.com.br
  @Column({ length: 200 })
  url: string;

  @Column({ type: 'varchar', length: 20, default: 'producao' })
  ambiente: string;

  @Column({ default: true })
  ativo: boolean;

  @CreateDateColumn()
  criadoEm: Date;

  @UpdateDateColumn()
  atualizadoEm: Date;
}
