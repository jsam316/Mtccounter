// The iPhone app's Malayalam comes from the web app's wording plus
// tools/ios-translations.js; keep the Swift code, that list and the
// generated file in step.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { translations } from '../src/translations.js';
import { iosMalayalam } from '../tools/ios-translations.js';
import { renderSwiftTranslations, SWIFT_PATH } from '../tools/generate-swift-translations.js';

const texts = iosMalayalam(translations.ml);

// Looked up through a variable, tr(column.title) and tr(ink.title).
const DYNAMIC = ['Offertory', 'Birthday', 'Wedding', 'Special', 'Family Day', 'Upakoshanam', 'Black', 'Blue', 'Dark blue'];

function textsInSwift() {
  const found = new Set();
  for (const dir of ['MtcCounter/', 'MtcCounter/Models/']) {
    for (const file of readdirSync(new URL('../' + dir, import.meta.url)).filter(f => f.endsWith('.swift'))) {
      const code = readFileSync(new URL('../' + dir + file, import.meta.url), 'utf8').replace(/^\s*\/\/.*$/gm, '');
      for (const m of code.matchAll(/\btr\("((?:[^"\\]|\\.)*)"(?:, context: "([^"]*)")?/g)) {
        found.add(m[1].replace(/\\"/g, '"') + (m[2] ? '|' + m[2] : ''));
      }
    }
  }
  return found;
}

test('MalayalamData.swift is up to date (run: node tools/generate-swift-translations.js)', () => {
  assert.equal(readFileSync(SWIFT_PATH, 'utf8'), renderSwiftTranslations(texts));
});

test('every tr("…") in the iPhone app has a Malayalam text, and none is left over', () => {
  const used = textsInSwift();
  assert.ok(used.size > 100, 'the Swift files were read');
  assert.deepEqual([...used].filter(k => !(k in texts)), [], 'add these to tools/ios-translations.js');
  DYNAMIC.forEach(k => used.add(k));
  assert.deepEqual(Object.keys(texts).filter(k => !used.has(k)), [], 'no longer used in the Swift code');
});

test('Malayalam texts keep the same {placeholders} as the English', () => {
  const holes = s => (s.match(/\{\w+\}/g) || []).sort();
  for (const [en, ml] of Object.entries(texts)) assert.deepEqual(holes(ml), holes(en), en);
});
