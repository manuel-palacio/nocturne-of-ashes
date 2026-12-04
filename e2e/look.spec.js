// e2e/look.spec.js
// The browser budget: frame rate with everyone on screen, the time a first load takes, and the frames
// the owner is shown (build/e2e/look-<frame>-<browser>.png, 1280 × 720 at twice the pixel density).
const { test, expect } = require('@playwright/test');
const { state, open, until, talkThrough, use, fightAsThePlayer, playTheNight, playTheDescent, playTheLastLock, savedText,
  writeSave } = require('./helpers');
const fs = require('fs');

// Where a frame for the owner is saved, by the browser that drew it.
const frame = (name) => `build/e2e/look-${name}-${test.info().project.name}.png`;

const inside = (at, box) => at[0] > 0 && at[0] < box.width && at[1] > 0 && at[1] < box.height;

// Waits until the selected member has stopped walking.
async function settle(page) {
  let last = (await state(page)).pos;
  for (let i = 0; i < 40; i++) {
    await page.waitForTimeout(250);
    const now = (await state(page)).pos;
    if (Math.hypot(now[0] - last[0], now[1] - last[1]) < 0.01) return;
    last = now;
  }
}

// The frame rate of each of the next `seconds` seconds.
async function rates(page, seconds, primitives = []) {
  const found = [];
  for (let i = 0; i < seconds; i++) {
    await page.waitForTimeout(1000);
    const s = await state(page);
    found.push(s.fps);
    primitives.push(s.drawn_primitives);
  }
  return found;
}

// The regression ceiling on the primitives drawn in a frame (every pass counted, the two shadow-casting
// lights' included), for the busiest frames below the first hall: the gallery's fight and the hall with
// its four wardens woken. Measured with the mesh LOD threshold at 2 pixels, in one-second samples: the
// gallery's fight 99,000-128,000 in Chromium and 104,000-120,000 in Firefox; the wardens 82,000-84,000
// and 69,000-70,000 (at 1 pixel: up to 200,000 and 125,000). The budget proper is the frame rate.
const PRIMITIVES_CEILING = 250000;

