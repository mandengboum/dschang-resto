import { test } from 'node:test';
import assert from 'node:assert/strict';
import { FORMAT_TELEPHONE, masquerTelephone } from '../src/domaine/telephone.js';

test('le numéro est masqué : premier chiffre et 4 derniers', () => {
  assert.equal(masquerTelephone('+237690120123'), '6****0123');
  assert.equal(masquerTelephone('+237655443322'), '6****3322');
});

test('format E.164 camerounais', () => {
  assert.ok(FORMAT_TELEPHONE.test('+237690120123'));
  assert.ok(!FORMAT_TELEPHONE.test('690120123'));
  assert.ok(!FORMAT_TELEPHONE.test('+23769012012'));
});
