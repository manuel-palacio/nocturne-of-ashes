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

// The descent below the first hall, as a person plays it, from the gallery to the voice behind the
// last door (after which the door opens from within and the story goes on into the first lock), at `pace` ('reading' or 'clicking'), taking `answers` (by the line before the choice: the
// first unless named) and turning the wheels in each order of `wrongOrders` (wheel ids, to its first
// wrong wheel) before the kings' order. A fight is fought as `fightAsThePlayer` fights, a round at a
// time; between fights Álvar walks on: along the gallery to its east end and the way on, into the hall
// past its middle, to each wheel, and to the last door. `each(state)` is awaited each round. Returns what
// it saw.
const KINGS = ['goth', 'moor', 'castile'];
const WHEEL_NODE = { goth: 'Wheel_Goth', moor: 'Wheel_Moor', castile: 'Wheel_Castile' };

async function playTheDescent(page, pace, answers = {}, wrongOrders = [], each = null) {
  const seen = { lines: [], rooms: [], fell: 0, choices: [], wheelLog: [] };
  const orders = wrongOrders.map((order) => order.slice());
  let turning = null;
  let wrongBefore = 0;
  let lastLine = '';
  let lastPos = null;
  let stuck = 0;
  let talkingBefore = false;
  // What happened when, in seconds since the descent began, printed as it comes: where a run that
  // times out spent its time.
  const begun = Date.now();
  let logged = Date.now();
  const log = (what) => { logged = Date.now(); console.log(`[descent ${((Date.now() - begun) / 1000).toFixed(0)} s] ${what}`); };
  for (let round = 0; round < 3000; round++) {
    const s = await state(page);
    // A minute with nothing new: say where things stand, so a run that times out shows what held it.
    if (Date.now() - logged > 60000) {
      log(`nothing new for a minute: in ${s.room}, Álvar at ${((s.party[0] || {}).pos || []).map((v) => v.toFixed(1))}, `
        + `selected ${s.selected} (${(s.party[s.selected] || {}).name}), enemies ${s.enemies}, `
        + `foes on screen ${s.foes.length}, cleared ${s.cleared}, talking ${s.talking}, card ${s.card}, `
        + `party ${s.party.map((m) => `${m.name} ${m.health}${m.fury ? ' fury' : ''}`).join(', ')}, flags ${s.flags.filter((f) => !f.includes('fallen')).slice(-4).join(' ')}`);
    }
    if (each) await each(s);
    if (s.flags.includes('last_door_heard')) { log('the voice behind the last door'); return seen; }
    if (seen.rooms[seen.rooms.length - 1] !== s.room) { seen.rooms.push(s.room); log(`in ${s.room}`); }
    if (s.fallen) {
      log(`Álvar fell in ${s.room}`);
      seen.fell += 1;
      await until(page, () => { window.nocturneProbe(); return window.nocturneState.fallen_ready; });
      await page.keyboard.press('Enter');
      await page.waitForTimeout(1500);
      continue;
    }
    if (s.talking) {
      if (!s.line || s.line === lastLine) { await page.waitForTimeout(150); continue; }
      if (!talkingBefore) log(`a conversation: ${s.speaker_name}: ${s.line}`);
      talkingBefore = true;
      lastLine = s.line;
      seen.lines.push(s.line);
      await page.waitForTimeout(pace === 'reading' ? readingTime(s.line) * 1000 : 350);
      if (s.choices.length > 0) seen.choices.push(s.line);
      const key = s.choices.length > 0 ? String((answers[s.line] || 0) + 1) : 'Enter';
      await page.keyboard.press(key);
      await page.waitForTimeout(150);
      continue;
    }
    talkingBefore = false;
    lastLine = '';
    const alvar = s.party[0];
    const foe = s.foes.find((at) => usable(at, s.view));
    if (foe && alvar) {
      if (s.selected === 0 && !alvar.fury && alvar.blood >= 30 && !alvar.effects.includes('iron_sinew')) {
        await page.keyboard.press('1');
      }
      const meal = alvar.blood < 100 ? s.marked.find((at) => usable(at, s.view)) : undefined;
      await clickTowards(page, meal || foe);
      await page.waitForTimeout(1200);
      continue;
    }
    // Walking on is Álvar's: a click on a companion selects that one, and the clicks after it would walk
    // whoever is selected. Álvar is selected again first (Tab), as a player does who sees the wrong ring.
    if (s.selected !== 0 && s.party.length > 1) {
      log(`selected ${s.selected} (${(s.party[s.selected] || {}).name}), not Álvar: Tab`);
      await page.keyboard.press('Tab');
      await page.waitForTimeout(250);
      continue;
    }
    const leader = (s.party[0] || {}).pos || s.pos;
    const lock = (s.wheels || {}).hall_of_locks_wheels;
    if (lock && !lock.open && s.room === 'hall_of_locks' && leader[1] < 1.5) {
      if (!turning) {
        turning = orders.length > 0 ? { wheels: orders.shift(), wrong: true } : { wheels: KINGS.slice(), wrong: false };
        wrongBefore = lock.wrong;
      }
      // A wrong order ends at its bite; the kings' order goes on from what is turned.
      if (turning.wrong && lock.wrong > wrongBefore) { turning = null; continue; }
      while (turning.wheels.length > 0 && lock.turned.includes(turning.wheels[0])) turning.wheels.shift();
      if (turning.wheels.length === 0) { turning = null; continue; }
      await turnWheel(page, turning.wheels[0], seen);
      continue;
    }
    let goal = descentGoal(s, leader);
    // A click that sent him nowhere (it fell on something that cannot be used, as a turned wheel in the
    // way): the next goes round it, to one side, as a person clicks again beside it. Álvar's own place,
    // whoever is selected.
    const stood = lastPos && Math.hypot(leader[0] - lastPos[0], leader[1] - lastPos[1]) < 0.05;
    stuck = goal && stood ? stuck + 1 : 0;
    lastPos = leader;
    if (goal && stuck >= 2) {
      // A shorter step, a little to one side, short of whatever took the click.
      const cx = s.view[0] / 2, cy = s.view[1] / 2;
      const k = 100 / Math.max(Math.hypot(goal[0] - cx, goal[1] - cy), 1);
      goal = [cx + (goal[0] - cx) * k + (stuck % 2 === 0 ? 60 : -60), cy + (goal[1] - cy) * k];
    }
    if (goal) await clickTowards(page, goal);
    await page.waitForTimeout(goal ? 900 : 400);
  }
  throw new Error('the descent did not reach the last door');
}