test.describe('the frame rate with everyone on screen', () => {
  test('the skirmish holds 30 frames a second with the party and six crusaders fighting', async ({ page }) => {
    test.setTimeout(120000);
    const errors = await open(page, 'skirmish=1&probe=1');
    const box = await page.locator('canvas').boundingBox();
    // The camera drawn back as far as it goes, so that both groups of crusaders (x ≈ 1 and x ≈ 9)
    // fit on screen with the party.
    await page.mouse.move(box.x + box.width / 2, box.y + box.height / 2);
    for (let i = 0; i < 6; i++) {
      await page.mouse.wheel(0, 100);
      await page.waitForTimeout(100);
    }
    // Álvar, quickened by Iron Sinew, runs east past the first group to between the two, so that
    // all six come at the party while all six still stand.
    const full = (await state(page)).party.map((m) => m.health);
    await page.keyboard.press('1');
    for (let i = 0; i < 15 && (await state(page)).pos[0] < 3; i++) {
      await page.mouse.click(box.x + box.width * 0.9, box.y + box.height * 0.5);
      await page.waitForTimeout(400);
    }
    // The fight's window starts at the first blow with all six standing and on screen.
    await until(page, (from) => {
      window.nocturneProbe();
      const s = window.nocturneState;
      const view = s.view;
      const onScreen = s.foes.filter((p) => p[0] > 0 && p[0] < view[0] && p[1] > 0 && p[1] < view[1]);
      return s.party.some((m, k) => m.health < from[k]) && s.enemies === 6 && onScreen.length === 6;
    }, full, 20000);
    await page.screenshot({ path: `build/e2e/budget-skirmish-${test.info().project.name}.png` });
    const fighting = await rates(page, 10);
    const end = await state(page);
    console.log(`fighting, frames a second: ${fighting.join(' ')}; ${end.enemies} crusaders standing at the end`);
    expect(end.party.length).toBe(3);
    expect(Math.min(...fighting)).toBeGreaterThanOrEqual(30);
    expect(errors).toEqual([]);
  });

  test('the haven holds 30 frames a second with all five people in view', async ({ page }) => {
    test.setTimeout(120000);
    const errors = await open(page, 'probe=1&fresh=1');
    await until(page, () => { window.nocturneProbe(); return window.nocturneState.talking; });
    await talkThrough(page, '1');
    // Álvar walks to the middle of the room, and the camera draws back until all five are in view.
    const box = await page.locator('canvas').boundingBox();
    for (let i = 0; i < 6 && (await state(page)).pos[0] < -1; i++) {
      await page.mouse.click(box.x + box.width * 0.65, box.y + box.height * 0.55);
      await page.waitForTimeout(1000);
    }
    await settle(page);
    const names = ['Malakor', 'Íñigo', 'The captive', 'Zahra', 'Gonzalo'];
    const allInView = (people) => names.every((name) => people[name] && inside(people[name], box));
    await page.mouse.move(box.x + box.width / 2, box.y + box.height / 2);
    for (let i = 0; i < 8 && !allInView((await state(page)).people); i++) {
      await page.mouse.wheel(0, 100);
      await page.waitForTimeout(400);
    }
    expect(allInView((await state(page)).people)).toBe(true);
    await page.waitForTimeout(1000);
    const seconds = await rates(page, 5);
    console.log(`haven, frames a second: ${seconds.join(' ')}`);
    await page.screenshot({ path: `build/e2e/budget-haven-${test.info().project.name}.png` });
    expect(allInView((await state(page)).people)).toBe(true);
    expect(Math.min(...seconds)).toBeGreaterThanOrEqual(30);
    expect(errors).toEqual([]);
  });

  // The rooms below the first hall, each with its fight going: in the gallery the party walks east past
  // the stair's screen into the archers' sight and the men coming down the walk; in the hall it steps
  // into the doorway and the guard presses it there.
  // The hall with its four wardens woken (`at=wardens`): the party in the octagon, the wardens coming.
  for (const [room, at, walk, ceiling] of [['flooded_gallery', 'flooded_gallery', [0.8, 0.62], true],
    ['hall_of_locks', 'hall_of_locks', [0.5, 0.3], false], ['hall_of_locks', 'wardens', [0.5, 0.3], true]]) {
    const what = at === 'wardens' ? 'the hall of locks with its four wardens woken' : `the ${room.replace(/_/g, ' ')}`;
    test(`${what} holds 30 frames a second with its fight going`, async ({ page }) => {
      test.setTimeout(120000);
      const errors = await open(page, `probe=1&fresh=1&at=${at}`);
      // The word on arriving (Gonzalo at the stair's foot, the captain in the doorway) said first: it
      // holds the world, and a held frame measures nothing.
      await talkThrough(page, '1');
      const box = await page.locator('canvas').boundingBox();
      for (let i = 0; i < 3; i++) {
        await page.mouse.click(box.x + box.width * walk[0], box.y + box.height * walk[1]);
        await page.waitForTimeout(1000);
      }
      // A page opened straight into a room (`at=`) has had no warm-up behind a title: the first sight of
      // a woken warden links its programs then, as the warm-up would have before (one held frame in
      // Firefox). A second for that, then the samples.
      await page.waitForTimeout(1000);
      const primitives = [];
      const seconds = await rates(page, 6, primitives);
      const s = await state(page);
      console.log(`${at}, frames a second: ${seconds.join(' ')}; ${s.enemies} enemies, bolts ${s.bolts}, drawn primitives ${primitives.join(' ')}`);
      await page.screenshot({ path: `build/e2e/budget-${at}-${test.info().project.name}.png` });
      expect(s.room).toBe(room);
      expect(s.enemies).toBeGreaterThan(0);
      expect(Math.min(...seconds)).toBeGreaterThanOrEqual(30);
      if (ceiling) expect(Math.max(...primitives)).toBeLessThanOrEqual(PRIMITIVES_CEILING);
      expect(errors).toEqual([]);
    });
  }

  // The first lock's fight at its fullest (`at=last_door`: Gonzalo told to obey, the letter handed over):
  // the door's moment, Elena's talk and Sancha's said, then Sancha and her four on the fight's ground with
  // the party, Elena kneeling at the seal, the ninth stone's glow and light coming.
  test('the first lock holds 30 frames a second with Sancha and her four fighting', async ({ page }) => {
    test.setTimeout(240000);
    const errors = await open(page, 'probe=1&fresh=1&at=last_door');
    for (let i = 0; i < 400; i++) {
      const s = await state(page);
      if (s.room === 'first_lock' && !s.talking && s.clock >= 0 && s.foes.length > 0) break;
      if (s.talking && s.line) await page.keyboard.press('Enter');
      await page.waitForTimeout(300);
    }
    await page.waitForTimeout(1000);
    const primitives = [];
    const seconds = await rates(page, 6, primitives);
    const s = await state(page);
    console.log(`first_lock, frames a second: ${seconds.join(' ')}; ${s.enemies} enemies, clock ${s.clock.toFixed(2)}, drawn primitives ${primitives.join(' ')}`);
    await page.screenshot({ path: `build/e2e/budget-first_lock-${test.info().project.name}.png` });
    expect(s.room).toBe('first_lock');
    expect(s.enemies).toBeGreaterThanOrEqual(3);
    expect(Math.min(...seconds)).toBeGreaterThanOrEqual(30);
    expect(Math.max(...primitives)).toBeLessThanOrEqual(PRIMITIVES_CEILING);
    expect(errors).toEqual([]);
  });
});

