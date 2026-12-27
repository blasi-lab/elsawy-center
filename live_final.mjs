import puppeteer from 'puppeteer-core';
import fs from 'fs';
const BASE = 'https://blasi-lab.github.io/elsawy-center/';
const OUT = '/downloads/shots';
const link = fs.readFileSync('/tmp/recovery_link', 'utf8').trim();
const browser = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome-stable', headless: 'new', args: ['--no-sandbox', '--disable-gpu', '--hide-scrollbars'] });
const page = await browser.newPage();
await page.setViewport({ width: 390, height: 844, deviceScaleFactor: 2, isMobile: true });
const errors = [];
page.on('pageerror', (e) => errors.push('PAGEERROR ' + e.message));
page.on('console', (m) => { if (m.type() === 'error') errors.push('CONSOLE ' + m.text()); });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

console.log('== 1. login page live');
await page.goto(BASE, { waitUntil: 'networkidle2' });
await sleep(1500);
const body = await page.evaluate(() => document.body.innerText);
console.log('text:', body.replace(/\n+/g, ' | '));
console.log('demo creds present:', body.includes('Demo-2027') || body.includes('demo@'));
await page.screenshot({ path: `${OUT}/live-login.png` });

console.log('== 2. view only live');
await page.click('#view-btn');
await page.waitForFunction(() => location.pathname.endsWith('app.html'), { timeout: 20000 });
await sleep(3500);
console.log('banner:', await page.evaluate(() => (document.querySelector('.ro-banner') || {}).textContent));
console.log('view:', (await page.evaluate(() => document.getElementById('view').innerText)).slice(0, 150).replace(/\n+/g, ' | '));
await page.screenshot({ path: `${OUT}/live-viewonly.png` });
await page.evaluate(() => { location.hash = '#/exams'; });
await sleep(1200);
await page.evaluate(() => { const b = document.querySelector('[data-act="exam-open"]'); if (b) b.click(); });
await sleep(1500);
await page.screenshot({ path: `${OUT}/live-viewonly-exam.png` });
console.log('exam view readonly ok:', (await page.evaluate(() => document.getElementById('view').innerText)).slice(0, 120).replace(/\n+/g, ' | '));

console.log('== 3. recovery link -> reset page');
await page.evaluate(() => { localStorage.clear(); sessionStorage.clear(); });
await page.goto(link, { waitUntil: 'networkidle2' });
await sleep(3000);
console.log('url after verify:', page.url().slice(0, 90));
console.log('form visible:', await page.evaluate(() => { const f = document.getElementById('reset-form'); return f ? !f.hidden : 'no form'; }));
await page.screenshot({ path: `${OUT}/live-reset.png` });
const hasForm = await page.evaluate(() => { const f = document.getElementById('reset-form'); return f ? !f.hidden : false; });
if (hasForm) {
  await page.type('#reset-form input[name="password"]', 'Temp-Viewer-2027x');
  await page.type('#reset-form input[name="confirm"]', 'Temp-Viewer-2027x');
  await page.click('#reset-form button[type="submit"]');
  await page.waitForFunction(() => location.pathname.endsWith('app.html'), { timeout: 20000 }).catch(() => {});
  await sleep(2500);
  console.log('after set password url:', page.url().slice(0, 80));
  console.log('logged in:', await page.evaluate(() => !!document.querySelector('.ro-banner')));
}
console.log('ERRORS:', errors.length, errors.slice(0, 6));
await browser.close();
