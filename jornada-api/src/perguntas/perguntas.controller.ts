import {
  Body,
  Controller,
  Delete,
  Get,
  Header,
  Param,
  ParseArrayPipe,
  ParseIntPipe,
  Patch,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { ExigeDonoDaSala } from '../auth/acesso.decorators';
import { LimiteRequisicoesGuard } from '../auth/limite-requisicoes.guard';
import { GerarPerguntasIaDto } from './dto/gerar-perguntas-ia.dto';
import { PerguntasService } from './perguntas.service';
import { PerguntasAiService } from './perguntas-ai.service';
import { LimiteIaService } from './limite-ia.service';
import { AtualizarPerguntaDto } from './dto/atualizar-pergunta.dto';
import { CriarPerguntaDto } from './dto/criar-pergunta.dto';
import { ImportarPerguntasCsvDto } from './dto/importar-perguntas-csv.dto';
import { ImportarPerguntasPlanilhaDto } from './dto/importar-perguntas-planilha.dto';
import { SalvarPerguntaGeradaDto } from './dto/salvar-perguntas-geradas.dto';

@Controller('perguntas')
// Reune rotas de CRUD, importacao, exportacao e geracao assistida de perguntas.
export class PerguntasController {
  constructor(
    private readonly perguntasService: PerguntasService,
    private readonly perguntasAiService: PerguntasAiService,
    private readonly limiteIaService: LimiteIaService,
  ) {}

  @Post()
  @ExigeDonoDaSala('body.salaId')
  criar(@Body() criarPerguntaDto: CriarPerguntaDto) {
    // Cadastra manualmente uma pergunta na sala indicada pelo DTO.
    return this.perguntasService.criar(criarPerguntaDto);
  }

  @Post('importar-csv')
  @ExigeDonoDaSala('body.salaId')
  importarCsv(@Body() importarPerguntasCsvDto: ImportarPerguntasCsvDto) {
    // Importa texto CSV legado associado a uma sala especifica.
    return this.perguntasService.importarCsv(
      importarPerguntasCsvDto.csv,
      importarPerguntasCsvDto.salaId,
    );
  }

  @Post('importar-planilha')
  @ExigeDonoDaSala('body.salaId')
  importarPlanilha(
    @Body() importarPerguntasPlanilhaDto: ImportarPerguntasPlanilhaDto,
  ) {
    // Decodifica e importa CSV/XLSX enviado como base64.
    return this.perguntasService.importarPlanilha(
      importarPerguntasPlanilhaDto.fileName,
      importarPerguntasPlanilhaDto.contentBase64,
      importarPerguntasPlanilhaDto.salaId,
    );
  }

  @Post('gerar-ia')
  @ExigeDonoDaSala('body.salaId')
  // Cada geracao consome cota paga do Gemini: no maximo 10 a cada 10 minutos.
  @UseGuards(LimiteRequisicoesGuard)
  @Throttle({ padrao: { limit: 10, ttl: 600_000 } })
  async gerarComIa(@Body() gerarPerguntasIaDto: GerarPerguntasIaDto) {
    // Valida a sala e o limite do professor antes de consumir quota do provedor de IA.
    const sala = await this.perguntasService.validarSalaExistente(
      gerarPerguntasIaDto.salaId,
    );
    await this.limiteIaService.garantirDisponivel(sala.professorId);
    const resultado =
      await this.perguntasAiService.gerarPerguntas(gerarPerguntasIaDto);
    await this.limiteIaService.registrar(
      sala.professorId,
      sala.id,
      resultado.total,
    );
    return resultado;
  }

  @Post('salvar-geradas')
  @ExigeDonoDaSala('query.salaId')
  salvarGeradas(
    @Body(
      new ParseArrayPipe({
        items: SalvarPerguntaGeradaDto,
      }),
    )
    perguntasGeradas: SalvarPerguntaGeradaDto[],
    @Query('salaId', ParseIntPipe) salaId: number,
  ) {
    // Persiste apenas o subconjunto de perguntas revisado e aprovado pelo professor.
    return this.perguntasService.salvarGeradas(perguntasGeradas, salaId);
  }

  @Get()
  @ExigeDonoDaSala('query.salaId')
  listar(@Query('salaId', ParseIntPipe) salaId: number) {
    // O salaId obrigatorio evita misturar bancos de perguntas.
    return this.perguntasService.listar(salaId);
  }

  @Get('exportar-csv')
  @ExigeDonoDaSala('query.salaId')
  @Header('Content-Type', 'text/csv; charset=utf-8')
  exportarCsv(@Query('salaId', ParseIntPipe) salaId: number) {
    // Exporta o banco ativo da sala em formato reutilizavel.
    return this.perguntasService.exportarCsv(salaId);
  }

  @Get('aleatoria')
  buscarAleatoria(@Query('salaId', ParseIntPipe) salaId: number) {
    // Sorteia exclusivamente entre perguntas ativas da turma.
    return this.perguntasService.buscarAleatoria(salaId);
  }

  @Get(':id')
  buscarPorId(
    @Param('id', ParseIntPipe) id: number,
    @Query('salaId', ParseIntPipe) salaId: number,
  ) {
    // Combina ID da pergunta e sala para bloquear acesso cruzado.
    return this.perguntasService.buscarPorId(id, salaId);
  }

  @Patch(':id')
  @ExigeDonoDaSala('query.salaId')
  atualizar(
    @Param('id', ParseIntPipe) id: number,
    @Query('salaId', ParseIntPipe) salaId: number,
    @Body() atualizarPerguntaDto: AtualizarPerguntaDto,
  ) {
    // Atualiza parcialmente uma pergunta pertencente a sala.
    return this.perguntasService.atualizar(id, salaId, atualizarPerguntaDto);
  }

  @Delete(':id')
  @ExigeDonoDaSala('query.salaId')
  remover(
    @Param('id', ParseIntPipe) id: number,
    @Query('salaId', ParseIntPipe) salaId: number,
  ) {
    // Faz exclusao logica individual para preservar historico.
    return this.perguntasService.remover(id, salaId);
  }

  @Delete()
  @ExigeDonoDaSala('query.salaId')
  removerTodas(@Query('salaId', ParseIntPipe) salaId: number) {
    // Desativa em lote somente as perguntas da sala selecionada.
    return this.perguntasService.removerTodasDaSala(salaId);
  }
}
