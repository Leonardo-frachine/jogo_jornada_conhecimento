import {
  Body,
  Controller,
  Delete,
  Get,
  Header,
  NotFoundException,
  Param,
  ParseIntPipe,
  Patch,
  Post,
  Put,
  Query,
  Res,
} from '@nestjs/common';
import type { Response } from 'express';
import * as fs from 'node:fs';
import * as path from 'node:path';
import * as QRCode from 'qrcode';
import { ExigeAdmin, ProfessorAtual } from '../auth/acesso.decorators';
import type { ProfessorToken } from '../auth/auth.types';
import { AuditoriaService } from '../configuracoes/auditoria.service';
import { CONFIG } from '../configuracoes/configuracoes.catalogo';
import { ConfiguracoesService } from '../configuracoes/configuracoes.service';
import { DiretorioService } from '../diretorio/diretorio.service';
import { SalvarEscolaDto } from '../diretorio/dto/salvar-escola.dto';
import { SalvarInstanciaDto } from '../diretorio/dto/salvar-instancia.dto';
import { PerguntasAiService } from '../perguntas/perguntas-ai.service';
import { AdminService } from './admin.service';
import { DefinirConfiguracaoDto } from './dto/definir-configuracao.dto';

let paginaEmCache: string | undefined;

function carregarPagina(): string {
  if (paginaEmCache === undefined) {
    const candidatos = [
      path.join(__dirname, 'painel', 'index.html'),
      path.resolve(__dirname, '..', '..', 'admin', 'painel', 'index.html'),
      path.resolve(process.cwd(), 'src', 'admin', 'painel', 'index.html'),
    ];
    const encontrado = candidatos.find((candidato) => fs.existsSync(candidato));
    if (!encontrado) {
      throw new NotFoundException(
        'Pagina do painel nao encontrada no servidor.',
      );
    }
    paginaEmCache = fs.readFileSync(encontrado, 'utf8');
  }
  return paginaEmCache;
}

/**
 * Painel de administracao da instancia. A pagina em /admin e publica (so HTML);
 * todos os dados exigem token de um professor com papel "admin".
 */
@Controller('admin')
export class AdminController {
  constructor(
    private readonly adminService: AdminService,
    private readonly configuracoes: ConfiguracoesService,
    private readonly auditoria: AuditoriaService,
    private readonly diretorio: DiretorioService,
    private readonly perguntasAi: PerguntasAiService,
  ) {}

  @Get()
  pagina(@Res() resposta: Response): void {
    resposta
      .status(200)
      .setHeader('Content-Type', 'text/html; charset=utf-8')
      .setHeader('Cache-Control', 'no-store')
      .setHeader(
        'Content-Security-Policy',
        "default-src 'self'; img-src 'self' data: blob:; style-src 'self' 'unsafe-inline'; script-src 'self' 'unsafe-inline'; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'",
      )
      .setHeader('X-Content-Type-Options', 'nosniff')
      .setHeader('Referrer-Policy', 'no-referrer')
      .send(carregarPagina());
  }

  @Get('status')
  @ExigeAdmin()
  status() {
    return this.adminService.status();
  }

  @Get('configuracoes')
  @ExigeAdmin()
  listarConfiguracoes() {
    return this.configuracoes.listarParaPainel();
  }

  @Put('configuracoes/:chave')
  @ExigeAdmin()
  definirConfiguracao(
    @Param('chave') chave: string,
    @Body() dto: DefinirConfiguracaoDto,
    @ProfessorAtual() professor: ProfessorToken,
  ) {
    return this.configuracoes.definir(chave, dto.valor, professor.id);
  }

  @Delete('configuracoes/:chave')
  @ExigeAdmin()
  restaurarConfiguracao(
    @Param('chave') chave: string,
    @ProfessorAtual() professor: ProfessorToken,
  ) {
    return this.configuracoes.restaurar(chave, professor.id);
  }

  @Post('ia/testar')
  @ExigeAdmin()
  testarIa() {
    return this.perguntasAi.testarConexao();
  }

  @Get('auditoria')
  @ExigeAdmin()
  listarAuditoria(@Query('limite') limite?: string) {
    return this.auditoria.listarRecentes(Number(limite) || 50);
  }

  @Get('instancias')
  @ExigeAdmin()
  listarInstancias() {
    return this.diretorio.listarInstancias();
  }

  @Get('instancias/saude')
  @ExigeAdmin()
  saudeInstancias() {
    return this.diretorio.verificarSaude();
  }

  @Post('instancias')
  @ExigeAdmin()
  criarInstancia(
    @Body() dto: SalvarInstanciaDto,
    @ProfessorAtual() professor: ProfessorToken,
  ) {
    return this.diretorio.salvarInstancia(dto, professor.id);
  }

  @Patch('instancias/:id')
  @ExigeAdmin()
  editarInstancia(
    @Param('id', ParseIntPipe) id: number,
    @Body() dto: SalvarInstanciaDto,
    @ProfessorAtual() professor: ProfessorToken,
  ) {
    return this.diretorio.salvarInstancia(dto, professor.id, id);
  }

  @Delete('instancias/:id')
  @ExigeAdmin()
  removerInstancia(
    @Param('id', ParseIntPipe) id: number,
    @ProfessorAtual() professor: ProfessorToken,
  ) {
    return this.diretorio.removerInstancia(id, professor.id);
  }

  @Get('escolas')
  @ExigeAdmin()
  async listarEscolas() {
    const base = await this.linkBase();
    return (await this.diretorio.listarEscolas()).map((escola) => ({
      ...escola,
      link: `${base}/?escola=${escola.slug}`,
    }));
  }

  @Post('escolas')
  @ExigeAdmin()
  criarEscola(
    @Body() dto: SalvarEscolaDto,
    @ProfessorAtual() professor: ProfessorToken,
  ) {
    return this.diretorio.salvarEscola(dto, professor.id);
  }

  @Patch('escolas/:id')
  @ExigeAdmin()
  editarEscola(
    @Param('id', ParseIntPipe) id: number,
    @Body() dto: SalvarEscolaDto,
    @ProfessorAtual() professor: ProfessorToken,
  ) {
    return this.diretorio.salvarEscola(dto, professor.id, id);
  }

  @Delete('escolas/:id')
  @ExigeAdmin()
  removerEscola(
    @Param('id', ParseIntPipe) id: number,
    @ProfessorAtual() professor: ProfessorToken,
  ) {
    return this.diretorio.removerEscola(id, professor.id);
  }

  @Get('escolas/:id/qrcode.svg')
  @ExigeAdmin()
  @Header('Content-Type', 'image/svg+xml')
  @Header('Cache-Control', 'no-store')
  async qrCodeEscola(@Param('id', ParseIntPipe) id: number) {
    const escola = await this.diretorio.exigirEscola(id);
    const link = `${await this.linkBase()}/?escola=${escola.slug}`;
    return QRCode.toString(link, { type: 'svg', margin: 2, width: 320 });
  }

  private async linkBase(): Promise<string> {
    return (await this.configuracoes.obter(CONFIG.WEB_URL)).replace(/\/+$/, '');
  }
}
