import { Controller, Get, Inject } from '@nestjs/common';
import { Base } from '../db/base.js';

@Controller('health')
export class HealthController {
  constructor(@Inject(Base) private readonly base: Base) {}

  @Get()
  async check() {
    await this.base.ping();
    return { status: 'ok', service: 'restaurants', time: new Date().toISOString() };
  }
}
