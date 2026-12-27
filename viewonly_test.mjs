import puppeteer from 'puppeteer-core';
const BASE = process.env.BASE || 'http://localhost:8099/';
const OUT = '/downloads/shots';
const browser = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome-stable', headless: 'new', args: ['--no-sandbox', '--disable-gpu', '--hide-scrollbars'] });
const page = await browser.newPage();
await page.setViewport({ width: 390, height: 844, deviceScaleFactor: 2, isMobile: true });
const errors = [];
page.on('pageerror', (e) => errors.push('PAGEERROR ' + e.message));
page.on('console', (m) => { if (m.type() === 'error') errors.push('CONSOLE ' + m.text()); });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const view = () => page.evaluate(() => document.getElementById('view').innerText.replace(/\n+/g, ' | '));

await page.goto(BASE + 'index.html', { waitUntil: 'networkidle2' });
await sleep(1200);
const body = await page.evaluate(() => document.body.innerText);
console.log('login page:', body.replace(/\n+/g, ' | '));
console.log('demo box gone:', !body.includes('Demo-2027'));
console.log('view btn:', await page.evaluate(() => !!document.getElementById('view-btn')));
console.log('forgot link:', await page.evaluate(() => !!document.getElementById('forgot-link')));
await page.screenshot({ path: `${OUT}/v1-login.png` });

console.log('--- forgot password flow');
await page.click('#forgot-link');
await sleep(300);
await page.type('#forgot-form input[name="email"]', 'blasi3336@gmail.com');
await page.click('#forgot-form button[type="submit"]');
await sleep(3000);
console.log('forgot msg:', await page.evaluate(() => document.getElementById('forgot-msg').textContent));
await page.screenshot({ path: `${OUT}/v2-forgot.png` });

console.log('--- view only');
await page.goto(BASE + 'index.html', { waitUntil: 'networkidle2' });
await page.click('#view-btn');
await page.waitForFunction(() => location.pathname.endsWith('app.html'), { timeout: 20000 });
await sleep(3500);
console.log('banner:', await page.evaluate(() => (document.querySelector('.ro-banner') || {}).textContent));
console.log('home:', (await view()).slice(0, 220));
await page.screenshot({ path: `${OUT}/v3-view-home.png` });

console.log('--- write buttons hidden?');
const visible = await page.evaluate(() => Array.from(document.querySelectorAll('[data-act]')).filter((e) => e.offsetParent !== null).map((e) => e.dataset.act));
console.log('visible acts:', visible.join(','));

console.log('--- try add room');
await page.evaluate(() => { location.hash = '#/rooms'; });
await sleep(900);
console.log('rooms view:', (await view()).slice(0, 120));
console.log('add room visible:', await page.evaluate(() => { const b = document.querySelector('[data-act="room-new"]'); return b ? b.offsetParent !== null : 'not in dom'; }));
await page.screenshot({ path: `${OUT}/v4-view-rooms.png` });

console.log('--- try attendance save');
await page.evaluate(() => { location.hash = '#/attendance'; });
await sleep(900);
await page.evaluate(() => { const b = document.querySelector('[data-act="attend"]'); if (b) b.click(); });
await sleep(2500);
const attTxt = await view();
console.log('attendance:', attTxt.slice(0, 200));
console.log('save button visible:', await page.evaluate(() => { const b = document.querySelector('[data-act="att-save"]'); return b ? b.offsetParent !== null : 'not in dom'; }));
await page.screenshot({ path: `${OUT}/v5-view-attendance.png` });

console.log('--- try edit group (should not be able to open edit form)');
await page.evaluate(() => { location.hash = '#/groups'; });
await sleep(900);
await page.evaluate(() => { const b = document.querySelector('[data-act="group-open"]'); if (b) b.click(); });
await sleep(900);
const modal = await page.evaluate(() => { const m = document.getElementById('modal-card'); return m ? m.innerText.replace(/\n+/g, ' | ').slice(0, 200) : 'no modal'; });
console.log('group sheet:', modal);
console.log('add/remove visible:', await page.evaluate(() => Array.from(document.querySelectorAll('#modal-card [data-act]')).filter((e) => e.offsetParent !== null).map((e) => e.dataset.act).join(',')));

console.log('--- settings');
await page.evaluate(() => { document.querySelector('[data-close]').click(); location.hash = '#/settings'; });
await sleep(900);
console.log('settings inputs disabled:', await page.evaluate(() => Array.from(document.querySelectorAll('#view input')).map((i) => i.disabled).join(',')));
await page.screenshot({ path: `${OUT}/v6-view-settings.png` });

console.log('ERRORS:', errors.length, errors.slice(0, 6));
await browser.close();
