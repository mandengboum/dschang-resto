import { Controller, Get } from '@nestjs/common';

@Controller('health')
export class HealthController {
  @Get()
  verifier() {
    return { status: 'ok', service: 'notifications' };
  }
}
