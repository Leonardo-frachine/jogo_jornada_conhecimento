import { Injectable } from '@nestjs/common';
import { ThrottlerGuard } from '@nestjs/throttler';
import type { RequisicaoAutenticada } from './auth.types';

/**
 * Limite de requisicoes por origem. Atras do Cloudflare Tunnel todas as conexoes chegam de
 * 127.0.0.1, entao o IP real vem do cabecalho CF-Connecting-IP (ou X-Forwarded-For).
 * Com token, o limite e contado por professor, para nao somar a escola inteira atras de um NAT.
 */
@Injectable()
export class LimiteRequisicoesGuard extends ThrottlerGuard {
  protected getTracker(requisicao: Record<string, any>): Promise<string> {
    const req = requisicao as RequisicaoAutenticada;
    if (req.professor) {
      return Promise.resolve(`professor:${req.professor.id}`);
    }
    const cloudflare = req.headers['cf-connecting-ip'];
    const encaminhado = req.headers['x-forwarded-for'];
    const ip =
      (typeof cloudflare === 'string' && cloudflare.trim()) ||
      (typeof encaminhado === 'string' && encaminhado.split(',')[0].trim()) ||
      req.ip ||
      'desconhecido';
    return Promise.resolve(`ip:${ip}`);
  }
}