// What the pointer's label says over each wheel, in English and Spanish ("Turn the Goths' wheel").
const WHEEL_LABEL = { goth: /goth|godos/i, moor: /moor|moros/i, castile: /castile|castilla/i };

// The lock's state as a short key: what is turned and how many wrong tries.
const lockKey = (s) => {
  const lock = (s.wheels || {}).hall_of_locks_wheels || { turned: [], wrong: 0 };
  return `${lock.turned.join(',')}|${lock.wrong}|${lock.open}`;
};

// Clicks the wheel `id` once, as a person does who looks before clicking: first waits until the
// view is still (the wheel's screen point steady) and Álvar has stopped, the last click's walk and
// turn done; reads the state again, puts the pointer on the wheel and clicks only when its label names
// that wheel (Zahra or Gonzalo standing in front, the pointer names them; it waits a moment and tries
// again on the next round). Then waits for the click's result to land: the lock's turned or wrong
// count changed, or Álvar stopped. Each click and what it turned is logged with the time.
async function turnWheel(page, id, seen) {
  const box = await page.locator('canvas').boundingBox();
  let s = await state(page);
  let at = s.people[WHEEL_NODE[id]];
  for (let i = 0; i < 20; i++) {
    await page.waitForTimeout(200);
    const again = await state(page);
    const next = again.people[WHEEL_NODE[id]];
    const still = at && next && Math.hypot(next[0] - at[0], next[1] - at[1]) < 2;
    const stopped = s.pos && again.pos && Math.hypot(again.pos[0] - s.pos[0], again.pos[1] - s.pos[1]) < 0.02;
    s = again;
    at = next;
    if (still && stopped) break;
  }
  if (s.talking || !at) { await page.waitForTimeout(300); return; }
  if (!usable(at, s.view)) { await clickTowards(page, at); await page.waitForTimeout(900); return; }
  // The pointer on the wheel, at a few points of it, until its label names that wheel.
  let aim = null;
  let hover = '';
  for (const [dx, dy] of [[0, 0], [0, -15], [0, -30], [-15, -10], [15, -10]]) {
    await page.mouse.move(box.x + at[0] + dx, box.y + at[1] + dy);
    await page.waitForTimeout(150);
    hover = (await state(page)).hover || '';
    if (WHEEL_LABEL[id].test(hover)) { aim = [at[0] + dx, at[1] + dy]; break; }
  }
  if (!aim) {
    seen.wheelLog.push(`${(Date.now() / 1000).toFixed(1)} ${id}: the pointer says "${hover}", not clicked`);
    console.log(`[wheel] ${seen.wheelLog[seen.wheelLog.length - 1]}`);
    // Someone stands in front of it: a step on bare ground below it, toward the camera, and look again.
    for (const dy of [70, 100, 130]) {
      await page.mouse.move(box.x + at[0], box.y + at[1] + dy);
      await page.waitForTimeout(150);
      if (!((await state(page)).hover || '')) { await page.mouse.click(box.x + at[0], box.y + at[1] + dy); break; }
    }
    await page.waitForTimeout(900);
    return;
  }
  const before = lockKey(s);
  await page.mouse.click(box.x + aim[0], box.y + aim[1]);
  const clicked = Date.now();
  let after = before;
  let last = s.pos;
  for (let i = 0; i < 40; i++) {
    await page.waitForTimeout(250);
    const now = await state(page);
    after = lockKey(now);
    if (after !== before || now.talking) break;
    const moved = last && now.pos ? Math.hypot(now.pos[0] - last[0], now.pos[1] - last[1]) : 1;
    last = now.pos;
    if (i > 2 && moved < 0.01) break;
  }
  seen.wheelLog.push(`${(clicked / 1000).toFixed(1)} ${id}: clicked; lock ${before} -> ${after} after ${((Date.now() - clicked) / 1000).toFixed(1)} s`);
  console.log(`[wheel] ${seen.wheelLog[seen.wheelLog.length - 1]}`);
}

