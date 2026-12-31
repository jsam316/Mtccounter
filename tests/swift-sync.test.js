// The iOS app's offertory currencies are generated from the web app's; keep
// them equal. The church lectionary is only in the web app.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { LECTIONARY } from '../src/lectionary.js';
import { currencyTable } from '../src/offertory.js';
import { renderSwiftOffertory, SWIFT_PATH as OFFERTORY_SWIFT_PATH } from '../tools/generate-swift-offertory.js';

test('iOS OffertoryData.swift matches src/offertory.js (run: node tools/generate-swift-offertory.js)', () => {
  assert.equal(readFileSync(OFFERTORY_SWIFT_PATH, 'utf8'), renderSwiftOffertory(currencyTable()));
});

test('the iPhone and Watch apps contain no lectionary themes or occasions', () => {
  const texts = Object.values(LECTIONARY).flatMap(e => [e.theme, e.occasion]).filter(t => t && t.length > 12);
  assert.ok(texts.length > 50);
  for (const dir of ['MtcCounter', 'MtcCounterWatch Watch App']) {
    const root = fileURLToPath(new URL('../' + dir + '/', import.meta.url));
    const files = readdirSync(root, { recursive: true }).filter(f => f.endsWith('.swift'));
    assert.ok(files.length > 0, dir);
    for (const f of files) {
      const source = readFileSync(join(root, f), 'utf8');
      for (const t of texts) assert.ok(!source.includes(t), dir + '/' + f + ' contains "' + t + '"');
    }
  }
});
