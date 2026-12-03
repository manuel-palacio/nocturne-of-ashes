// e2e/cave.spec.js
// The descent below the first hall, played in the browser at a person's pace, with the real fights (no
// test aids: the enemies move, shoot and strike): from the foot of the stair (`at=flooded_gallery`) to
// the voice behind the last door. Each line is read at about 230 words a minute (or a third of a
// second, at a clicking pace); the fights are fought as `fightAsThePlayer` fights; between them Álvar
// walks on. The answers' Alma and flags at the door, the wall read, the wheels open, Elena's voice
// heard; each play's time is printed.
const fs = require('fs');
const { test, expect } = require('@playwright/test');
const { state, open, playTheDescent } = require('./helpers');

const SERGEANT = 'Well, friar? I cannot run, and I am too tired to beg.';
// Gonzalo's choice comes with his word on the letter: kept (said to have burned), or given.
const GONZALO = 'You gave him her letter without a word. He will remember that you did.';
const GONZALO_KEPT = 'You told him the letter burned. It is at your belt still; you touch it when you think. I said nothing.';

// The frames of the descent's moments (`build/shots/cave-play-<name>.png`), each taken once, as the
// line that opens it is shown, or as the moment comes: by the line in English, and in Spanish.
const FRAME_LINES = {
  'I came down this stair once, long ago. As far as the water, and no further.': '01-stair',
  'You crossed yourself when the bolts stopped. Does it still help?': '03b-faith',
  'A candle, burned down to its dish. The wax is still soft.': '04-candle',
  'Three hands on one wall. The middle line is Arabic, and old.': '05-wall',
  'Elena could.': '06-elena-could',
  'So it was you out there. I heard the crossbows stop.': '07-sergeant',
  [SERGEANT]: '08-sergeant-choice',
  'Enough to walk on, and he keeps his life. A physician\'s measure. Does it feel like mercy?': '09-sergeant-fed',
  'Leaving me to God? He has been slow to come down here.': '09-sergeant-left',
  'How long have you served him, Gonzalo?': '09b-served',
  'Far enough, friar. We found this door, and what is behind it is ours. Go back up.': '10-captain',
  'These were the sergeant\'s men. The ones who were going back for him.': '12-his-men',
  'Twice it has bitten. Wait. What did the wall say?': '14-order',
  'Two bars drawn. The third is plain iron. A hand can draw that one.': '15-opened',
  'Nothing bled.': '16c-bled',
  'Álvar. Before we came down, Malakor spoke to me alone.': '17-gonzalo',
  [GONZALO]: '18-gonzalo-choice',
  [GONZALO_KEPT]: '18-gonzalo-choice',
  '...quinque, sex, septem, octo...': '19-voice',
  'Who is there?': '19b-who',
  '...Álvar?': '20-elena',
  'Bajé por esta escalera una vez, hace mucho. Hasta el agua y ni un paso más.': '01-stair',
  'Tres manos en un mismo muro. La línea de en medio está en árabe, y es antigua.': '05-wall',
  '¿Y bien, fraile? No puedo correr y estoy demasiado cansado para suplicar.': '08-sergeant-choice',
  'Hasta aquí, fraile. Esta puerta la hemos encontrado nosotros, y lo que haya detrás es nuestro. Vuelve por donde has venido.': '10-captain',
  'Ya ha mordido dos veces. Espera. ¿Qué decía el muro?': '14-order',
  'Le diste la carta de ella sin decir palabra. Él no olvidará que lo hiciste.': '18-gonzalo-choice',
  'Te has santiguado cuando han parado los virotes. ¿Todavía te sirve?': '03b-faith',
  'Una vela, consumida hasta la palmatoria. La cera aún está blanda.': '04-candle',
  'Así que erais vosotros, ahí fuera. He oído callar las ballestas.': '07-sergeant',
  'Ya estás saciado, y sus hombres volverán a un candil apagado. ¿Ha sido el hambre, fraile, o la oscuridad?': '09-sergeant-drained',
  '¿Cuánto tiempo llevas sirviéndole, Gonzalo?': '09b-served',
  'Estos eran los hombres del sargento. Los que iban a volver a buscarlo.': '12-his-men',
  'Dos barras descorridas. La tercera es hierro sin más. Esa la descorre cualquier mano.': '15-opened',
  'No ha sangrado nada.': '16c-bled',
  'Álvar. Antes de bajar, Malakor habló conmigo a solas.': '17-gonzalo',
  '¿Quién anda ahí?': '19b-who',
  '¿...Álvar?': '20-elena',
};