// Where Álvar walks on to below the first hall, out of a fight.
function descentGoal(s, leader = s.pos) {
  if (s.room === 'flooded_gallery') {
    if (!s.flags.includes('sergeant_answered')) return (s.marks.Mark_Candle || {}).at;
    return s.people.OnDoor;
  }
  if (s.room === 'hall_of_locks') {
    if (leader[1] > 1.5) return (s.marks.Mark_Wheels || {}).at;
    return s.people.LastDoor;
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

// The last lock as a person plays it, from wherever the story stands (the hall at the last door, or
// the first lock) to the closing screen, at `pace` ('reading' or 'clicking'): each line read (or
// gone on from) with Enter, a card closed once it answers, a fall answered with Enter once its prompt
// does. Doña Sancha's fight is fought a round of 1.2 s at a time, looked at every 0.3 s, as a person
// who answers her: Álvar kept selected (Tab, as a player does who sees the wrong ring); her wound-up
// blow at him stepped out of half a second after it is seen (a click on the ground away from her, from
// the middle of the view, where the camera holds him); Iron Sinew while he can pay for it; a marked
// foe clicked, to feed, while his Blood is short; else one of her men, else her. `each(state)` is
// awaited every look. Returns what it saw.
async function playTheLastLock(page, pace, each = null) {
  const seen = { lines: [], rooms: [], fell: 0, cards: [], won: null, wonAt: null, foesAtStart: 0 };
  let lastLine = '';
  let windSeen = 0;
  let nextAct = 0;
  let card = '';
  for (let round = 0; round < 6000; round++) {
    const s = await state(page);
    if (each) await each(s);
    if (s.end) return seen;
    if (seen.rooms[seen.rooms.length - 1] !== s.room && s.room) seen.rooms.push(s.room);
    if (s.won && seen.won === null) { seen.won = s.foe_details.some((f) => f.kind === 'doña sancha') ? 'clock' : 'centre'; }
    if (s.fallen) {
      seen.fell += 1;
      await until(page, () => { window.nocturneProbe(); return window.nocturneState.fallen_ready; }, null, 30000);
      await page.keyboard.press('Enter');
      await page.waitForTimeout(1500);
      continue;
    }
    if (s.card) {
      if (card !== s.card_text) { card = s.card_text; seen.cards.push(s.card_text); }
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
      await page.keyboard.press('Enter');
      await page.waitForTimeout(150);
      continue;
    }
    lastLine = '';
    const live = s.room === 'first_lock' && s.clock >= 0 && !s.won && s.foes.length > 0;
    if (!live) { await page.waitForTimeout(300); continue; }
    if (s.selected !== 0 && s.party.length > 1) {
      await page.keyboard.press('Tab');
      await page.waitForTimeout(250);
      continue;
    }
    const now = Date.now();
    const her = s.foe_details.find((f) => f.kind === 'doña sancha');
    if (her && her.winding && her.target === 0) {
      if (windSeen === 0) windSeen = now;
      if (windSeen > 0 && now - windSeen >= 500) {
        windSeen = -1;
        const cx = s.view[0] / 2, cy = s.view[1] / 2;
        const dx = cx - her.at[0], dy = cy - her.at[1];
        const k = 150 / Math.max(Math.hypot(dx, dy), 1);
        await clickTowards(page, [cx + dx * k, cy + dy * k]);
        nextAct = now + 800;
      }
    } else {
      windSeen = 0;
    }
    if (now < nextAct) { await page.waitForTimeout(300); continue; }
    nextAct = now + 1200;
    const alvar = s.party[0];
    if (!alvar.fury && alvar.blood >= 30 && !alvar.effects.includes('iron_sinew')) {
      await page.keyboard.press('1');
    }
    const reach = (f) => usable(f.at, s.view);
    const meal = alvar.blood < 100 ? s.foe_details.find((f) => f.marked && reach(f)) : undefined;
    const man = s.foe_details.find((f) => f.kind !== 'doña sancha' && !f.stunned && reach(f));
    const foe = meal || man || s.foe_details.find(reach) || s.foe_details[0];
    if (foe) await clickTowards(page, foe.at);
    await page.waitForTimeout(300);
  }
  throw new Error('the last lock did not reach the closing screen');
}

// Writes `text` as the game's save in the browser's storage (the page must have written a save already,
// so the entry is there), as a player's own save would be found on the next visit.
const writeSave = (page, text) => page.evaluate(async ({ key, text }) => {
  const db = await new Promise((resolve, reject) => {
    const open = indexedDB.open('/userfs');
    open.onsuccess = () => resolve(open.result);
    open.onerror = () => reject(open.error);
  });
  await new Promise((resolve, reject) => {
    const tx = db.transaction('FILE_DATA', 'readwrite');
    const store = tx.objectStore('FILE_DATA');
    const get = store.get(key);
    get.onsuccess = () => {
      const entry = get.result;
      entry.contents = new TextEncoder().encode(text);
      entry.timestamp = new Date();
      store.put(entry, key);
    };
    tx.oncomplete = resolve;
    tx.onerror = () => reject(tx.error);
  });
  db.close();
}, { key: SAVE_KEY, text });

module.exports = { state, open, until, talkThrough, usable, clickTowards, use, fightAsThePlayer, playTheNight, playTheDescent,
  playTheLastLock, savedText, writeSave, readingTime };
