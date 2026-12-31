// The Android app's currencies and Malayalam are generated from the other
// apps'; keep them in step. The church lectionary is only in the web app.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { LECTIONARY } from '../src/lectionary.js';
import { currencyTable } from '../src/offertory.js';
import { ANDROID_ONLY } from '../tools/android-translations.js';
import {
  allMalayalam, kotlinFiles, MALAYALAM_PATH, OFFERTORY_PATH, renderMalayalam, renderOffertory, textsInKotlin,
} from '../tools/generate-android-data.js';

test('Android OffertoryData.kt matches src/offertory.js (run: node tools/generate-android-data.js)', () => {
  assert.equal(readFileSync(OFFERTORY_PATH, 'utf8'), renderOffertory(currencyTable()));
});

test('Android MalayalamData.kt is up to date, with a Malayalam text for every tr("…")', async () => {
  assert.ok(textsInKotlin().length > 100, 'the Kotlin files were read');
  assert.equal(readFileSync(MALAYALAM_PATH, 'utf8'), renderMalayalam(await allMalayalam()));
});

test('Android-only translations are all used and keep their {placeholders}', () => {
  const used = new Set(textsInKotlin());
  const holes = s => (s.match(/\{\w+\}/g) || []).sort();
  for (const [en, ml] of Object.entries(ANDROID_ONLY)) {
    assert.ok(used.has(en), 'no longer used: ' + en);
    assert.deepEqual(holes(ml), holes(en), en);
  }
});

test('the Android app contains no lectionary themes or occasions', () => {
  const texts = Object.values(LECTIONARY).flatMap(e => [e.theme, e.occasion]).filter(t => t && t.length > 12);
  assert.ok(texts.length > 50);
  for (const [file, source] of kotlinFiles()) {
    for (const t of texts) assert.ok(!source.includes(t), file + ' contains "' + t + '"');
  }
});
