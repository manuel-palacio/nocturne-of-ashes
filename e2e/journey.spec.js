// e2e/journey.spec.js
// The story from New game to the closing screen: the burning quarter, the prologue
// (the boy let run: Alma 8), then the waking, the smith, Malakor before
// the party is gathered and the barred stair, the captive, Zahra and Gonzalo joining, Malakor's order
// and the letter, the stair down, the vault fought to cleared, the last lock, the west door that is
// now the stair further down, the descent below (the gallery, the wall, the sergeant given a drink,
// the hall of the locks, the wheels, Gonzalo's word, the voice behind the last door), the door opened
// from within and the party through to the first lock, then a reload and Continue, which comes back
// there; then on, at a clicking pace, through Elena's talk, Sancha's fight, the collapse and the card,
// to the closing screen, and a reload that shows it again. Its time from New game is printed. (The last
// lock's real fight is played by `last_lock.spec.js`, the descent's by `cave.spec.js`.)
// `calm=1` keeps it deterministic: the crusaders stand still and fall to the party's blows and feeds.
const { test, expect } = require('@playwright/test');
const { state, open, until, talkThrough, use, fightAsThePlayer, playTheNight, playTheDescent, playTheLastLock,
  savedText } = require('./helpers');

// Talks to `name`, taking choice `key` at each choice, and returns the lines spoken.
async function talkTo(page, name, key) {
  await use(page, name, (s) => s.talking);
  const lines = [];
  for (let i = 0; i < 60; i++) {
    const s = await state(page);
    if (!s.talking) return lines;
    if (lines.length === 0 || lines[lines.length - 1] !== s.line) lines.push(s.line);
    await page.keyboard.press(s.choices.length > 0 ? key : 'Enter');
    await page.waitForTimeout(250);
  }
  throw new Error(`the conversation with ${name} did not end`);
}

const talking = () => { window.nocturneProbe(); return window.nocturneState.talking; };

