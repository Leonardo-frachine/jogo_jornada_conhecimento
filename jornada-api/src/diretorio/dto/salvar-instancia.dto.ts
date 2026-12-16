import {
  IsBoolean,
  IsIn,
  IsOptional,
  IsString,
  Length,
  Matches,
} from 'class-validator';

export class SalvarInstanciaDto {
  @IsString()
  @Length(2, 80)
  nome: string;

  // So HTTPS (ou http://localhost para testes locais), sem barra final.
  @IsString()
  @Length(8, 200)
  @Matches(
    /^(https:\/\/[a-z0-9.-]+(:\d+)?|http:\/\/(localhost|127\.0\.0\.1)(:\d+)?)(\/[\w./-]*)?$/i,
    {
      message: 'Use um endereco https:// valido (sem barra no final).',
    },
  )
  url: string;

  @IsOptional()
  @IsIn(['producao', 'homologacao', 'desenvolvimento'])
  ambiente?: string;

  @IsOptional()
  @IsBoolean()
  ativo?: boolean;
}
