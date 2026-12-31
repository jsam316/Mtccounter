// Renders the iPhone and Watch app icons (1024 px) from icon.svg, the same
// logo as the web app. Needs Playwright and Python with Pillow:
//
//   node tools/render-app-icons.js

import { createRequire } from 'node:module';
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const { chromium } = createRequire(import.meta.url)('playwright');
const path = p => fileURLToPath(new URL('../' + p, import.meta.url));
const svg = readFileSync(path('icon.svg'), 'utf8');
const ios = path('MtcCounter/Assets.xcassets/AppIcon.appiconset/');
const watch = path('MtcCounterWatch Watch App/Assets.xcassets/AppIcon.appiconset/');

// iOS colours the tinted icon itself, from a grayscale picture on black.
const tinted = svg.replace(/<rect width="512"[^>]*fill="url\(#(bg|glow)\)"\/>/g,
  (_, id) => id === 'bg' ? '<rect width="512" height="512" fill="#000"/>' : '');

const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1024, height: 1024 } });
for (const [art, gray, files] of [
  [svg, false, [ios + 'AppIcon.png', ios + 'AppIcon-dark.png', watch + 'AppIcon.png']],
  [tinted, true, [ios + 'AppIcon-tinted.png']],
]) {
  await page.setContent(`<style>body{margin:0}svg{display:block;width:1024px;height:1024px;${gray ? 'filter:grayscale(1)' : ''}}</style>${art}`);
  for (const file of files) {
    await page.screenshot({ path: file });
    // Apple refuses an icon with transparency.
    execFileSync('python3', ['-c', 'import sys; from PIL import Image; Image.open(sys.argv[1]).convert("RGB").save(sys.argv[1], optimize=True)', file]);
  }
}
await browser.close();
