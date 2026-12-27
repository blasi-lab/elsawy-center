import puppeteer from 'puppeteer-core';
const BASE = 'https://blasi-lab.github.io/elsawy-center/';
const OUT = '/downloads/shots';
const browser = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome-stable', headless: 'new', args: ['--no-sandbox', '--disable-gpu', '--hide-scrollbars'] });
const page = await browser.newPage();
await page.setViewport({ width: 390, height: 844, deviceScaleFactor: 2, isMobile: true });
const errors = [];
page.on('pageerror', (e) => errors.push('PAGEERROR ' + e.message));
page.on('console', (m) => { if (m.type() === 'error') errors.push('CONSOLE ' + m.text()); });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const txt = () => page.evaluate(() => document.getElementById('view').innerText.replace(/\n+/g, ' | '));

await page.goto(BASE + 'index.html', { waitUntil: 'networkidle2' });
await page.screenshot({ path: `${OUT}/f1-login.png` });
await page.click('#demo-btn');
await page.waitForFunction(() => location.pathname.endsWith('app.html'));
await sleep(3000);
await page.screenshot({ path: `${OUT}/f2-home.png` });
console.log('HOME:', (await txt()).slice(0, 200));

await page.evaluate(() => { location.hash = '#/rooms'; }); await sleep(900);
await page.screenshot({ path: `${OUT}/f3-rooms.png` });
console.log('ROOMS:', (await txt()).slice(0, 160));

await page.evaluate(() => { location.hash = '#/groups'; }); await sleep(900);
await page.screenshot({ path: `${OUT}/f4-groups.png` });
console.log('GROUPS:', (await txt()).slice(0, 160));

await page.evaluate(() => { location.hash = '#/timetable'; }); await sleep(900);
await page.screenshot({ path: `${OUT}/f5-timetable.png` });

await page.evaluate(() => { location.hash = '#/exams'; }); await sleep(1000);
await page.evaluate(() => { const c = Array.from(document.querySelectorAll('[data-act="exam-open"]')).find((x) => x.textContent.includes('أحياء')); c.click(); });
await sleep(1500);
await page.screenshot({ path: `${OUT}/f6-exam.png` });
console.log('EXAM:', (await txt()).slice(0, 260));

await page.evaluate(() => { location.hash = '#/attendance'; }); await sleep(900);
await page.evaluate(() => document.querySelector('[data-act="attend"]').click()); await sleep(2500);
await page.screenshot({ path: `${OUT}/f7-attendance.png` });
console.log('ATT:', (await txt()).slice(0, 150));

await page.evaluate(() => { location.hash = '#/students'; }); await sleep(900);
await page.screenshot({ path: `${OUT}/f8-students.png` });
console.log('STUDENTS:', (await txt()).slice(0, 120));

// desktop
await page.setViewport({ width: 1280, height: 900, deviceScaleFactor: 1 });
await page.evaluate(() => { location.hash = '#/home'; }); await sleep(1200);
await page.screenshot({ path: `${OUT}/f9-home-desktop.png` });

console.log('ERRORS', errors.length, errors.slice(0, 5));
await browser.close();