// The moment, in the page's own clock (milliseconds since navigation), that `fn` first held there:
// taken inside the page, so a main thread held by the engine cannot shift it.
async function pageTimeWhen(page, fn, timeout) {
  await page.waitForFunction(`(() => {
    if (!(${fn})()) return false;
    window.__heldAt = window.__heldAt || performance.now();
    return true;
  })()`, null, { timeout, polling: 50 });
  const at = await page.evaluate(() => { const t = window.__heldAt; window.__heldAt = undefined; return t; });
  return at;
}

// Continue at once into the first lock, warmed last, and to the closing screen from a save after the
// end: measured in Firefox at about 18.3 s and 3.1 s (the closing screen shows as the title answers);
// the bounds leave an honest margin.
const LOCK_CONTINUE_BOUND = 22000;
const END_CONTINUE_BOUND = 10000;

const answers = () => {
  if (window.nocturneStarted !== true) return false;
  window.nocturneProbe();
  return window.nocturneState !== undefined;
};

test('a first load has the title answering in under 20 seconds', { tag: '@alone' }, async ({ page }) => {
  test.setTimeout(90000);
  // Each test has a fresh browser context, so nothing is cached.
  await page.setViewportSize({ width: 1280, height: 720 });
  await page.goto('/?probe=1&fresh=1&title=1');
  const at = await pageTimeWhen(page, answers.toString(), 60000);
  console.log(`first load: the title answers at ${(at / 1000).toFixed(1)} s`);
  expect((await state(page)).title).toBe(true);
  expect(at).toBeLessThan(20000);
});

test('New game pressed as soon as the title answers reaches the burning quarter within 15 s of the page opening', { tag: '@alone' }, async ({ page }) => {
  test.setTimeout(90000);
  await page.setViewportSize({ width: 1280, height: 720 });
  await page.goto('/?probe=1&fresh=1&title=1');
  const answered = await pageTimeWhen(page, answers.toString(), 60000);
  await page.keyboard.press('Enter');
  const quarter = await pageTimeWhen(page, (() => {
    window.nocturneProbe();
    const s = window.nocturneState;
    return !s.title && s.room === 'quarter_street';
  }).toString(), 30000);
  console.log(`title answers at ${(answered / 1000).toFixed(1)} s; the burning quarter at ${(quarter / 1000).toFixed(1)} s`);
  expect(quarter).toBeLessThan(15000);
});

// A returning player resting at the last door presses Continue as soon as the title answers: the hall is
// drawn first by the warm-up, then entered (the first lock, warmed last, does not delay it). Measured at
// about 17 s in Firefox on the development machine; 20 s leaves an honest margin.
test('Continue pressed as soon as the title answers enters the hall of the locks', { tag: '@alone' }, async ({ page }) => {
  test.setTimeout(150000);
  await page.setViewportSize({ width: 1280, height: 720 });
  await page.goto('/?probe=1&fresh=1&at=last_door');
  await expect.poll(async () => {
    const text = await savedText(page);
    return text && JSON.parse(text).room;
  }, { timeout: 60000 }).toBe('hall_of_locks');
  await page.goto('/?probe=1&title=1');
  const answered = await pageTimeWhen(page, answers.toString(), 60000);
  await page.keyboard.press('Enter');
  const hall = await pageTimeWhen(page, (() => {
    window.nocturneProbe();
    const s = window.nocturneState;
    return !s.title && s.room === 'hall_of_locks';
  }).toString(), 60000);
  console.log(`title answers at ${(answered / 1000).toFixed(1)} s; Continue into the hall at ${(hall / 1000).toFixed(1)} s`);
  expect(hall).toBeLessThan(20000);
});

// A returning player who saved in the first lock, the room warmed last, presses Continue as soon as the
// title answers: the save's room is warmed first and entered once drawn.
test('Continue pressed as soon as the title answers enters the first lock', { tag: '@alone' }, async ({ page }) => {
  test.setTimeout(240000);
  await page.setViewportSize({ width: 1280, height: 720 });
  await open(page, 'probe=1&fresh=1&at=last_door');
  // Through the door's moment, its lines gone on from, into the first lock, which saves on entering.
  for (let i = 0; i < 300; i++) {
    const s = await state(page);
    if (s.room === 'first_lock') break;
    if (s.talking && s.line) await page.keyboard.press('Enter');
    await page.waitForTimeout(300);
  }
  await expect.poll(async () => {
    const text = await savedText(page);
    return text && JSON.parse(text).room;
  }, { timeout: 60000 }).toBe('first_lock');
  await page.goto('/?probe=1&title=1');
  const answered = await pageTimeWhen(page, answers.toString(), 60000);
  await page.keyboard.press('Enter');
  const lock = await pageTimeWhen(page, (() => {
    window.nocturneProbe();
    const s = window.nocturneState;
    return !s.title && s.room === 'first_lock';
  }).toString(), 60000);
  console.log(`title answers at ${(answered / 1000).toFixed(1)} s; Continue into the first lock at ${(lock / 1000).toFixed(1)} s`);
  expect(lock).toBeLessThan(LOCK_CONTINUE_BOUND);
});