test('the story from New game to the closing screen, with Continue after a reload on the way', async ({ page }) => {
  test.setTimeout(1800000);
  const errors = await open(page, 'probe=1&fresh=1&title=1&calm=1');
  expect((await state(page)).title).toBe(true);

  // New game: the burning quarter, played through as a mortal, then the waking.
  const begun = Date.now();
  await page.keyboard.press('Enter');
  await until(page, () => { window.nocturneProbe(); return window.nocturneState.room === 'quarter_street'; }, null, 30000);
  const night = await playTheNight(page, 'clicking');
  expect(night.rooms).toEqual(['quarter_street', 'gate_way']);
  expect(night.mortalLapses).toBe(0);
  await until(page, talking, null, 30000);
  expect((await state(page)).speaker).toBe('Malakor');
  await talkThrough(page, '1');
  let s = await state(page);
  expect(s.room).toBe('haven');
  expect(s.flags).toContain('met_malakor');
  expect(s.party.map((m) => m.name)).toEqual(['Brother Álvar']);

  // The smith tells how things are.
  const smith = await talkTo(page, 'Íñigo', '1');
  expect(smith.some((line) => line.includes('The Blood in you is not your own now'))).toBe(true);

  // Malakor before the party is gathered: he sends Álvar to find them, and the stair stays barred.
  const early = await talkTo(page, 'Malakor', '1');
  expect(early.some((line) => line.includes('Zahra and Gonzalo go with you'))).toBe(true);
  expect((await state(page)).flags).not.toContain('order_given');
  await use(page, 'StairDoor', (t) => t.notice !== '' || t.room !== 'haven');
  s = await state(page);
  expect(s.room).toBe('haven');
  expect(s.notice).toBe('The stair is barred until Malakor says otherwise');

  // The captive, left be: Alma 8 → 9.
  await talkTo(page, 'The captive', '3');
  s = await state(page);
  expect(s.conscience).toBe(9);
  expect(s.flags).toEqual(expect.arrayContaining(['captive_done', 'captive_spared']));

  // Zahra and Gonzalo join.
  await talkTo(page, 'Zahra', '1');
  await page.waitForTimeout(500);
  await talkTo(page, 'Gonzalo', '1');
  await page.waitForTimeout(800);
  s = await state(page);
  expect(s.party.map((m) => m.name)).toEqual(['Brother Álvar', 'Zahra', 'Gonzalo']);
  expect(s.flags).toEqual(expect.arrayContaining(['zahra_joined', 'gonzalo_joined']));

  // Malakor's order, and the letter said to have burned: Alma 9 → 10.
  await talkTo(page, 'Malakor', '2');
  s = await state(page);
  expect(s.conscience).toBe(10);
  expect(s.flags).toEqual(expect.arrayContaining(['order_given', 'kept_letter']));
  expect(s.flags).not.toContain('gave_letter');

  // The stair door, open now: down to the vault with the party.
  await use(page, 'StairDoor', (t) => t.room === 'vault');
  await page.waitForTimeout(1500);
  s = await state(page);
  expect(s.room).toBe('vault');
  expect(s.party.length).toBe(3);
  expect(s.enemies).toBe(6);
  expect(s.cleared).toBe(false);

  // The fight, to cleared, played with the Blood: Iron Sinew, feeds on marked crusaders, blows at the rest.
  await fightAsThePlayer(page, 150, (now) => expect(now.fallen).toBe(false));
  s = await state(page);
  expect(s.fallen).toBe(false);
  expect(s.cleared).toBe(true);
  expect(s.enemies).toBe(0);

  // The first hall holds no closing card now. The last lock does not yield.
  expect(s.closing).toBe(false);
  await use(page, 'LastLock', (t) => t.notice === 'The way on is the stair down.');
  await page.screenshot({ path: `build/e2e/journey-cleared-${test.info().project.name}.png` });

  // The west door is the stair down now: below, the flooded gallery, where the story goes on; no card.
  await use(page, 'WestDoor', (t) => t.room === 'flooded_gallery');
  await page.waitForTimeout(1000);
  s = await state(page);
  expect(s.closing).toBe(false);
  expect(s.party.length).toBe(3);

  // The descent, by play, to the last door: no card; the door opens from within, the party goes through.
  const descent = await playTheDescent(page, 'clicking', {});
  expect(descent.rooms).toEqual(['flooded_gallery', 'hall_of_locks']);
  s = await state(page);
  expect(s.closing).toBe(false);
  expect(s.flags).toEqual(expect.arrayContaining(['sergeant_fed', 'gonzalo_told_to_choose', 'last_door_heard']));
  await page.screenshot({ path: `build/e2e/journey-door-${test.info().project.name}.png` });
  for (let i = 0; i < 40; i++) {
    s = await state(page);
    if (s.room === 'first_lock') break;
    if (s.talking) await page.keyboard.press('Enter');
    await page.waitForTimeout(500);
  }
  expect(s.room).toBe('first_lock');
  // The page keeps a written save in the browser's storage a moment later: wait until it is there.
  await expect.poll(async () => (await savedText(page)) || '', { timeout: 15000 }).toContain('first_lock');

  // A reload, and Continue from the title: in the first lock, the party and Conscience come back.
  await page.goto('/?probe=1&title=1');
  await page.waitForFunction(() => window.nocturneStarted === true, null, { timeout: 60000 });
  await page.waitForTimeout(1000);
  s = await state(page);
  expect(s.title).toBe(true);
  expect(s.saved).toBe(true);
  await page.keyboard.press('Enter');
  await until(page, () => { window.nocturneProbe(); const t = window.nocturneState; return !t.title && t.room !== ''; }, null, 30000);
  await page.waitForTimeout(1000);
  s = await state(page);
  expect(s.room).toBe('first_lock');
  expect(s.party.map((m) => m.name)).toEqual(['Brother Álvar', 'Zahra', 'Gonzalo']);
  expect(s.conscience).toBe(10);
  expect(s.flags).toEqual(expect.arrayContaining(['order_given', 'kept_letter', 'captive_spared', 'boy_spared', 'vault_cleared',
    'last_door_heard', 'last_door_open']));
  expect(s.closing).toBe(false);

  // On to the end: Elena at the well, Sancha's fight (calm: her side stands), the collapse, the card,
  // the closing screen; and after a reload, the closing screen again.
  const lock = await playTheLastLock(page, 'clicking');
  s = await state(page);
  expect(s.end).toBe(true);
  expect(lock.cards.length).toBe(1);
  expect(lock.cards[0]).toContain('The Long Sleep.');
  expect(s.flags).toEqual(expect.arrayContaining(['lock_well_spoken', 'lock_sancha_spoke', 'lock_collapsed']));
  console.log(`[${test.info().project.name}] the journey from New game to the closing screen at a clicking pace (calm): `
    + `${((Date.now() - begun) / 60000).toFixed(1)} min`);
  await expect.poll(async () => (await savedText(page)) || '', { timeout: 15000 }).toContain('after_the_end');
  await page.goto('/?probe=1');
  await page.waitForFunction(() => window.nocturneStarted === true, null, { timeout: 60000 });
  await until(page, () => { window.nocturneProbe(); return window.nocturneState.end; }, null, 30000);
  expect((await state(page)).end).toBe(true);
  expect(errors).toEqual([]);
});
