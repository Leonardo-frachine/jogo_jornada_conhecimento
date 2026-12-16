import 'dotenv/config';
import { NestFactory } from '@nestjs/core';
import { getRepositoryToken } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { AppModule } from '../app.module';
import { PAPEIS } from '../auth/auth.types';
import { Professor } from '../professores/professor.entity';

/**
 * Concede ou retira o papel de administrador de um professor ja cadastrado.
 * Nao existe rota HTTP para isso de proposito: so quem tem acesso ao servidor promove alguem.
 *
 *   npm run admin:promover -- professor@escola.com
 *   npm run admin:promover -- professor@escola.com --remover
 */
async function main(): Promise<void> {
  const argumentos = process.argv.slice(2);
  const email = argumentos
    .find((valor) => !valor.startsWith('--'))
    ?.trim()
    .toLowerCase();
  const remover = argumentos.includes('--remover');

  if (!email) {
    console.error('Uso: npm run admin:promover -- <email> [--remover]');
    process.exitCode = 2;
    return;
  }

  const app = await NestFactory.createApplicationContext(AppModule, {
    logger: ['error', 'warn'],
  });
  try {
    const repositorio = app.get<Repository<Professor>>(
      getRepositoryToken(Professor),
    );
    const professor = await repositorio.findOne({ where: { email } });
    if (!professor) {
      console.error(`Nenhum professor cadastrado com o e-mail ${email}.`);
      process.exitCode = 1;
      return;
    }

    const papel = remover ? PAPEIS.PROFESSOR : PAPEIS.ADMIN;
    await repositorio.update(professor.id, { papel });
    console.log(
      `${professor.nome} <${email}> agora tem o papel "${papel}". Ele precisa entrar de novo para o token refletir a mudanca.`,
    );
  } finally {
    await app.close();
  }
}

main().catch((erro) => {
  console.error('Falha ao alterar o papel:', erro);
  process.exitCode = 1;
});
