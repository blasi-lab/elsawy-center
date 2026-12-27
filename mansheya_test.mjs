import puppeteer from 'puppeteer-core';
import fs from 'fs';
const BASE = 'https://blasi-lab.github.io/elsawy-mansheya/';
const OUT = '/downloads/shots';
const pwd = fs.readFileSync('/tmp/owner_pwd', 'utf8').trim();
const browser = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome-stable', headless: 'new', args: ['--no-sandbox', '--disable-gpu', '--hide-scrollbars'] });
const page = await browser.newPage();
await page.setViewport({ width: 390, height: 844, deviceScaleFactor: 2, isMobile: true });
const errors = [];
page.on('pageerror', (e) => errors.push('PAGEERROR ' + e.message));
page.on('console', (m) => { if (m.type() === 'error') errors.push('CONSOLE ' + m.text()); });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const txt = () => page.evaluate(() => document.getElementById('view').innerText.replace(/\n+/g, ' | '));

console.log('== login page');
await page.goto(BASE, { waitUntil: 'networkidle2' });
await sleep(1500);
console.log('title:', await page.title());
console.log('brand:', await page.evaluate(() => document.querySelector('.brand-text').innerText.replace(/\n+/g, ' / ')));
const body = await page.evaluate(() => document.body.innerText);
console.log('no demo creds:', !body.includes('Demo-2027') && !body.includes('demo@'));
console.log('view-only btn:', await page.evaluate(() => !!document.getElementById('view-btn')));
await page.screenshot({ path: `${OUT}/mn1-login.png` });

console.log('== view only');
await page.click('#view-btn');
await page.waitForFunction(() => location.pathname.endsWith('app.html'), { timeout: 20000 });
await sleep(3000);
console.log('banner:', await page.evaluate(() => (document.querySelector('.ro-banner') || {}).textContent));
console.log('centre shown:', await page.evaluate(() => document.getElementById('centre-name').textContent));
console.log('switcher (viewer):', await page.evaluate(() => !!document.getElementById('centre-switch')));
await page.screenshot({ path: `${OUT}/mn2-viewonly.png` });

console.log('== his account on mansheya');
await page.evaluate(() => { localStorage.clear(); sessionStorage.clear(); });
await page.goto(BASE, { waitUntil: 'networkidle2' });
await page.type('input[name="email"]', 'blasi3336@gmail.com');
await page.type('input[name="password"]', pwd);
await page.click('#login-btn');
await page.waitForFunction(() => location.pathname.endsWith('app.html'), { timeout: 20000 });
await sleep(3500);
console.log('centre:', await page.evaluate(() => document.getElementById('centre-name').textContent));
console.log('switcher:', await page.evaluate(() => { const s = document.getElementById('centre-switch'); return s ? Array.from(s.options).map((o) => o.textContent + (o.selected ? '*' : '')).join(' | ') : 'none'; }));
await page.screenshot({ path: `${OUT}/mn3-switcher.png` });

const other = await page.evaluate(() => { const s = document.getElementById('centre-switch'); return Array.from(s.options).find((o) => !o.selected).value; });
await page.select('#centre-switch', other);
await sleep(4500);
console.log('after switch:', await page.evaluate(() => document.getElementById('centre-name').textContent));
console.log('rooms:', (await (async () => { await page.evaluate(() => { location.hash = '#/rooms'; }); await sleep(1200); return txt(); })()).slice(0, 140));
await page.screenshot({ path: `${OUT}/mn4-switched.png` });

console.log('ERRORS:', errors.length, errors.slice(0, 6));
await browser.close();