// A returning player's commonest way: Continue into the hall as soon as the title answers, the door's talk
// clicked through at once, played on at a clicking pace to the collapse. The first lock may be entered
// before its turn in the warm-up; it is warmed in the talks (the door's, then the well's), so no frame
// from the well to the card holds the page.
test('Continue into the hall, clicked through at once: no frame held from the well to the card', { tag: '@alone' }, async ({ page }) => {
  test.setTimeout(420000);
  await page.setViewportSize({ width: 1280, height: 720 });
  await page.addInitScript(() => {
    window.__frames = [];
    const tick = () => { window.__frames.push(performance.now()); requestAnimationFrame(tick); };
    requestAnimationFrame(tick);
  });
  await page.goto('/?probe=1&fresh=1&at=last_door');
  await expect.poll(async () => {
    const text = await savedText(page);
    return text && JSON.parse(text).room;
  }, { timeout: 60000 }).toBe('hall_of_locks');
  await page.goto('/?probe=1&title=1');
  await pageTimeWhen(page, answers.toString(), 60000);
  await page.keyboard.press('Enter');
  let from = null;
  for (let i = 0; i < 2000 && from === null; i++) {
    const s = await state(page);
    if (s.room === 'first_lock' && !s.title) from = await page.evaluate(() => performance.now());
    else if (s.talking && s.line) await page.keyboard.press('Enter');
    else await page.waitForTimeout(50);
  }
  expect(from).not.toBeNull();
  let to = null;
  await playTheLastLock(page, 'clicking', async (s) => {
    if (to === null && s.card) to = await page.evaluate(() => performance.now());
  });
  expect(to).not.toBeNull();
  const longest = await page.evaluate(([since, until]) => {
    const t = window.__frames.filter((x) => x >= since && x <= until);
    let worst = 0;
    for (let i = 1; i < t.length; i++) worst = Math.max(worst, t[i] - t[i - 1]);
    return Math.round(worst);
  }, [from, to]);
  console.log(`[${test.info().project.name}] Continue into the hall, clicked through: from the well to the card ${((to - from) / 1000).toFixed(1)} s, the longest frame ${longest} ms`);
  expect(longest).toBeLessThan(500);
});

// A save resting after the end: Continue as soon as the title answers shows the closing screen.
test('Continue on a save after the end shows the closing screen', { tag: '@alone' }, async ({ page }) => {
  test.setTimeout(150000);
  await page.setViewportSize({ width: 1280, height: 720 });
  // The page writes a save, which the save after the end then replaces.
  await page.goto('/?probe=1&fresh=1&at=last_door');
  await expect.poll(async () => (await savedText(page)) || '', { timeout: 60000 }).toContain('hall_of_locks');
  await writeSave(page, fs.readFileSync('tests/fixtures/saves/the_end/after_the_end.json', 'utf8'));
  await page.goto('/?probe=1&title=1');
  const answered = await pageTimeWhen(page, answers.toString(), 60000);
  await page.keyboard.press('Enter');
  const end = await pageTimeWhen(page, (() => {
    window.nocturneProbe();
    const s = window.nocturneState;
    return !s.title && s.end;
  }).toString(), 60000);
  console.log(`title answers at ${(answered / 1000).toFixed(1)} s; Continue to the closing screen at ${(end / 1000).toFixed(1)} s`);
  expect(end).toBeLessThan(END_CONTINUE_BOUND);
});

// Once the title's warm-up is over, the street a new game begins in compiles nothing on first sight:
// no frame from New game until well into the street holds the page (in Firefox a program compiled on
// first sight held it for about 1.4 s). Every animation frame's start is recorded by the page itself.
test('after the warm-up the burning quarter shows with no frame held', async ({ page }) => {
  test.setTimeout(180000);
  await page.addInitScript(() => {
    window.__frames = [];
    const tick = () => { window.__frames.push(performance.now()); requestAnimationFrame(tick); };
    requestAnimationFrame(tick);
  });
  const errors = await open(page, 'probe=1&fresh=1&title=1');
  await until(page, () => { window.nocturneProbe(); return window.nocturneState.preparing === false; }, null, 120000);
  await page.waitForTimeout(500);
  const from = await page.evaluate(() => performance.now());
  await page.keyboard.press('Enter');
  await until(page, () => { window.nocturneProbe(); return window.nocturneState.card; }, null, 15000);
  await page.waitForTimeout(1800);
  await page.keyboard.press('Enter');
  await until(page, () => { window.nocturneProbe(); return !window.nocturneState.card; }, null, 15000);
  await page.waitForTimeout(3000);
  const longest = await page.evaluate((since) => {
    const t = window.__frames.filter((x) => x >= since);
    let worst = 0;
    for (let i = 1; i < t.length; i++) worst = Math.max(worst, t[i] - t[i - 1]);
    return Math.round(worst);
  }, from);
  console.log(`the street after the warm-up: the longest frame ${longest} ms`);
  expect((await state(page)).room).toBe('quarter_street');
  expect(longest).toBeLessThan(500);
  expect(errors).toEqual([]);
});

