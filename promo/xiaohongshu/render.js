// Render 小红书 cover HTML -> PNG with Playwright headless Chromium (WebKit-free).
// Usage: NODE_PATH=<playwright-core node_modules> node render.js <html> <out.png>
const path = require('path');
const { chromium } = require('playwright-core');

(async () => {
  const [htmlPath, outPath] = process.argv.slice(2);
  if (!htmlPath || !outPath) {
    console.error('usage: node render.js <cover.html> <out.png>');
    process.exit(1);
  }
  const browser = await chromium.launch();
  const page = await browser.newPage({
    viewport: { width: 1080, height: 1440 },
    deviceScaleFactor: 2,
  });
  await page.goto('file://' + path.resolve(htmlPath), { waitUntil: 'networkidle' });
  await page.evaluate(() => document.fonts.ready);

  const layout = await page.evaluate(() => {
    const out = {};
    const body = document.body;
    out.scrollHeight = body.scrollHeight;
    out.scrollWidth = body.scrollWidth;
    const sel = ['header', 'h1', '.sub', '.shot-card', '.navigator', '.chips', 'footer'];
    for (const s of sel) {
      const el = document.querySelector(s);
      if (!el) continue;
      const r = el.getBoundingClientRect();
      out[s] = { top: Math.round(r.top), bottom: Math.round(r.bottom), left: Math.round(r.left), right: Math.round(r.right), width: Math.round(r.width), height: Math.round(r.height) };
    }
    out.chips = [...document.querySelectorAll('.chip')].map(c => Math.round(c.getBoundingClientRect().width));
    return out;
  });
  console.log(JSON.stringify(layout, null, 1));

  await page.screenshot({ path: outPath });
  await browser.close();
})();
