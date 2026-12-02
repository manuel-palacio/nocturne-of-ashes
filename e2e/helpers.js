// e2e/helpers.js
// What the browser tests share: opening the game with the probe, reading its state, waiting on it and
// talking through a conversation, and clicking towards someone or something to use it.
const { expect } = require('@playwright/test');

// The game's state as the probe (`?probe=1`) reports it.
const state = (page) => page.evaluate(() => { window.nocturneProbe(); return window.nocturneState; });

// Opens the game at 1280 × 720 with the page query `query`, waits until it has started and a second
// more, and returns the list the page's errors are collected in.
async function open(page, query) {
  const errors = [];
  page.on('console', (msg) => { if (msg.type() === 'error') errors.push(msg.text()); });
  page.on('pageerror', (err) => errors.push(err.message));
  await page.setViewportSize({ width: 1280, height: 720 });
  await page.goto('/?' + query);
  await page.waitForFunction(() => window.nocturneStarted === true, null, { timeout: 60000 });
  await page.waitForTimeout(1000);
  return errors;
}

// Waits until `fn(arg)` holds in the page.
const until = (page, fn, arg, timeout = 15000) => page.waitForFunction(fn, arg, { timeout });

// Presses Enter through plain lines and `key` at each choice until the conversation ends.
async function talkThrough(page, key) {
  for (let i = 0; i < 60; i++) {
    const s = await state(page);
    if (!s.talking) return;
    await page.keyboard.press(s.choices.length > 0 ? key : 'Enter');
    await page.waitForTimeout(250);
  }
  throw new Error('the conversation did not end');
}

// A screen point a click can reach: inside the view, off its very edges, and not on the HUD: the party
// panels at the top left (three panels reach about 294 px down and 262 px across), the Gift bar at the
// bottom middle and the controls button at the bottom right. Below the panels, at the left, is game.
const usable = (at, view) => {
  if (!at) return false;
  const [x, y] = at;
  if (x < 12 || x > view[0] - 12 || y < 12 || y > view[1] - 12) return false;
  if (x < 272 && y < 304) return false;
  if (y > view[1] - 70 && Math.abs(x - view[0] / 2) < 210) return false;
  if (x > view[0] - 70 && y > view[1] - 70) return false;
  return true;
};

// Clicks a point `at` (CSS pixels relative to the canvas) if a click can reach it, else a point on
// the way to it, 220 px from the middle of the screen, so Álvar walks towards it.
async function clickTowards(page, at) {
  const box = await page.locator('canvas').boundingBox();
  const s = await state(page);
  let [x, y] = at;
  if (!usable(at, s.view)) {
    const cx = s.view[0] / 2, cy = s.view[1] / 2;
    const k = Math.min(1, 220 / Math.hypot(at[0] - cx, at[1] - cy));
    x = cx + (at[0] - cx) * k;
    y = cy + (at[1] - cy) * k;
  }
  await page.mouse.click(box.x + x, box.y + y);
}

// Fights the room as a player who uses the Blood does, until it is cleared, Álvar falls or `rounds`
// rounds of 1.2 s pass: Iron Sinew (key 1) whenever it is off and paying for it leaves him clear of the
// Fury; a click on a marked enemy, to feed, while his Blood is short of full; else a click on an enemy a
// click can reach. `each(state)` is called at the start of each round. Returns the last state.
async function fightAsThePlayer(page, rounds = 150, each = () => {}) {
  for (let i = 0; i < rounds; i++) {
    const s = await state(page);
    if (s.cleared || s.fallen) return s;
    each(s);
    const alvar = s.party[0];
    if (s.selected === 0 && !alvar.fury && alvar.blood >= 30 && !alvar.effects.includes('iron_sinew')) {
      await page.keyboard.press('1');
    }
    const meal = alvar.blood < 100 ? s.marked.find((at) => usable(at, s.view)) : undefined;
    const foe = meal || s.foes.find((at) => usable(at, s.view)) || s.foes[0];
    await clickTowards(page, foe || [s.view[0] * 0.75, s.view[1] * 0.5]);
    await page.waitForTimeout(1200);
  }
  return state(page);
}

// Walks to and uses the person or door `name` until `done(state)` holds.
async function use(page, name, done) {
  for (let i = 0; i < 30; i++) {
    const s = await state(page);
    if (done(s)) return;
    const at = s.people[name];
    if (!at) throw new Error(`${name} is not on show; on show: ${Object.keys(s.people).join(', ')}`);
    await clickTowards(page, at);
    await page.waitForTimeout(1300);
  }
  expect(done(await state(page)), `using ${name}`).toBe(true);
}