// New game pressed the moment the title answers, the warm-up not yet over: it goes on behind the held
// world (the opening card, read for a few seconds, and the conversations), so the way to the gate,
// reached at a clicking pace, shows with no frame held either.
test('after an immediate New game the way to the gate shows with no frame held', async ({ page }) => {
  test.setTimeout(300000);
  await page.addInitScript(() => {
    window.__frames = [];
    const tick = () => { window.__frames.push(performance.now()); requestAnimationFrame(tick); };
    requestAnimationFrame(tick);
  });
  const errors = await open(page, 'probe=1&fresh=1&title=1');
  await page.keyboard.press('Enter');
  await until(page, () => { window.nocturneProbe(); return window.nocturneState.card; }, null, 30000);
  await page.waitForTimeout(6000);
  let from = null;
  let longest = null;
  const reached = 'reached the way to the gate';
  await playTheNight(page, 'clicking', { 'I did not... I did not look whose.': 1 }, async (s) => {
    if (s.room !== 'gate_way') {
      from = await page.evaluate(() => performance.now());
      return;
    }
    await page.waitForTimeout(3000);
    longest = await page.evaluate((since) => {
      const t = window.__frames.filter((x) => x >= since);
      let worst = 0;
      for (let i = 1; i < t.length; i++) worst = Math.max(worst, t[i] - t[i - 1]);
      return Math.round(worst);
    }, from);
    throw new Error(reached);
  }).catch((e) => { if (e.message !== reached) throw e; });
  console.log(`the way to the gate after an immediate New game: the longest frame ${longest} ms`);
  expect(longest).not.toBeNull();
  expect(longest).toBeLessThan(500);
  expect(errors).toEqual([]);
});

// New game pressed the moment the title answers and the opening card dismissed the instant it answers:
// the rooms still warming behind it, Álvar's first line gone on from at once, the street is played at
// a clicking pace through its first fight with no frame held over 500 ms from the moment he has control.
test('after an immediate New game and the card dismissed at once, the first fight shows no frame held', async ({ page }) => {
  test.setTimeout(300000);
  await page.addInitScript(() => {
    window.__frames = [];
    const tick = () => { window.__frames.push(performance.now()); requestAnimationFrame(tick); };
    requestAnimationFrame(tick);
  });
  const errors = await open(page, 'probe=1&fresh=1&title=1');
  await page.keyboard.press('Enter');
  await until(page, () => { window.nocturneProbe(); return window.nocturneState.card; }, null, 30000);
  // Enter every 50 ms: the card closes the instant it answers, and so does the line after it.
  for (let i = 0; i < 400; i++) {
    const s = await state(page);
    if (!s.card && !s.talking && s.room === 'quarter_street') break;
    await page.keyboard.press('Enter');
    await page.waitForTimeout(50);
  }
  const s0 = await state(page);
  expect(s0.card || s0.talking).toBe(false);
  const from = await page.evaluate(() => performance.now());
  const done = 'the first fight is over';
  const standing = s0.enemies;
  let sawFoe = false;
  await playTheNight(page, 'clicking', {}, async (s) => {
    if (s.foes.length > 0) sawFoe = true;
    if (s.enemies < standing) throw new Error(done);
  }).catch((e) => { if (e.message !== done) throw e; });
  const over = await page.evaluate(() => performance.now());
  expect((await state(page)).enemies).toBe(standing - 1);
  const longest = await page.evaluate((since) => {
    const t = window.__frames.filter((x) => x >= since);
    let worst = 0;
    for (let i = 1; i < t.length; i++) worst = Math.max(worst, t[i] - t[i - 1]);
    return Math.round(worst);
  }, from);
  console.log(`[${test.info().project.name}] the first fight after an instant dismissal: control at ${(from / 1000).toFixed(1)} s, the looter down ${((over - from) / 1000).toFixed(1)} s later, the longest frame ${longest} ms`);
  expect(sawFoe).toBe(true);
  expect(longest).toBeLessThan(500);
  expect(errors).toEqual([]);
});

// The moments of the last lock framed for the owner, by the id of the line that opens each.
const LOCK_MOMENTS = {
  cave_9a0102: 'door', cave_9a0103: 'door', lock_1a0101: 'well', lock_1e0102: 'letter-kept',
  lock_1e0106: 'letter-handed', lock_2b0101: 'sancha', lock_2c0101: 'gonzalo-with', lock_2c0102: 'gonzalo-aside',
  lock_4a0101: 'collapse', lock_4b0101: 'arch',
};

