import {
  Column,
  CreateDateColumn,
  Entity,
  Index,
  PrimaryGeneratedColumn,
} from 'typeorm';

/** Cada geracao por IA concluida, para aplicar o limite por professor e mostrar o uso no painel. */
@Entity('uso_ia')
@Index(['professorId', 'criadoEm'])
export class UsoIa {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ type: 'integer' })
  professorId: number;

  @Column({ type: 'integer' })
  salaId: number;

  @Column({ type: 'integer' })
  quantidadePerguntas: number;

  @CreateDateColumn()
  criadoEm: Date;
}
