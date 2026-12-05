// e2e/audio.spec.js
// The audio layer in the browser, by what the probe reports of it (`sound`): nothing is asked to play
// before the first input, and the page says nothing in its console about it; a key starts the sound
// (the engine resumes its audio context on that input) and the title's cue comes in; a hidden page is
// silent and a shown one heard again; M mutes and unmutes; and a fight's events are asked for once the
// sound has started. No sound file ships yet: the names are asked for and nothing is heard.
const { test, expect } = require('@playwright/test');
const { state, open, until } = require('./helpers');

const sound = async (page) => (await state(page)).sound;

test('nothing plays before the first input, and a key starts the sound without an error', async ({ page }) => {
  test.setTimeout(90000);
  const errors = await open(page, 'probe=1&fresh=1&title=1');
  expect((await state(page)).title).toBe(true);
  let s = await sound(page);
  expect(s.started).toBe(false);
  expect(s.asked).toBe(0);
  await page.waitForTimeout(1500);
  expect((await sound(page)).asked).toBe(0);
  await page.keyboard.press('Shift');
  await until(page, () => { window.nocturneProbe(); return window.nocturneState.sound.started; });
  await until(page, () => { window.nocturneProbe(); return window.nocturneState.sound.cue === 'title'; });
  s = await sound(page);
  expect(s.last.map((a) => a.name)).toContain('title');
  expect(Object.keys(s.buses).sort()).toEqual(['Ambience', 'Effects', 'Master', 'Music']);
  expect(errors).toEqual([]);
});

test('a hidden page is silent and a shown one heard again; M mutes', async ({ page }) => {
  test.setTimeout(90000);
  const errors = await open(page, 'probe=1&fresh=1&title=1');
  await page.keyboard.press('Shift');
  await until(page, () => { window.nocturneProbe(); return window.nocturneState.sound.started; });
  const setHidden = (hidden) => page.evaluate((h) => {
    Object.defineProperty(document, 'hidden', { value: h, configurable: true });
    Object.defineProperty(document, 'visibilityState', { value: h ? 'hidden' : 'visible', configurable: true });
    document.dispatchEvent(new Event('visibilitychange'));
  }, hidden);
  await setHidden(true);
  await until(page, () => { window.nocturneProbe(); return window.nocturneState.sound.master_muted; });
  expect((await sound(page)).hidden).toBe(true);
  await setHidden(false);
  await until(page, () => { window.nocturneProbe(); return !window.nocturneState.sound.master_muted; });
  await page.keyboard.press('m');
  await until(page, () => { window.nocturneProbe(); return window.nocturneState.sound.muted; });
  expect((await sound(page)).master_muted).toBe(true);
  await page.keyboard.press('m');
  await until(page, () => { window.nocturneProbe(); return !window.nocturneState.sound.muted; });
  expect(errors).toEqual([]);
});

test('a fight is heard: its blows and falls are asked for once the sound has started', async ({ page }) => {
  test.setTimeout(120000);
  const errors = await open(page, 'skirmish=1&probe=1');
  const box = await page.locator('canvas').boundingBox();
  for (let i = 0; i < 20; i++) {
    const s = await state(page);
    if (Object.keys(s.sound.counts).some((n) => n.startsWith('blow_'))) break;
    // On a foe in view, else ahead, so Álvar closes on them.
    const foe = s.foes.find(([x, y]) => x > 280 && x < s.view[0] - 20 && y > 20 && y < s.view[1] - 80);
    await page.mouse.click(box.x + (foe ? foe[0] : box.width * 0.75), box.y + (foe ? foe[1] : box.height * 0.45));
    await page.waitForTimeout(1000);
  }
  const s = await sound(page);
  expect(s.started).toBe(true);
  expect(Object.keys(s.counts).some((n) => n.startsWith('blow_'))).toBe(true);
  expect(s.voices).toBeLessThanOrEqual(16);
  expect(errors).toEqual([]);
});