// Takes the frame of each moment once, in Chromium, its name after `prefix`.
function framer(page, prefix = '') {
  const taken = new Set();
  fs.mkdirSync('build/shots', { recursive: true });
  const take = async (name) => {
    if (taken.has(name)) return;
    taken.add(name);
    await page.waitForTimeout(400);
    await page.screenshot({ path: `build/shots/cave-play-${prefix}${name}.png` });
  };
  return async (s) => {
    if (s.talking && FRAME_LINES[s.line]) await take(FRAME_LINES[s.line]);
    if (s.talking) return;
    const lock = (s.wheels || {}).hall_of_locks_wheels;
    if (s.room === 'flooded_gallery' && s.foes.length > 0 && s.pos[0] > -6) await take('02-archers');
    if (s.room === 'flooded_gallery' && s.bolts > 0) await take('03-bolt');
    if (s.room === 'hall_of_locks' && s.foes.length > 0 && !s.flags.includes('hall_of_locks_wardens_woken')) await take('11-doorway');
    if (lock && lock.turned.length > 0 && !lock.open) await take('13-wheel');
    // The pointer over a wheel names it (EN "wheel", ES "rueda").
    if (lock && !lock.open && /wheel|rueda/i.test(s.hover || '')) await take('13b-pointer');
    if (s.room === 'hall_of_locks' && (s.foe_details || []).some((f) => f.winding)) await take('16b-windup');
    if (s.room === 'hall_of_locks' && s.foes.length > 0 && s.flags.includes('hall_of_locks_wardens_woken')) await take('16-wardens');
    if (s.flags.includes('last_door_heard')) await take('21-door');
  };
}

test('the descent from the stair to the last door, at a reading pace', async ({ page }) => {
  test.setTimeout(1500000);
  const errors = await open(page, 'probe=1&fresh=1&wade=1&at=flooded_gallery');
  const frames = test.info().project.name === 'chromium' ? framer(page) : null;
  const begun = Date.now();
  const seen = await playTheDescent(page, 'reading', { [SERGEANT]: 0, [GONZALO]: 0 }, [], frames);
  if (frames) await frames(await state(page));
  const minutes = (Date.now() - begun) / 60000;
  console.log(`[${test.info().project.name}] the descent at a reading pace: ${minutes.toFixed(1)} min, ${seen.lines.length} lines, falls ${seen.fell}`);
  const s = await state(page);
  expect(s.room).toBe('hall_of_locks');
  expect(s.closing).toBe(false);
  expect(seen.rooms).toEqual(['flooded_gallery', 'hall_of_locks']);
  expect(s.conscience).toBe(7);
  expect(s.flags).toEqual(expect.arrayContaining(['cave_wall_read', 'sergeant_fed', 'gonzalo_told_to_choose',
    'hall_of_locks_wheels_open', 'last_door_heard']));
  expect(seen.lines).toContain('Elena could.');
  expect(seen.lines).toContain('...Álvar?');
  await page.screenshot({ path: `build/e2e/cave-door-${test.info().project.name}.png` });
  expect(errors).toEqual([]);
});

test('the descent at a clicking pace, the sergeant left, two wrong orders at the wheels', async ({ page }) => {
  test.skip(test.info().project.name !== 'chromium', 'timed once, in Chromium');
  test.setTimeout(1500000);
  const errors = await open(page, 'probe=1&fresh=1&wade=1&at=flooded_gallery');
  const begun = Date.now();
  const frames = framer(page, 'click-');
  const seen = await playTheDescent(page, 'clicking', { [SERGEANT]: 2, [GONZALO]: 1 }, [['moor'], ['castile']], frames);
  const minutes = (Date.now() - begun) / 60000;
  console.log(`[${test.info().project.name}] the descent at a clicking pace: ${minutes.toFixed(1)} min, falls ${seen.fell}`);
  const s = await state(page);
  expect(s.closing).toBe(false);
  expect(s.conscience).toBe(8);
  expect(s.flags).toEqual(expect.arrayContaining(['sergeant_left', 'zahra_said_the_order', 'last_door_heard']));
  expect(s.flags).not.toContain('gonzalo_told_to_choose');
  expect(s.wheels.hall_of_locks_wheels.wrong).toBe(2);
  expect(seen.lines).toContain('The cross, the star, the castle: the kings in the order they held the city.');
  expect(errors).toEqual([]);
});

test('the descent in Spanish, at a clicking pace, the sergeant drained', async ({ page }) => {
  test.skip(test.info().project.name !== 'chromium', 'once, in Chromium');
  test.setTimeout(1500000);
  const errors = await open(page, 'probe=1&fresh=1&wade=1&at=flooded_gallery&lang=es');
  const frames = framer(page, 'es-');
  const seen = await playTheDescent(page, 'clicking', { '¿Y bien, fraile? No puedo correr y estoy demasiado cansado para suplicar.': 1 },
    [['moor'], ['castile']], frames);
  await frames(await state(page));
  const s = await state(page);
  expect(s.closing).toBe(false);
  expect(s.flags).toEqual(expect.arrayContaining(['sergeant_drained', 'gonzalo_told_to_choose', 'last_door_heard']));
  expect(seen.lines).toContain('Elena sí sabría.');
  expect(seen.lines).toContain('¿...Álvar?');
  expect(errors).toEqual([]);
});
