export type TipoConfiguracao =
  | 'texto'
  | 'segredo'
  | 'booleano'
  | 'inteiro'
  | 'opcao';

export type DefinicaoConfiguracao = {
  chave: string;
  grupo: string;
  titulo: string;
  descricao: string;
  tipo: TipoConfiguracao;
  // Variavel de ambiente usada quando o painel ainda nao definiu um valor.
  env?: string;
  padrao: string;
  opcoes?: readonly string[];
  minimo?: number;
  maximo?: number;
  padraoTexto?: RegExp;
  tamanhoMaximo?: number;
};

export const CONFIG = {
  IA_HABILITADA: 'ia.habilitada',
  IA_CHAVE: 'ia.gemini.chave',
  IA_MODELO: 'ia.gemini.modelo',
  IA_LIMITE_24H: 'ia.limite_24h_professor',
  AUTH_MODO: 'auth.modo',
  INSTANCIA_NOME: 'instancia.nome',
  INSTANCIA_AMBIENTE: 'instancia.ambiente',
  WEB_URL: 'web.url',
} as const;

export type ChaveConfiguracao = (typeof CONFIG)[keyof typeof CONFIG];

/** Tudo o que o painel pode alterar. Chaves fora deste catalogo sao recusadas. */
export const CATALOGO: readonly DefinicaoConfiguracao[] = [
  {
    chave: CONFIG.IA_HABILITADA,
    grupo: 'Inteligencia artificial',
    titulo: 'Geração de perguntas por IA',
    descricao:
      'Liga ou desliga a geração de perguntas com o Google Gemini neste servidor.',
    tipo: 'booleano',
    env: 'IA_ENABLED',
    padrao: 'false',
  },
  {
    chave: CONFIG.IA_CHAVE,
    grupo: 'Inteligencia artificial',
    titulo: 'Chave da API Gemini',
    descricao:
      'Fica só no servidor, criptografada. O jogo nunca recebe esta chave.',
    tipo: 'segredo',
    env: 'GEMINI_API_KEY',
    padrao: '',
    tamanhoMaximo: 200,
  },
  {
    chave: CONFIG.IA_MODELO,
    grupo: 'Inteligencia artificial',
    titulo: 'Modelo do Gemini',
    descricao: 'Exemplo: gemini-2.5-flash.',
    tipo: 'texto',
    env: 'GEMINI_MODEL',
    padrao: 'gemini-2.5-flash',
    padraoTexto: /^[a-z0-9][a-z0-9.-]{2,60}$/,
  },
  {
    chave: CONFIG.IA_LIMITE_24H,
    grupo: 'Inteligencia artificial',
    titulo: 'Limite de gerações por professor (24 h)',
    descricao:
      'Quantas vezes cada professor pode gerar perguntas por IA em 24 horas. 0 = sem limite.',
    tipo: 'inteiro',
    padrao: '30',
    minimo: 0,
    maximo: 1000,
  },
  {
    chave: CONFIG.AUTH_MODO,
    grupo: 'Seguranca',
    titulo: 'Modo de autenticação',
    descricao:
      'Transição aceita versões antigas do jogo sem login por token. Obrigatório exige token em todas as rotas do professor.',
    tipo: 'opcao',
    env: 'AUTH_MODE',
    padrao: 'transicao',
    opcoes: ['transicao', 'obrigatorio'],
  },
  {
    chave: CONFIG.INSTANCIA_NOME,
    grupo: 'Servidor',
    titulo: 'Nome deste servidor',
    descricao:
      'Aparece no painel e na rota pública /instancia. Exemplo: Rede municipal de Toledo.',
    tipo: 'texto',
    env: 'INSTANCIA_NOME',
    padrao: 'Jornada do Conhecimento',
    tamanhoMaximo: 80,
  },
  {
    chave: CONFIG.INSTANCIA_AMBIENTE,
    grupo: 'Servidor',
    titulo: 'Ambiente',
    descricao:
      'Identifica se este servidor é de produção, homologação ou desenvolvimento.',
    tipo: 'opcao',
    env: 'INSTANCIA_AMBIENTE',
    padrao: 'producao',
    opcoes: ['producao', 'homologacao', 'desenvolvimento'],
  },
  {
    chave: CONFIG.WEB_URL,
    grupo: 'Servidor',
    titulo: 'Endereço do jogo Web',
    descricao:
      'Base dos links e QR Codes das escolas (o link vira <endereço>/?escola=<código>).',
    tipo: 'texto',
    env: 'WEB_URL',
    padrao: 'https://jornadadoconhecimento.app.br',
    padraoTexto: /^https:\/\/[a-z0-9.-]+(:\d+)?(\/[\w./-]*)?$/i,
    tamanhoMaximo: 200,
  },
];

export function obterDefinicao(
  chave: string,
): DefinicaoConfiguracao | undefined {
  return CATALOGO.find((definicao) => definicao.chave === chave);
}
