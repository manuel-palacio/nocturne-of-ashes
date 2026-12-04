// e2e/last_lock.spec.js
// The last lock played in the browser at a person's pace, with the real fight (no test aids: Doña Sancha
// and her men move, still and strike): from a save resting at the last door to the closing screen, in
// two of the fight's four states. L1, Gonzalo told to choose and the letter kept, from the save the last
// published build wrote resting at the door (`tests/fixtures/saves/last_door/after_the_closing_card.json`,
// written into the browser's storage as a returning player's own); L4, Gonzalo told to obey and the
// letter handed over, from the probe's start at the door (`at=last_door`). Each asserts the door opening,
// Elena's talk, Sancha's entrance with her two or four, the seal's clock filling, the fight ending, the
// collapse, the card's line, the closing screen, and the closing screen again after a reload. Lines are
// read at about 230 words a minute (`readingTime`) or gone on from at once (a clicking pace); each play's
// time is printed. In Chromium the frames of every moment are taken (`build/shots/lock-play-*.png`), and
// a third play in Spanish takes the conversations' frames (`lock-play-es-*`).
const fs = require('fs');
const { test, expect } = require('@playwright/test');
const { state, open, until, playTheLastLock, savedText, writeSave } = require('./helpers');

const FIXTURE = 'tests/fixtures/saves/last_door/after_the_closing_card.json';