// The burning quarter, the prologue, as a person plays it.
// Where Álvar walks to in each room, in order, the next being the first still east of him.
const WAYS = {
  quarter_street: ['Mark_Pair', 'Mark_Boy'],
  gate_way: ['Mark_Fight1', 'Mark_Talk1', 'Mark_Talk2', 'Mark_Fight2', 'Mark_Gate'],
};

// Seconds a line is on show before the reader goes on: about 230 words a minute, at least one second.
const readingTime = (line) => Math.max(1, line.split(/\s+/).length / 230 * 60);

// Plays the night from the title to the Fragua at `pace` ('reading' or 'clicking'), taking `answers`
// (by the line before the choice: the first choice unless named). `each(state)`, when given, is awaited
// with the state at the start of every round, before anything is pressed or clicked (to take a frame).
// Returns what it saw.
async function playTheNight(page, pace, answers = {}, each = null) {
  const seen = { lines: [], mortalLapses: 0, rooms: [], fell: 0 };
  let lastLine = '';
  for (let round = 0; round < 1200; round++) {
    const s = await state(page);
    if (each) await each(s);
    if (s.room === 'haven') return seen;
    if (seen.rooms[seen.rooms.length - 1] !== s.room) seen.rooms.push(s.room);
    if (!s.mortal || !s.party[0] || s.party[0].blood !== 0) seen.mortalLapses += 1;
    if (s.fallen) {
      seen.fell += 1;
      await until(page, () => { window.nocturneProbe(); return window.nocturneState.fallen_ready; });
      await page.keyboard.press('Enter');
      await page.waitForTimeout(1500);
      continue;
    }
    if (s.card) {
      await page.waitForTimeout(pace === 'reading' ? 9000 : 1700);
      await page.keyboard.press('Enter');
      await page.waitForTimeout(400);
      continue;
    }
    if (s.talking) {
      if (!s.line || s.line === lastLine) { await page.waitForTimeout(150); continue; }
      lastLine = s.line;
      seen.lines.push(s.line);
      await page.waitForTimeout(pace === 'reading' ? readingTime(s.line) * 1000 : 350);
      const key = s.choices.length > 0 ? String((answers[s.line] || 0) + 1) : 'Enter';
      await page.keyboard.press(key);
      await page.waitForTimeout(150);
      continue;
    }
    lastLine = '';
    const foe = s.foes.find((at) => usable(at, s.view));
    if (foe) {
      await clickTowards(page, foe);
      await page.waitForTimeout(1200);
      continue;
    }
    const goal = nextGoal(s);
    if (goal) await clickTowards(page, goal);
    await page.waitForTimeout(goal ? 900 : 400);
  }
  throw new Error('the night did not reach the Fragua');
}

// Where Álvar walks on to: the next mark east of him, or the School's door once the street is quiet.
function nextGoal(s) {
  if (s.room === 'quarter_street' && s.cleared && s.people.SchoolDoor) return s.people.SchoolDoor;
  const x = s.pos ? s.pos[0] : -100;
  for (const name of WAYS[s.room] || []) {
    const mark = s.marks[name];
    if (!mark || !mark.at) continue;
    const last = name === WAYS[s.room][WAYS[s.room].length - 1];
    if (x < mark.x - 0.5 || (last && Math.hypot(x - mark.x, s.pos[1] - mark.z) > 1.5)) return mark.at;
  }
  return null;
}

// Where the engine keeps `user://save.json` in the browser.
const SAVE_KEY = '/userfs/godot/app_userdata/Nocturne of Ashes/save.json';

// The save's text as the browser holds it, or null when there is none.
const savedText = (page) => page.evaluate(async (key) => {
  const db = await new Promise((resolve, reject) => {
    const open = indexedDB.open('/userfs');
    open.onsuccess = () => resolve(open.result);
    open.onerror = () => reject(open.error);
  });
  if (!db.objectStoreNames.contains('FILE_DATA')) return null;
  const entry = await new Promise((resolve, reject) => {
    const get = db.transaction('FILE_DATA').objectStore('FILE_DATA').get(key);
    get.onsuccess = () => resolve(get.result);
    get.onerror = () => reject(get.error);
  });
  db.close();
  return entry && entry.contents ? new TextDecoder().decode(entry.contents) : null;
}, SAVE_KEY);

module.exports = { state, open, until, talkThrough, usable, clickTowards, use, fightAsThePlayer, playTheNight, savedText };
