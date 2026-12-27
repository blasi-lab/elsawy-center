import puppeteer from 'puppeteer-core';
const BASE = process.env.BASE || 'https://blasi-lab.github.io/elsawy-center/';
const OUT = '/downloads/shots';
const browser = await puppeteer.launch({ executablePath: '/usr/bin/google-chrome-stable', headless: 'new', args: ['--no-sandbox', '--disable-gpu', '--hide-scrollbars'] });
const page = await browser.newPage();
await page.setViewport({ width: 390, height: 844, deviceScaleFactor: 2, isMobile: true });
const errors = [];
page.on('pageerror', (e) => errors.push('PAGEERROR ' + e.message));
page.on('console', (m) => { if (m.type() === 'error') errors.push('CONSOLE ' + m.text()); });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const txt = () => page.evaluate(() => document.getElementById('view').innerText.replace(/\n+/g, ' | '));
const shot = (n) => page.screenshot({ path: `${OUT}/${n}.png` });

await page.goto(BASE + 'index.html', { waitUntil: 'networkidle2' });
await page.click('#demo-btn');
await page.waitForFunction(() => location.pathname.endsWith('app.html'));
await sleep(2500);
await page.evaluate(() => { window.print = () => { window.__printed = (document.getElementById('print-area') || {}).innerText || ''; }; });

console.log('=== A. توزيع اللجان');
await page.evaluate(() => { location.hash = '#/exams'; });
await sleep(900);
await page.evaluate(() => {
  const cards = Array.from(document.querySelectorAll('[data-act="exam-open"]'));
  const c = cards.find((x) => x.textContent.includes('كيمياء'));
  c.click();
});
await sleep(1200);
console.log('before:', (await txt()).slice(0, 260));
await page.evaluate(() => { const b = Array.from(document.querySelectorAll('[data-act]')).find((x) => x.dataset.act === 'exam-distribute'); b.click(); });
await sleep(4000);
console.log('after distribute:', (await txt()).slice(0, 400));
await shot('20-exam-distributed');
console.log('toast:', await page.evaluate(() => document.getElementById('toast').textContent));

console.log('=== B. كشف المراقبة');
await page.evaluate(() => { const b = Array.from(document.querySelectorAll('[data-act]')).find((x) => x.dataset.act === 'exam-print-duty'); if (b) b.click(); });
await sleep(600);
console.log('print area:', await page.evaluate(() => (window.__printed || '').slice(0, 300).replace(/\n+/g, ' | ')));

console.log('=== C. تغيير رئيس اللجنة');
const opts = await page.evaluate(() => Array.from(document.querySelectorAll('select[data-act="chief"] option')).map((o) => ({ v: o.value, t: o.textContent })));
console.log('chief options:', opts.length, opts.slice(0, 3));
if (opts.length > 2) {
  await page.select('select[data-act="chief"]', opts[2].v);
  await sleep(2500);
  console.log('chief set toast:', await page.evaluate(() => document.getElementById('toast').textContent));
  console.log('after chief:', (await txt()).slice(0, 300));
}

console.log('=== D. الحضور: الكل حاضر + حفظ');
await page.evaluate(() => { location.hash = '#/attendance'; });
await sleep(900);
await page.evaluate(() => document.querySelector('[data-act="attend"]').click());
await sleep(2500);
await page.evaluate(() => document.querySelector('[data-act="att-all"]').click());
await sleep(400);
await shot('21-attendance-marked');
await page.evaluate(() => document.querySelector('[data-act="att-save"]').click());
await sleep(3000);
console.log('save toast:', await page.evaluate(() => document.getElementById('toast').textContent));
await page.evaluate(() => { location.hash = '#/attendance'; });
await sleep(1200);
console.log('attendance list after save:', (await txt()).slice(0, 220));

console.log('=== E. مجموعة: إضافة طالب');
await page.evaluate(() => { location.hash = '#/groups'; });
await sleep(1000);
await page.evaluate(() => document.querySelector('[data-act="group-open"]').click());
await sleep(900);
await shot('22-group-sheet');
const beforeAdd = await page.evaluate(() => document.querySelector('#modal-card').innerText.slice(0, 80));
const selOpts = await page.evaluate(() => Array.from(document.querySelectorAll('#add-student option')).length);
if (selOpts > 1) {
  const v = await page.evaluate(() => document.querySelectorAll('#add-student option')[1].value);
  await page.select('#add-student', v);
  await page.evaluate(() => document.querySelector('[data-act="group-add"]').click());
  await sleep(2500);
  console.log('add toast:', await page.evaluate(() => document.getElementById('toast').textContent));
}
console.log('group sheet:', beforeAdd.replace(/\n+/g, ' | '));
await page.evaluate(() => document.querySelector('[data-close]').click());
await sleep(400);

console.log('=== F. إضافة قاعة');
await page.evaluate(() => { location.hash = '#/rooms'; });
await sleep(900);
await page.evaluate(() => document.querySelector('[data-act="room-new"]').click());
await sleep(600);
await shot('23-room-form');
await page.evaluate(() => {
  const f = document.querySelector('#room-form');
  f.name.value = 'قاعة ٦';
  f.capacity.value = '25';
  f.floor.value = 'الدور التالت';
});
await page.evaluate(() => document.querySelector('#room-form button[type="submit"]').click());
await sleep(3000);
console.log('rooms after add:', (await txt()).slice(0, 200));
await shot('24-rooms');

console.log('=== G. طالب جديد');
await page.evaluate(() => { location.hash = '#/students'; });
await sleep(900);
await page.evaluate(() => document.querySelector('[data-act="student-new"]').click());
await sleep(500);
await page.evaluate(() => {
  const f = document.querySelector('#student-form');
  f.name.value = 'طالب تجربة';
  f.grade.value = 'أولى ثانوي';
});
await page.evaluate(() => document.querySelector('#student-form button[type="submit"]').click());
await sleep(2500);
console.log('students after add:', (await txt()).slice(0, 160));

console.log('=== H. أخطاء:', errors.length);
errors.slice(0, 10).forEach((e) => console.log(' ', e));
await browser.close();
