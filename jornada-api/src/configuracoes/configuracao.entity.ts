import { Column, Entity, PrimaryColumn, UpdateDateColumn } from 'typeorm';

/**
 * Valor definido pelo painel de administracao. Itens sem linha nesta tabela usam a
 * variavel de ambiente correspondente ou o padrao do catalogo.
 */
@Entity('configuracoes')
export class Configuracao {
  @PrimaryColumn({ type: 'varchar', length: 80 })
  chave: string;

  // Segredos (como a chave do Gemini) ficam criptografados com AES-256-GCM.
  @Column({ type: 'text' })
  valor: string;

  @Column({ default: false })
  criptografado: boolean;

  @Column({ type: 'integer', nullable: true })
  atualizadoPor?: number | null;

  @UpdateDateColumn()
  atualizadoEm: Date;
}
