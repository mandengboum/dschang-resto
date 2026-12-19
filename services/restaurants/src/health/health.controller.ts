import { Controller, Get, Inject } from '@nestjs/common';
import { BASE, type Base } from '../base/base.js';

@Controller('health')
export class HealthController {
  constructor(@Inject(BASE) private readonly base: Base) {}

  @Get()
  async check() {
    await this.base.query('SELECT 1');
    return { status: 'ok', service: 'restaurants', time: new Date().toISOString() };
  }
}
