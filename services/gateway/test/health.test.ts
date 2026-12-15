import 'reflect-metadata';
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AppModule } from '../src/app.module.js';

test('GET /health répond ok', async () => {
  const moduleRef = await Test.createTestingModule({ imports: [AppModule] }).compile();
  const app = moduleRef.createNestApplication();
  await app.init();
  const res = await request(app.getHttpServer()).get('/health');
  assert.equal(res.status, 200);
  assert.equal(res.body.status, 'ok');
  await app.close();
});
