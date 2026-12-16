import { IsDefined } from 'class-validator';

export class DefinirConfiguracaoDto {
  // O tipo de cada valor e validado pelo catalogo de configuracoes.
  @IsDefined()
  valor: string | number | boolean;
}