// The English text and the Spanish of each line, by its id, from the conversations and their catalogue.
function linesById() {
  const ids = {};
  for (const file of ['dialogue/last_lock.dialogue', 'dialogue/cave.dialogue']) {
    for (const line of fs.readFileSync(file, 'utf8').split('\n')) {
      const m = line.match(/^\s*[^:\s][^:]*: (.*) \[ID:([a-z0-9_]+)\]\s*$/);
      if (m) ids[m[2]] = { en: m[1] };
    }
  }
  const po = fs.readFileSync('assets/i18n/es-dialogue.po', 'utf8');
  const unquote = (text) => text.replace(/\\"/g, '"').replace(/\\\\/g, '\\');
  for (const m of po.matchAll(/msgctxt "([a-z0-9_]+)"\nmsgid "((?:[^"\\]|\\.)*)"\nmsgstr "((?:[^"\\]|\\.)*)"/g)) {
    if (ids[m[1]]) ids[m[1]].es = unquote(m[3]);
  }
  return ids;
}

// The moment each line opens, by its id: its frame's name.
const FRAME_IDS = {
  cave_9a0101: '01-door-iron', cave_9a0102: '02-elena-doorway', cave_9a0103: '02-elena-doorway',
  cave_9a0105: '02b-come-down',
  lock_1a0101: '04-well-breath', lock_1b0101: '05-well-street', lock_1b0104: '05b-well-boy-gate',
  lock_1c0101: '06-well-drink', lock_1c0106: '07-well-count', lock_1d0102: '08-well-seals',
  lock_1d0104: '09-well-wall', lock_1d0106: '10-well-door', lock_1d0109: '11-well-last-lock',
  lock_1d0111: '12-well-under', lock_1e0102: '13-letter-kept', lock_1e0106: '13-letter-handed',
  lock_2a0101: '14-quiet', lock_2a0103: '15-mail-few', lock_2a0104: '15-mail-many',
  lock_2b0101: '16-sancha', lock_2b0102: '17-order', lock_2b0104: '18-refusal',
  lock_2c0101: '19-gonzalo-with', lock_2c0102: '19-gonzalo-aside',
  lock_2d0101: '20-zahra', lock_2d0102: '20-zahra', lock_2d0103: '20-zahra', lock_2d0201: '20-zahra',
  lock_2d0202: '20-zahra', lock_2d0203: '20-zahra', lock_2d0204: '20-zahra', lock_2d0301: '20-zahra',
  lock_2d0302: '20-zahra', lock_2d0303: '20-zahra', lock_2e0101: '21-keep-them-off',
  lock_3a0101: '30-gonzalo-up', lock_4a0101: '31-kerb-novem', lock_4a0102: '32-out-by-the-conduit',
  lock_4b0101: '35-arch', lock_4b0102: '36-elena-last', lock_4b0103: '36-elena-last',
  lock_4c0101: '37-dark', lock_4c0102: '37-dark', lock_4c0103: '37-dark', lock_4c0104: '37-dark',
};

// Takes the frame of each moment once, its name after `prefix` and the state's `tag` ("l1", "l4"). In
// Spanish (`lang`) only the conversations' frames.
function framer(page, tag, lang = 'en') {
  const ids = linesById();
  const byText = {};
  for (const [id, line] of Object.entries(ids)) {
    if (FRAME_IDS[id] && line[lang]) byText[line[lang]] = FRAME_IDS[id];
  }
  const taken = new Set();
  const prefix = lang === 'en' ? `lock-play-${tag}-` : `lock-play-es-${tag}-`;
  fs.mkdirSync('build/shots', { recursive: true });
  let leftAt = 0;
  let wonAt = 0;
  const take = async (name, wait = 400) => {
    if (taken.has(name)) return;
    taken.add(name);
    await page.waitForTimeout(wait);
    await page.screenshot({ path: `build/shots/${prefix}${name}.png` });
  };
  return async (s) => {
    if (s.talking && byText[s.line]) await take(byText[s.line]);
    if (lang !== 'en') return;
    if (s.room === 'first_lock' && !s.talking && !s.flags.includes('lock_well_spoken')) await take('03-arrival', 200);
    const live = s.room === 'first_lock' && s.clock >= 0 && !s.won && s.foes.length > 0;
    if (live) {
      await take('22-fight-start', 600);
      if (s.party.some((m) => m.effects.includes('baleful_eye'))) await take('23-stilled', 100);
      if (s.foe_details.some((f) => f.kind === 'doña sancha' && f.word === 'Iron Sinew')) await take('24-her-sinew', 100);
      if (s.foe_details.some((f) => f.kind === 'doña sancha' && f.winding)) await take('24b-her-blow', 100);
      if (s.clock >= 0.5) await take('25-seal-half', 0);
    }
    if (s.won && !wonAt) {
      wonAt = Date.now();
      const her = s.foe_details.some((f) => f.kind === 'doña sancha');
      await take(her ? '26-won-by-the-clock' : '26-won-by-her-fall', 200);
    }
    if (wonAt && Date.now() - wonAt > 1500) await take('27-won-after', 0);
    if (s.flags.includes('lock_collapsed') || (s.line && s.line.startsWith('The vault will not stand'))) {
      if (!leftAt) leftAt = Date.now();
    }
    if (leftAt && Date.now() - leftAt > 3000) await take('33-leaving-a', 0);
    if (leftAt && Date.now() - leftAt > 7000) await take('33-leaving-b', 0);
    if (leftAt && Date.now() - leftAt > 11000) await take('34-to-the-arch', 0);
    if (s.card) await take(`38-card`, 600);
    if (s.end) await take('39-closing-screen', 1200);
  };
}

// Plays the last lock from where the page stands to the closing screen; asserts what every play must
// show; returns what it saw and the minutes it took.
async function playToTheEnd(page, pace, frames, expectForged) {
  const begun = Date.now();
  let peakClock = 0;
  let foesAtStart = 0;
  let gonzaloAside = false;
  const seen = await playTheLastLock(page, pace, async (s) => {
    if (s.room === 'first_lock' && s.clock >= 0 && !s.won) {
      peakClock = Math.max(peakClock, s.clock);
      // Her men in the fight (`foes` leaves out those standing staged, unseen, in the stair's passage).
      if (foesAtStart === 0 && s.foes.length > 1) foesAtStart = s.foes.length - 1;
    }
    if (s.flags.includes('stands_aside_first_lock:gonzalo')) gonzaloAside = true;
    if (frames) await frames(s);
  });
  const minutes = (Date.now() - begun) / 60000;
  const s = await state(page);
  expect(seen.rooms).toEqual(['hall_of_locks', 'first_lock']);
  expect(s.flags).toEqual(expect.arrayContaining(['last_door_open', 'lock_well_spoken', 'lock_sancha_spoke',
    'first_lock_won', 'lock_collapsed']));
  expect(foesAtStart).toBeGreaterThanOrEqual(1);
  expect(foesAtStart).toBeLessThanOrEqual(expectForged);
  expect(peakClock).toBeGreaterThan(0.1);
  expect(seen.cards.length).toBe(1);
  expect(seen.cards[0]).toContain('The Long Sleep.');
  expect(s.end).toBe(true);
  return { seen, minutes, gonzaloAside, peakClock };
}

// The closing screen again after a reload, and no room.
async function reloadsToTheEnd(page) {
  await expect.poll(async () => (await savedText(page)) || '', { timeout: 15000 }).toContain('after_the_end');
  await page.goto('/?probe=1');
  await page.waitForFunction(() => window.nocturneStarted === true, null, { timeout: 60000 });
  await until(page, () => { window.nocturneProbe(); return window.nocturneState.end; }, null, 30000);
  const s = await state(page);
  expect(s.end).toBe(true);
  expect(s.talking).toBe(false);
}

test('L1: a save resting at the last door, Gonzalo beside them, the letter kept, at a reading pace', async ({ page }) => {
  test.setTimeout(1500000);
  // The page writes a save at the door, which the last build's resting save then replaces.
  let errors = await open(page, 'probe=1&fresh=1&at=last_door');
  await expect.poll(async () => (await savedText(page)) || '', { timeout: 15000 }).toContain('hall_of_locks');
  await writeSave(page, fs.readFileSync(FIXTURE, 'utf8'));
  errors = await open(page, 'probe=1');
  let s = await state(page);
  expect(s.room).toBe('hall_of_locks');
  expect(s.flags).toEqual(expect.arrayContaining(['gonzalo_told_to_choose', 'kept_letter', 'last_door_heard']));
  expect(s.closing).toBe(false);
  const frames = test.info().project.name === 'chromium' ? framer(page, 'l1') : null;
  const { seen, minutes } = await playToTheEnd(page, 'reading', frames, 2);
  console.log(`[${test.info().project.name}] L1 from the last door at a reading pace: ${minutes.toFixed(1)} min, `
    + `${seen.lines.length} lines, falls ${seen.fell}, won by ${seen.won}`);
  expect(seen.lines).toContain('Mail, on the stair. Not many.');
  expect(seen.lines).toContain('I said I would choose when it came. It has come, Sancha.');
  expect(seen.lines).toContain('He did both.');
  expect(seen.cards[0]).toContain('and Zahra and Gonzalo after her');
  await reloadsToTheEnd(page);
  expect(errors).toEqual([]);
});

test('L4: the probe at the last door, Gonzalo standing out, the letter handed over, at a clicking pace', async ({ page }) => {
  test.setTimeout(1500000);
  const errors = await open(page, 'probe=1&fresh=1&at=last_door');
  let s = await state(page);
  expect(s.room).toBe('hall_of_locks');
  expect(s.flags).not.toContain('gonzalo_told_to_choose');
  expect(s.flags).not.toContain('kept_letter');
  const frames = test.info().project.name === 'chromium' ? framer(page, 'l4') : null;
  const { seen, minutes, gonzaloAside } = await playToTheEnd(page, 'clicking', frames, 4);
  console.log(`[${test.info().project.name}] L4 from the last door at a clicking pace: ${minutes.toFixed(1)} min, `
    + `${seen.lines.length} lines, falls ${seen.fell}, won by ${seen.won}`);
  expect(seen.lines).toContain('Mail, on the stair. Many.');
  expect(seen.lines).toContain('My order was that nobody reaches what is under there. She is seeing to it. I stand here.');
  expect(seen.lines).toContain('I go up. I will tell him what I saw, Álvar. All of it.');
  expect(gonzaloAside).toBe(true);
  s = await state(page);
  expect(s.flags).toContain('gonzalo_went_up');
  expect(seen.cards[0]).toContain('and Zahra after her.');
  await reloadsToTheEnd(page);
  expect(errors).toEqual([]);
});

test('the last lock in Spanish, L4, at a clicking pace', async ({ page }) => {
  test.skip(test.info().project.name !== 'chromium', 'once, in Chromium');
  test.setTimeout(1500000);
  const errors = await open(page, 'probe=1&fresh=1&at=last_door&lang=es');
  const frames = framer(page, 'l4', 'es');
  const seen = await playTheLastLock(page, 'clicking', frames);
  const s = await state(page);
  expect(s.end).toBe(true);
  expect(s.flags).toEqual(expect.arrayContaining(['lock_well_spoken', 'lock_sancha_spoke', 'lock_collapsed']));
  expect(seen.lines).toContain('Novem. Está cerrado.');
  expect(seen.cards[0]).toContain('El largo sueño.');
  expect(errors).toEqual([]);
});
