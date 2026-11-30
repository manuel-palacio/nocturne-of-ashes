// e2e/quarter.spec.js
// The burning quarter, the prologue, played in the browser at a person's pace, with the real fights
// (no test aids: the enemies move and strike): from New game on the title to the Fragua's waking. The
// card is read and closed; each line is read at about 230 words a minute; the fights are a plain
// clicker's, one click on the nearest foe every 1.2 s; between them Álvar walks on to where the night
// leads. Mortal throughout, Elena never struck, the answers' Alma and flags at the Fragua, and the
// prologue recorded, so a second New game offers both beginnings. Each play's time is printed.
const { test, expect } = require('@playwright/test');
const { state, open, until, playTheNight } = require('./helpers');

test('the burning quarter from New game to the Fragua, at a reading pace', async ({ page }) => {
  test.setTimeout(900000);
  const errors = await open(page, 'probe=1&fresh=1&title=1');
  await page.keyboard.press('Enter');
  await until(page, () => { window.nocturneProbe(); return window.nocturneState.room === 'quarter_street'; }, null, 30000);
  const begun = Date.now();
  const seen = await playTheNight(page, 'reading', { 'I did not... I did not look whose.': 1 });
  const minutes = (Date.now() - begun) / 60000;
  console.log(`[${test.info().project.name}] the night at a reading pace: ${minutes.toFixed(1)} min, ${seen.lines.length} lines, falls ${seen.fell}`);
  expect(seen.rooms).toEqual(['quarter_street', 'gate_way']);
  expect(seen.mortalLapses).toBe(0);
  await page.waitForTimeout(1500);
  const s = await state(page);
  expect(s.room).toBe('haven');
  expect(s.mortal).toBe(false);
  expect(s.conscience).toBe(8);
  expect(s.flags).toEqual(expect.arrayContaining(['boy_at_gate', 'told_elena_to_run', 'met_elena', 'gate_way_fought']));
  expect(s.followers).toEqual([]);
  expect(seen.lines).toContain('At the gate. If we reach the gate. Keep it until then; your hands are steadier than mine tonight.');
  expect(seen.lines).toContain('Lie still, friar. Dying is the easy part.');
  await page.screenshot({ path: `build/e2e/quarter-fragua-${test.info().project.name}.png` });
  // The prologue is finished on this browser: a second New game (the save cleared, the record kept)
  // offers both beginnings, and the Fragua's begins in the Fragua.
  await page.goto('/?probe=1&fresh=1&title=1');
  await page.waitForFunction(() => window.nocturneStarted === true, null, { timeout: 60000 });
  await page.waitForTimeout(1500);
  expect((await state(page)).title).toBe(true);
  await page.keyboard.press('Enter');
  await until(page, () => { window.nocturneProbe(); return window.nocturneState.beginnings.fragua !== undefined; });
  const offered = await state(page);
  expect(Object.keys(offered.beginnings).sort()).toEqual(['fragua', 'quarter']);
  await page.waitForTimeout(800);
  const box = await page.locator('canvas').boundingBox();
  await page.mouse.click(box.x + offered.beginnings.fragua[0], box.y + offered.beginnings.fragua[1]);
  await until(page, () => { window.nocturneProbe(); const t = window.nocturneState; return !t.title && t.room === 'haven'; }, null, 30000);
  expect((await state(page)).mortal).toBe(false);
  expect(errors).toEqual([]);
});

test('the burning quarter at a clicking pace, the boy cut down', async ({ page }) => {
  test.skip(test.info().project.name !== 'chromium', 'timed once, in Chromium');
  test.setTimeout(900000);
  const errors = await open(page, 'probe=1&fresh=1&title=1');
  await page.keyboard.press('Enter');
  await until(page, () => { window.nocturneProbe(); return window.nocturneState.room === 'quarter_street'; }, null, 30000);
  const begun = Date.now();
  const seen = await playTheNight(page, 'clicking', { 'I did not... I did not look whose.': 2,
    'Then the friar dies for a box he has never seen opened.': 1 });
  const minutes = (Date.now() - begun) / 60000;
  console.log(`[${test.info().project.name}] the night at a clicking pace: ${minutes.toFixed(1)} min, falls ${seen.fell}`);
  await page.waitForTimeout(1500);
  const s = await state(page);
  expect(s.room).toBe('haven');
  expect(s.conscience).toBe(6);
  expect(s.flags).toContain('boy_cut_down');
  expect(s.flags).not.toContain('told_elena_to_run');
  expect(errors).toEqual([]);
});
