import {
  IsBoolean,
  IsInt,
  IsOptional,
  IsString,
  Length,
  Matches,
  Min,
} from 'class-validator';

export class SalvarEscolaDto {
  @IsString()
  @Matches(/^[a-z0-9](?:[a-z0-9-]{1,38}[a-z0-9])$/, {
    message:
      'O codigo da escola usa 3 a 40 letras minusculas, numeros e hifens.',
  })
  slug: string;

  @IsString()
  @Length(2, 120)
  nome: string;

  @IsInt()
  @Min(1)
  instanciaId: number;

  @IsOptional()
  @IsBoolean()
  ativo?: boolean;

  @IsOptional()
  @IsString()
  @Length(0, 160)
  contato?: string;
}