// The English text of each line of the last lock's conversations, by its id.
function lockLines() {
  const ids = {};
  for (const file of ['dialogue/last_lock.dialogue', 'dialogue/cave.dialogue']) {
    for (const line of fs.readFileSync(file, 'utf8').split('\n')) {
      const m = line.match(/^\s*[^:\s][^:]*: (.*) \[ID:([a-z0-9_]+)\]\s*$/);
      if (m) ids[m[2]] = m[1];
    }
  }
  return ids;
}

test.describe('the frames for the owner', () => {
  test.use({ deviceScaleFactor: 2 });
  fs.mkdirSync('build/e2e', { recursive: true });

  test('the title, the waking and the haven forge', async ({ page }) => {
    test.setTimeout(120000);
    const errors = await open(page, 'probe=1&fresh=1&title=1');
    await page.screenshot({ path: frame('title') });
    // The waking: a game begun in the Fragua (a new game begins in the burning quarter).
    await open(page, 'probe=1&fresh=1');
    await until(page, () => { window.nocturneProbe(); return window.nocturneState.talking; }, null, 30000);
    await page.waitForTimeout(1500);
    await page.screenshot({ path: frame('waking') });
    await talkThrough(page, '1');
    // To the floor in front of the forge, between Malakor and the smith.
    const people = (await state(page)).people;
    const box = await page.locator('canvas').boundingBox();
    const x = (people['Malakor'][0] + people['Íñigo'][0]) / 2;
    const y = Math.max(people['Malakor'][1], people['Íñigo'][1]) + 60;
    await page.mouse.click(box.x + x, box.y + y);
    await page.waitForTimeout(500);
    await settle(page);
    await page.waitForTimeout(1500);
    await page.screenshot({ path: frame('forge') });
    expect(errors).toEqual([]);
  });

  // The burning quarter, played from New game at a clicking pace, the boy sent to the gate and Elena
  // told to run: a frame at each of its moments (look-night-<moment>-<browser>.png).
  test('the night: the card, the first looter, the boy, the meeting, on the way, the gate, the ambush, the Turning', async ({ page }) => {
    test.setTimeout(600000);
    const errors = await open(page, 'probe=1&fresh=1&title=1');
    await page.keyboard.press('Enter');
    await until(page, () => { window.nocturneProbe(); return window.nocturneState.room === 'quarter_street'; }, null, 30000);
    const taken = [];
    const take = async (name, settle) => {
      if (taken.includes(name)) return;
      taken.push(name);
      await page.waitForTimeout(settle);
      await page.screenshot({ path: frame(`night-${name}`) });
    };
    const lines = {
      'Mercy, brother! Mercy. I have thrown it down, look.': 'boy',
      'You keep touching your belt. The letter is safe, brother.': 'way',
      'Keep it, friar. She has no time to read.': 'gate',
    };
    let gateSeen = false;
    await playTheNight(page, 'clicking', { 'I did not... I did not look whose.': 1 }, async (s) => {
      if (s.card) {
        await take(s.room === 'quarter_street' ? 'card' : 'turning', 1800);
        return;
      }
      if (s.talking && s.line) {
        const name = lines[s.line] || (s.line.startsWith('Ptolemy') ? 'meeting' : undefined);
        if (name) await take(name, 1000);
        if (name === 'gate') gateSeen = true;
        return;
      }
      if (s.room === 'quarter_street' && s.flags.includes('night_begun') && s.foes.length > 0) {
        await take('looter', 1500);
      } else if (gateSeen && s.room === 'gate_way' && s.foes.length > 0) {
        await take('ambush', 3000);
      }
    });
    expect(taken.sort()).toEqual(['ambush', 'boy', 'card', 'gate', 'looter', 'meeting', 'turning', 'way']);
    expect(errors).toEqual([]);
  });

  test('the vault at spawn, the last lock, the gallery below, and the last door opening', async ({ page }) => {
    test.setTimeout(300000);
    const errors = await open(page, 'probe=1&fresh=1&at=vault&calm=1');
    await page.waitForTimeout(1000);
    await page.screenshot({ path: frame('vault') });
    // The vault fought to cleared, `calm=1` keeping the crusaders still, played with the Blood: Iron
    // Sinew, feeds on the marked, blows at the rest.
    await fightAsThePlayer(page, 150);
    expect((await state(page)).cleared).toBe(true);
    // The last lock tried: it does not yield, and says the way on is the stair down.
    const line = 'The way on is the stair down.';
    await use(page, 'LastLock', (t) => t.notice === line);
    await settle(page);
    expect((await state(page)).notice).toBe(line);
    await page.screenshot({ path: frame('lock') });
    // The west door, the stair down now: below it, the flooded gallery, its fight about to begin.
    await use(page, 'WestDoor', (t) => t.room === 'flooded_gallery');
    await page.waitForTimeout(800);
    await page.screenshot({ path: frame('gallery') });
    // At the last door, its fight over and its wheels open (`at=last_door`): no card now; the door opens
    // from within, its first line on show.
    const below = await open(page, 'probe=1&fresh=1&at=last_door&calm=1');
    await until(page, () => { window.nocturneProbe(); const t = window.nocturneState; return t.talking && t.line !== ''; });
    await page.waitForTimeout(500);
    const door = await state(page);
    expect(door.room).toBe('hall_of_locks');
    await page.screenshot({ path: frame('door') });
    expect(errors).toEqual([]);
    expect(below).toEqual([]);
  });

  // The descent below the first hall, played from the foot of the stair at a clicking pace with the
  // real fights and the first answer at each choice (no test aid): a frame at each of its moments
  // (look-cave-<moment>-<browser>.png), each taken once, as its line shows or as it comes.
  test('the descent: the stair, the archers, the candle, the sergeant, the doorway, the wheels, the wardens, Gonzalo, the door', async ({ page }) => {
    test.setTimeout(900000);
    const errors = await open(page, 'probe=1&fresh=1&at=flooded_gallery');
    const taken = [];
    const take = async (name, settle) => {
      if (taken.includes(name)) return;
      taken.push(name);
      await page.waitForTimeout(settle);
      await page.screenshot({ path: frame(`cave-${name}`) });
    };
    const lines = {
      'I came down this stair once, long ago. As far as the water, and no further.': 'stair',
      'A candle, burned down to its dish. The wax is still soft.': 'candle',
      'Well, friar? I cannot run, and I am too tired to beg.': 'sergeant',
      'Álvar. Before we came down, Malakor spoke to me alone.': 'gonzalo',
      '...Álvar?': 'door',
    };
    await playTheDescent(page, 'clicking', {}, [], async (s) => {
      if (s.talking) {
        if (lines[s.line]) await take(lines[s.line], 600);
        return;
      }
      const lock = (s.wheels || {}).hall_of_locks_wheels;
      const woken = s.flags.includes('hall_of_locks_wardens_woken');
      if (s.room === 'flooded_gallery' && s.foes.length > 0 && (s.bolts > 0 || s.pos[0] > -6)) await take('archers', 300);
      else if (s.room === 'hall_of_locks' && s.foes.length > 0 && !woken) await take('doorway', 1000);
      else if (lock && lock.turned.length > 0 && !lock.open) await take('wheels', 300);
      else if (s.room === 'hall_of_locks' && s.foes.length > 0 && woken) await take('wardens', 1500);
    });
    expect(taken.sort()).toEqual(['archers', 'candle', 'door', 'doorway', 'gonzalo', 'sergeant', 'stair', 'wardens', 'wheels']);
    expect(errors).toEqual([]);
  });

  test('the crush: all nine close together mid-fight, the pointer on a sergeant', async ({ page }) => {
    test.setTimeout(180000);
    const errors = await open(page, 'skirmish=1&probe=1');
    const box = await page.locator('canvas').boundingBox();
    const full = (await state(page)).party.map((m) => m.health);
    // Álvar, quickened by Iron Sinew, runs east to between the two groups of crusaders, so that both
    // close on the party at once, all six standing.
    await page.keyboard.press('1');
    for (let i = 0; i < 15 && (await state(page)).pos[0] < 3; i++) {
      await page.mouse.click(box.x + box.width * 0.9, box.y + box.height * 0.5);
      await page.waitForTimeout(400);
    }
    // The first blow with all six standing, and the six closed in round the party: every foe within
    // 170 px (about two metres at this zoom) of where they stand together.
    await until(page, (from) => {
      window.nocturneProbe();
      const s = window.nocturneState;
      if (!s.party.some((m, k) => m.health < from[k]) || s.enemies !== 6) return false;
      const cx = s.foes.reduce((a, p) => a + p[0], 0) / s.foes.length;
      const cy = s.foes.reduce((a, p) => a + p[1], 0) / s.foes.length;
      return s.foes.every((p) => Math.hypot(p[0] - cx, p[1] - cy) < 170);
    }, full, 30000);
    await page.keyboard.press('Space');
    await until(page, () => { window.nocturneProbe(); return window.nocturneState.paused; });
    const sergeant = (await state(page)).foe_details.find((f) => f.kind === 'sergeant');
    // His head, the part of a figure least often covered in a crowd seen from above.
    await page.mouse.move(box.x + sergeant.head[0], box.y + sergeant.head[1]);
    await page.waitForTimeout(500);
    const s = await state(page);
    console.log(`the crush: ${s.enemies} enemies standing; the pointer's label: "${s.hover}"`);
    await page.screenshot({ path: frame('crush') });
    expect(s.hover).toBe('Sergeant — attack');
    expect(errors).toEqual([]);
  });

  // The last lock played from the last door to the closing screen at a clicking pace, the real fight
  // fought as a person who answers Doña Sancha, in two states so that the moments that go two ways are
  // seen both ways: from the last published build's save resting at the door (Gonzalo told to choose,
  // the letter kept), and from the probe's start at the door (Gonzalo told to obey, the letter handed
  // over). A frame at each moment, once (look-lock-<state>-<moment>-<browser>.png): the door opening
  // (Elena's first words in it), Elena at the well, the letter, Sancha's entrance, Gonzalo's word, the
  // fight with the seal half lit, the collapse ("Novem"), the arch, the card and the closing screen.
  for (const [tag, wanted] of [['kept', ['letter-kept', 'gonzalo-with']], ['handed', ['letter-handed', 'gonzalo-aside']]]) {
    test(`the last lock, the letter ${tag}: the door, the well, the letter, Sancha, Gonzalo, the fight, the collapse, the arch, the card, the end`, async ({ page }) => {
      test.setTimeout(1200000);
      let errors = await open(page, 'probe=1&fresh=1&at=last_door');
      if (tag === 'kept') {
        // The published build's own save at the door, written into the browser's storage over the one
        // the page made, then a fresh page load: a returning player's.
        await expect.poll(async () => (await savedText(page)) || '', { timeout: 15000 }).toContain('hall_of_locks');
        await writeSave(page, fs.readFileSync('tests/fixtures/saves/last_door/after_the_closing_card.json', 'utf8'));
        errors = await open(page, 'probe=1');
      }
      const byText = {};
      for (const [id, text] of Object.entries(lockLines())) if (LOCK_MOMENTS[id]) byText[text] = LOCK_MOMENTS[id];
      const taken = [];
      const take = async (name, settle) => {
        if (taken.includes(name)) return;
        taken.push(name);
        await page.waitForTimeout(settle);
        await page.screenshot({ path: frame(`lock-${tag}-${name}`) });
      };
      await playTheLastLock(page, 'clicking', async (s) => {
        if (s.talking && byText[s.line]) await take(byText[s.line], 700);
        if (s.room === 'first_lock' && s.clock >= 0.5 && !s.won && s.foes.length > 0) await take('fight-seal-half', 0);
        if (s.card) await take('card', 1800);
        if (s.end) await take('end', 1500);
      });
      expect(taken.sort()).toEqual(['arch', 'card', 'collapse', 'door', 'end', 'fight-seal-half', 'sancha', 'well', ...wanted].sort());
      expect(errors).toEqual([]);
    });
  }

  test('the vault mid-fight and a feed', async ({ page }) => {
    test.setTimeout(180000);
    const errors = await open(page, 'skirmish=1&probe=1');
    const box = await page.locator('canvas').boundingBox();
    const full = (await state(page)).party.map((m) => m.health);
    await page.mouse.click(box.x + box.width * 0.75, box.y + box.height * 0.5);
    await until(page, (from) => {
      window.nocturneProbe();
      return window.nocturneState.party.some((m, k) => m.health < from[k]);
    }, full, 20000);
    await page.waitForTimeout(3000);
    await page.screenshot({ path: frame('fight') });
    // A feed with the mark showing: as soon as a crusader is weak enough to show the mark, the world
    // is paused and Álvar sent to feed on it; then the world is stepped in short paused steps while he
    // is closing in with the mark still showing (it goes when the drinking begins). The last paused
    // frame before it goes is kept, the frame of the order itself when the drinking begins at once.
    const look = () => { window.nocturneProbe(); return window.nocturneState; };
    const setPaused = async (on) => {
      await page.keyboard.press('Space');
      await until(page, (want) => { window.nocturneProbe(); return window.nocturneState.paused === want; }, on);
    };
    let found = false;
    for (let round = 0; round < 10 && !found; round++) {
      const weak = await until(page, () => { window.nocturneProbe(); return window.nocturneState.marked.length > 0; }, null, 5000)
        .then(() => true, () => false);
      if (!weak) {
        await page.mouse.click(box.x + box.width * 0.75, box.y + box.height * 0.5);
        continue;
      }
      await setPaused(true);
      const target = (await page.evaluate(look)).marked[0];
      if (target === undefined || !inside(target, box)) {
        await setPaused(false);
        continue;
      }
      await page.mouse.click(box.x + target[0], box.y + target[1]);
      // On the web a click is taken at the end of its frame (so a key pressed with it goes first): the
      // order shows a frame later.
      await until(page, () => { window.nocturneProbe(); return window.nocturneState.party[0].feeding; }, null, 1000)
        .catch(() => {});
      // The paused frame of the order itself: often the meal is the enemy he is already striking, and
      // the drinking begins within the first step.
      const ordered = await page.evaluate(look);
      let last = ordered.party[0].feeding && ordered.marked.length > 0 ? await page.screenshot() : null;
      for (let step = 0; step < 60; step++) {
        await setPaused(false);
        await page.waitForTimeout(50);
        await setPaused(true);
        const s = await page.evaluate(look);
        if (!s.party[0].feeding || s.marked.length === 0) break;
        last = await page.screenshot();
      }
      if (last !== null) {
        found = true;
        fs.writeFileSync(frame('feed'), last);
      }
      await setPaused(false);
    }
    expect(found).toBe(true);
    expect(errors).toEqual([]);
  });
});
