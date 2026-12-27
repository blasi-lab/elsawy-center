import puppeteer from 'puppeteer-core';
import fs from 'fs';
const pwd = fs.readFileSync('/tmp/owner_pwd', 'utf8').trim();
const OUT = '/downloads/shots';
const browser = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome-stable', headless: 'new', args: ['--no-sandbox', '--disable-gpu', '--hide-scrollbars'] });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const errors = [];

async function open(base, tag) {
  const ctx = await browser.createBrowserContext();
  const page = await ctx.newPage();
  await page.setViewport({ width: 390, height: 844, deviceScaleFactor: 2, isMobile: true });
  page.on('pageerror', (e) => errors.push(tag + ' PAGEERROR ' + e.message));
  page.on('console', (m) => { if (m.type() === 'error') errors.push(tag + ' CONSOLE ' + m.text()); });
  await page.goto(base, { waitUntil: 'networkidle2' });
  await sleep(1200);
  console.log(`[${tag}] title:`, await page.title());
  await page.type('input[name="email"]', 'blasi3336@gmail.com');
  await page.type('input[name="password"]', pwd);
  await page.click('#login-btn');
  await page.waitForFunction(() => location.pathname.endsWith('app.html'), { timeout: 20000 });
  await sleep(5000);
  const centre = await page.evaluate(() => document.getElementById('centre-name').textContent);
  const sw = await page.evaluate(() => { const s = document.getElementById('centre-switch'); return s ? Array.from(s.options).map((o) => o.textContent + (o.selected ? '*' : '')).join(' | ') : 'none'; });
  console.log(`[${tag}] centre:`, centre, '| switcher:', sw);
  await page.screenshot({ path: `${OUT}/${tag}-home.png` });
  return page;
}

const p1 = await open('https://blasi-lab.github.io/elsawy-mansheya/', 'mn5');
await p1.evaluate(() => { location.hash = '#/settings'; });
await sleep(1200);
await p1.screenshot({ path: `${OUT}/mn6-settings.png` });
await p1.close();

const p2 = await open('https://blasi-lab.github.io/elsawy-center/', 'cn5');
await p2.evaluate(() => { location.hash = '#/groups'; });
await sleep(1500);
console.log('[cn5] groups:', (await p2.evaluate(() => document.getElementById('view').innerText)).slice(0, 120).replace(/\n+/g, ' | '));
await p2.screenshot({ path: `${OUT}/cn5-groups.png` });
await p2.close();

console.log('ERRORS:', errors.length, errors.slice(0, 6));
await browser.close();
