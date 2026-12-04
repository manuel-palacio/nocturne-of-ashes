# tests/story/test_fight_balance.gd
extends GutTest
## The vault's fight needs the Blood, the steel and the Rites: scripted people (`VaultFight`), clicking
## once a second, play the story's vault over varied runs. Each row plays `RUNS` fights (row B
## `PLAYER_RUNS`; the environment's `FIGHT_RUNS` overrides both, `FIGHT_SEED` moves the first seed from
## 1000), prints its line, and asserts its bar scaled to the runs played. A row is replayed once
## before failing: under load a run can drift; a regression fails both. A row that misses a bar is
## played again from a fresh game with the same seeds, both plays' lines are printed, and the test
## holds the second play to the same bars (`_row()`).
##
## Bars and measurements. The design targets are fixed; each bar is one win looser than the worse of two
## measured 10-run passes (a ceiling one looser than the higher), and never looser than the target's
## limit. Measured with the numbers of fix round 4, the file's own row order, seeds 1000-1009 / 1010-1019;
## rows A-G played again at ten runs, seeds 1000-1009, once the guard tired in its arm as well
## (milestone 5c): every line as before, to the run.
##
##   row  bar (of 10)                      measured            limit
##   A    clears <= 1                      0 / 0               <= 4
##   B    clears >= 6                      7 / 8               >= 6
##        median end health <= 90 of 120   80 / 73             <= 90
##        median won time 35-75 s          39.0 / 40.0 s       35-75 s
##        a companion fallen in >= 2 runs  3 / 2               >= 2 (**)
##   C    clears <= 6; B - C >= 4 of 20    4 / 5; 15 - 9 = 6   <= 6; >= 4
##   D    falls >= 9                       10 / 10             >= 7
##   E    clears >= 8                      10 / 9              >= 4
##   F    clears >= 5                      10 / 6              >= 4 (*)
##   G    reaches the Fragua >= 8, turned  10 / 9              >= 7
##   H    clears >= 9                      10 / 10 (*3)        >= 8
##   I    clears >= 9                      10 / 10 (*3)        >= 6
##
## (*) F's limit is 4: by the owner's ruling the drained start is equal to the spared one within noise
## while Blood is plentiful (a feed gives 80); a review measured 15 of 20 against 13 of 20.
##
## (*3) Rows H and I play at the tiring floor, `Main.TIRING_FLOOR`; measured at 0.4. Row I, the spam
## clicker with every member at 0 Blood, is the floor under "nobody gets stuck" for the weakest start
## (the owner's limit 6 of 10). A tired guard is weaker in its blow by the same share as in its health,
## and the floor is the highest, in steps of 0.05 from 0.6, at which H and I both cleared at least 9 of
## 10 in both passes. Ten runs, seeds 1000-1009 / 1010-1019, H then I: 0.6, 10 / 10 and 4 / 4;
## 0.55, 10 / 10 and 3 / 4; 0.5, 10 / 10 and 3 / 7; 0.45, 10 / 10 and 7 / 9; 0.4, 10 / 10 and 10 / 10
## (won in 31.6 / 31.0 s and 30.0 / 29.3 s). Before, when the guard lost health alone, row I needed a
## floor of 0.15 (0 of 10 at 0.5, 2 at 0.3, 3 at 0.2, 8 at 0.17). With a step of 0.2 the floor is
## reached at the fourth fall.
##
## (**) B's fallen-companion limit is 2 runs in 10, by the controller's ruling: wins still cost something,
## as Álvar ends at 73-80 of 120.
##
## Not bars, measured: the dry start's won fights take 43.7 / 42.0 s against the player's 39.0 / 40.0 s;
## no Fury in any row. Row run-to-run spread is about two wins in ten. At the suite's five runs per row the
## rounding up of `_at_least` makes rows D, E, H and I stricter than their ten-run rate (9 of 10 becomes
## 5 of 5; 8 of 10, 4 of 5): after a retune, re-measure at ten runs before trusting a failure there.

## Fights per row in the suite; the full table is played with FIGHT_RUNS=10.
const RUNS: int = 5
## Row B, the player whom rows C and E are held against, plays the full ten in the suite: its wins hang
## near its bar, and five seeds are too few to tell 8 of 10 from 6.
const PLAYER_RUNS: int = 10
## The longest a scripted fight may take, in seconds of game time.
const LIMIT: float = 180.0

## Rows already played in this run of the file, by label: row C is held against row B. A member, not a
## static: GUT runs every test of the file on one instance, and a static left the instance orphaned.
var _played: Dictionary = {}
## The last lock's fight starts played so far, by state (`_lock_start()`).
var _lock_starts: Dictionary = {}

var main: Main


func after_each() -> void:
	VaultFight.slow_down()
	Story.finish(main)
	# Nodes the game took out of the tree to free at the frame's end (a night stops as the gate's
	# conversation opens) are freed before GUT counts orphans: hold the game still, let the frame end.
	if is_instance_valid(main):
		main.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_process_frames(2)


## The first seed: 1000, or the environment's `FIGHT_SEED` (a second pass plays 1010 on).
func _seed_base() -> int:
	var asked: String = OS.get_environment("FIGHT_SEED")
	return int(asked) if asked.is_valid_int() else 1000


func _runs(fallback: int = RUNS) -> int:
	var asked: String = OS.get_environment("FIGHT_RUNS")
	return int(asked) if asked.is_valid_int() and int(asked) > 0 else fallback


## Plays one fight from `start` as `kind`, seeded with `seed_value`; with `tired`, after as many falls
## as bring the guard to the tiring floor.
func _fight(start: VaultFight.Start, kind: VaultFight.Kind, seed_value: int, tired: bool) -> Dictionary:
	if is_instance_valid(main):
		Story.finish(main)
		main.queue_free()
		await wait_physics_frames(2)
	seed(seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	main = Story.boot(self, VaultFight.state_for(start))
	await wait_physics_frames(3)
	if tired:
		while main.guard_strength() > Main.TIRING_FLOOR:
			main.player.take_hit(Arena.LETHAL)
			await wait_physics_frames(1)
			main.reload_checkpoint()
			await wait_physics_frames(3)
	await VaultFight.settle(self, main)
	VaultFight.jitter(main, rng)
	VaultFight.speed_up()
	var script := VaultFight.new(main, kind)
	var result: Dictionary = await script.play(self, LIMIT)
	VaultFight.slow_down()
	return result


## Plays a row (or returns it, played before in this run) and prints its table line. `misses` gives
## the row's bars it misses, as messages (none when it holds them): a row that misses any is played
## once more from a fresh game, both plays printed, and the second play is the row's.
func _row(label: String, start: VaultFight.Start, kind: VaultFight.Kind, misses: Callable,
		tired: bool = false, runs_in_suite: int = RUNS) -> Array[Dictionary]:
	if _played.has(label):
		return _played[label]
	var runs: Array[Dictionary] = await _play_row(start, kind, tired, runs_in_suite)
	gut.p(_table_line(label, runs))
	var missed: Array[String] = misses.call(runs)
	if not missed.is_empty():
		gut.p("BALANCE | %s | first play missed: %s | replaying once" % [label, "; ".join(missed)])
		runs = await _play_row(start, kind, tired, runs_in_suite)
		gut.p(_table_line(label + " (replay)", runs))
		missed = misses.call(runs)
		gut.p("BALANCE | %s | replay %s" % [label, "missed: " + "; ".join(missed) if not missed.is_empty() else "held every bar"])
	_played[label] = runs
	return runs


func _play_row(start: VaultFight.Start, kind: VaultFight.Kind, tired: bool, runs_in_suite: int) -> Array[Dictionary]:
	var runs: Array[Dictionary] = []
	for run: int in _runs(runs_in_suite):
		runs.append(await _fight(start, kind, _seed_base() + run, tired))
	return runs


## Each message of `checks`, pairs of [holds, message], whose check does not hold.
static func _failed(checks: Array) -> Array[String]:
	var failed: Array[String] = []
	for check: Array in checks:
		if not check[0]:
			failed.append(check[1])
	return failed


static func _count(runs: Array[Dictionary], outcome: String) -> int:
	return runs.filter(func(r: Dictionary) -> bool: return r.outcome == outcome).size()


static func _median(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var sorted: Array = values.duplicate()
	sorted.sort()
	var mid: int = sorted.size() / 2
	return sorted[mid] if sorted.size() % 2 == 1 else (sorted[mid - 1] + sorted[mid]) / 2.0


static func _pick(runs: Array[Dictionary], key: String) -> Array:
	return runs.map(func(r: Dictionary) -> Variant: return r[key])


static func _table_line(label: String, runs: Array[Dictionary]) -> String:
	var won: Array = _pick(runs.filter(func(r: Dictionary) -> bool: return r.outcome == "cleared"), "time")
	return ("BALANCE | %s | runs %d | cleared %d | fall %d | left %d | timeout %d | median time %.1f s (won %.1f)"
			+ " | Alvar health %.0f, Blood %.0f | companions fallen in %d runs | feeds %.1f | Rites %.1f"
			+ " (companions %.1f) | Furies %d in %d runs | %s") % [
		label, runs.size(), _count(runs, "cleared"), _count(runs, "fall"), _count(runs, "left"),
		_count(runs, "timeout"), _median(_pick(runs, "time")), _median(won),
		_median(_pick(runs, "health")), _median(_pick(runs, "blood")),
		runs.filter(func(r: Dictionary) -> bool: return r.companions_fallen > 0).size(),
		_median(_pick(runs, "feeds")), _median(_pick(runs, "rites")), _median(_pick(runs, "companion_rites")),
		_pick(runs, "furies").reduce(func(a: int, b: int) -> int: return a + b, 0),
		runs.filter(func(r: Dictionary) -> bool: return r.furies > 0).size(),
		" ".join(runs.map(func(r: Dictionary) -> String: return "%s%.0f" % [r.outcome.left(1), r.time])),
	]


## At least `share` of `runs`, rounded up: "8 of 10" scaled to the runs played.
static func _at_least(share: float, runs: int) -> int:
	return ceili(share * runs - 0.0001)


## At most `share` of `runs`, rounded down.
static func _at_most(share: float, runs: int) -> int:
	return floori(share * runs + 0.0001)


static func _won_time(runs: Array[Dictionary]) -> float:
	return _median(_pick(runs.filter(func(r: Dictionary) -> bool: return r.outcome == "cleared"), "time"))


# --- The rows' bars, each the messages of those a play misses ---

static func _a_misses(runs: Array[Dictionary]) -> Array[String]:
	return _failed([
		[_count(runs, "timeout") == 0, "no fight stalls"],
		[_count(runs, "cleared") <= _at_most(0.1, runs.size()), "the spam clicker clears at most 1 of 10"],
	])


static func _b_misses(runs: Array[Dictionary]) -> Array[String]:
	var won_time: float = _won_time(runs)
	var lost: int = runs.filter(func(r: Dictionary) -> bool: return r.companions_fallen > 0).size()
	return _failed([
		[_count(runs, "cleared") >= _at_least(0.6, runs.size()), "the player clears 6 of 10"],
		[won_time >= 35.0 and won_time <= 75.0, "a won fight takes 35-75 s (%.1f)" % won_time],
		[_median(_pick(runs, "health")) <= 0.75 * 120,
				"Álvar ends with at most three quarters of his health (%.0f)" % _median(_pick(runs, "health"))],
		[lost >= _at_least(0.2, runs.size()), "a companion falls in 2 of 10"],
	])


## Row C's bars, held against `player`, row B as played.
static func _c_misses(runs: Array[Dictionary], player: Array[Dictionary]) -> Array[String]:
	var share: float = float(_count(runs, "cleared")) / runs.size()
	return _failed([
		[_count(runs, "cleared") <= _at_most(0.6, runs.size()), "without the Rites he clears at most 6 of 10"],
		[float(_count(player, "cleared")) / player.size() - share >= 0.2 - 0.0001, "the Rites are worth 4 wins in 20"],
	])


static func _d_misses(runs: Array[Dictionary]) -> Array[String]:
	return _failed([[_count(runs, "fall") >= _at_least(0.9, runs.size()), "without feeding he falls 9 of 10"]])


static func _e_misses(runs: Array[Dictionary]) -> Array[String]:
	return _failed([[_count(runs, "cleared") >= _at_least(0.8, runs.size()), "with no Blood he clears 8 of 10"]])


static func _f_misses(runs: Array[Dictionary]) -> Array[String]:
	return _failed([[_count(runs, "cleared") >= _at_least(0.5, runs.size()), "after draining he clears 5 of 10"]])


static func _g_misses(runs: Array[Dictionary]) -> Array[String]:
	var turned: Array[Dictionary] = runs.filter(func(r: Dictionary) -> bool: return r.turned)
	return _failed([
		[turned.size() > 0, "he turned at least once"],
		[_count(turned, "left") >= _at_least(0.8, turned.size()), "once he turns, he reaches the Fragua 8 of 10"],
	])


static func _h_misses(runs: Array[Dictionary]) -> Array[String]:
	return _failed([[_count(runs, "cleared") >= _at_least(0.9, runs.size()), "at the floor the spam clicker clears 9 of 10"]])


static func _i_misses(runs: Array[Dictionary]) -> Array[String]:
	return _failed([[_count(runs, "cleared") >= _at_least(0.9, runs.size()),
			"at the floor the dry spam clicker clears 9 of 10"]])


# --- The rows ---

func _player_row() -> Array[Dictionary]:
	return await _row("B spared, player", VaultFight.Start.SPARED, VaultFight.Kind.PLAYER, _b_misses, false, PLAYER_RUNS)


func test_a_spam_clicker_rarely_wins() -> void:
	var runs: Array[Dictionary] = await _row("A spared, spam clicker", VaultFight.Start.SPARED, VaultFight.Kind.SPAM, _a_misses)
	assert_eq(_a_misses(runs), [] as Array[String])


func test_the_player_wins_hurt() -> void:
	var runs: Array[Dictionary] = await _player_row()
	assert_eq(_b_misses(runs), [] as Array[String])


func test_without_the_rites_the_player_mostly_loses() -> void:
	var player: Array[Dictionary] = await _player_row()
	var misses := func(runs: Array[Dictionary]) -> Array[String]: return _c_misses(runs, player)
	var runs: Array[Dictionary] = await _row("C spared, no Rites", VaultFight.Start.SPARED, VaultFight.Kind.NO_RITES, misses)
	assert_eq(_c_misses(runs, player), [] as Array[String])


func test_without_feeding_the_player_falls() -> void:
	var runs: Array[Dictionary] = await _row("D spared, never feeds", VaultFight.Start.SPARED, VaultFight.Kind.NO_FEED, _d_misses)
	assert_eq(_d_misses(runs), [] as Array[String])


func test_with_no_blood_the_player_feeds_his_way_out() -> void:
	var player: Array[Dictionary] = await _player_row()
	var runs: Array[Dictionary] = await _row("E dry, player", VaultFight.Start.DRY, VaultFight.Kind.PLAYER, _e_misses)
	assert_eq(_e_misses(runs), [] as Array[String])
	gut.p("BALANCE | dry won fights %.1f s against the player's %.1f s" % [_won_time(runs), _won_time(player)])


func test_a_player_who_drained_the_captive_clears() -> void:
	var runs: Array[Dictionary] = await _row("F drained, player", VaultFight.Start.DRAINED, VaultFight.Kind.PLAYER, _f_misses)
	assert_eq(_f_misses(runs), [] as Array[String])


func test_a_coward_reaches_the_fragua() -> void:
	var runs: Array[Dictionary] = await _row("G spared, coward", VaultFight.Start.SPARED, VaultFight.Kind.COWARD, _g_misses)
	var turned: Array[Dictionary] = runs.filter(func(r: Dictionary) -> bool: return r.turned)
	gut.p("BALANCE | coward turned in %d of %d" % [turned.size(), runs.size()])
	assert_eq(_g_misses(runs), [] as Array[String])


func test_at_the_tiring_floor_even_the_spam_clicker_wins() -> void:
	var runs: Array[Dictionary] = await _row("H spam clicker, guard at the floor", VaultFight.Start.SPARED,
			VaultFight.Kind.SPAM, _h_misses, true)
	assert_eq(_h_misses(runs), [] as Array[String])


func test_at_the_tiring_floor_even_a_dry_spam_clicker_wins() -> void:
	var runs: Array[Dictionary] = await _row("I dry spam clicker, guard at the floor", VaultFight.Start.DRY,
			VaultFight.Kind.SPAM, _i_misses, true)
	assert_eq(_i_misses(runs), [] as Array[String])


# --- The night: a mortal Álvar's real fights in the burning quarter ---
#
# The plain clicker of the design (`Night`: the nearest enemy awake every 1.2 s, else on its way; never
# a pause, never a step back) plays the night's four real fights in one go, as a newcomer meets them:
# the looter at the door, the pair round the corner, then on the way to the gate two looters and three,
# his health carried from fight to fight and mended only by what he recovers walking on
# (`Unit.MORTAL_RECOVERY`). Each run is varied (`VaultFight.jitter()`, clicks aimed and walked a little
# differently by the run's seed) and stops when the gate's conversation begins. A miss of any bar plays
# the night again once from a fresh game with the same seeds, as `_row()` does.
#
# Bars, by the same rule as the vault's (one win looser than the worse of two 10-run passes, never
# looser than the target):
#
#   row                    bar (of 10)                     measured (health)        target
#   N1 the looter          won >= 9                        10 / 10 (114 / 114)      >= 9
#   N2 the pair            won >= 9; median health >= 60   10 / 10 (99 / 99)        >= 9; half his health
#   N3 two on the way      won >= 9                        10 / 10 (87 / 88)        >= 9
#   N4 three on the way    won >= 9; median health 40-80   10 / 10 (56 / 56)        >= 9; a third to two thirds
#
# Measured again after the way's looters moved (the first two to the narrow between the widenings,
# the three to the yard before the gate, by its leaves) and a fall began restarting a room with its
# entry health. A fight that ends within reach of the gate is recorded even though the gate's
# conversation begins at once (`Night.play()`).
#
# Measured with the looters at 45 health and a blow of 3 every 1.4 s (`scenes/units/looter.tscn`),
# seeds 1000-1009 / 1010-1019. Before, at 50 health and 3 every 1.6 s, the three left him 43 (39 at the
# least); at 45 and 1.6 s, 68. Every bar of "won" is at its target, as a 10 of 10 pass allows no looser.

## Seconds of game time a night's run may take, to the gate.
const NIGHT_LIMIT: float = 400.0
## Álvar's health as a mortal, of which the three looters leave him a third to two thirds.
const MORTAL_HEALTH: int = 120

## The night's runs played in this run of the file: each the fights' records (`Night.fights`).
var _night_played: Array = []


func _night_run(seed_value: int) -> Array[Dictionary]:
	if is_instance_valid(main):
		Story.finish(main)
		main.queue_free()
		await wait_physics_frames(2)
	seed(seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	main = Story.boot(self, Night.beginning([&"night_begun"]))
	await wait_physics_frames(3)
	await VaultFight.settle(self, main)
	VaultFight.jitter(main, rng)
	VaultFight.speed_up()
	var night := Night.new(main)
	night.rng = rng
	await night.play(self, NIGHT_LIMIT, func(n: Night) -> bool: return n.talked.has("gate"))
	VaultFight.slow_down()
	return night.fights


func _play_nights() -> Array:
	var runs: Array = []
	for run: int in _runs():
		runs.append(await _night_run(_seed_base() + run))
	return runs


## The record of fight `index` in each of `runs`; a fight never reached counts as lost.
static func _night_fight(runs: Array, index: int) -> Array[Dictionary]:
	var fights: Array[Dictionary] = []
	for run: Array in runs:
		fights.append(run[index] if index < run.size() else {"outcome": "lost", "health": 0, "time": 0.0})
	return fights


static func _night_line(label: String, fights: Array[Dictionary]) -> String:
	var won: Array[Dictionary] = fights.filter(func(f: Dictionary) -> bool: return f.outcome == "won")
	return "BALANCE | %s | runs %d | won %d | median health %.0f (won) | median time %.1f s | %s" % [
		label, fights.size(), won.size(), _median(_pick(won, "health")), _median(_pick(won, "time")),
		" ".join(fights.map(func(f: Dictionary) -> String: return "%s%.0f" % [f.outcome.left(1), f.health])),
	]


## The night's bars each fight of `runs` misses, as messages.
static func _night_misses(runs: Array) -> Array[String]:
	var missed: Array[String] = []
	for index: int in Night.FIGHTS.size():
		var fights: Array[Dictionary] = _night_fight(runs, index)
		var won: Array[Dictionary] = fights.filter(func(f: Dictionary) -> bool: return f.outcome == "won")
		if won.size() < _at_least(0.9, fights.size()):
			missed.append("the clicker wins the %s 9 of 10 (%d of %d)" % [Night.FIGHTS[index]["name"], won.size(), fights.size()])
	var pair: float = _median(_pick(_night_fight(runs, 1), "health"))
	if pair < MORTAL_HEALTH / 2.0:
		missed.append("the pair leave him half his health (%.0f)" % pair)
	var three: float = _median(_pick(_night_fight(runs, 3), "health"))
	if three < MORTAL_HEALTH / 3.0 or three > MORTAL_HEALTH * 2.0 / 3.0:
		missed.append("the three leave him a third to two thirds of his health (%.0f)" % three)
	return missed


func _nights() -> Array:
	if not _night_played.is_empty():
		return _night_played
	var runs: Array = await _play_nights()
	for index: int in Night.FIGHTS.size():
		gut.p(_night_line("N%d the night, %s" % [index + 1, Night.FIGHTS[index]["name"]], _night_fight(runs, index)))
	var missed: Array[String] = _night_misses(runs)
	if not missed.is_empty():
		gut.p("BALANCE | the night | first play missed: %s | replaying once" % "; ".join(missed))
		runs = await _play_nights()
		for index: int in Night.FIGHTS.size():
			gut.p(_night_line("N%d the night, %s (replay)" % [index + 1, Night.FIGHTS[index]["name"]], _night_fight(runs, index)))
	_night_played = runs
	return runs


func test_a_plain_clicker_wins_the_nights_first_fights() -> void:
	var runs: Array = await _nights()
	for index: int in [0, 1]:
		var fights: Array[Dictionary] = _night_fight(runs, index)
		var won: int = fights.filter(func(f: Dictionary) -> bool: return f.outcome == "won").size()
		assert_gte(won, _at_least(0.9, fights.size()), "the %s" % Night.FIGHTS[index]["name"])
	assert_gte(_median(_pick(_night_fight(runs, 1), "health")), MORTAL_HEALTH / 2.0, "the pair leave him half his health")


func test_a_plain_clicker_wins_the_way_to_the_gate_the_second_fight_closer() -> void:
	var runs: Array = await _nights()
	for index: int in [2, 3]:
		var fights: Array[Dictionary] = _night_fight(runs, index)
		var won: int = fights.filter(func(f: Dictionary) -> bool: return f.outcome == "won").size()
		assert_gte(won, _at_least(0.9, fights.size()), "the %s" % Night.FIGHTS[index]["name"])
	var three: float = _median(_pick(_night_fight(runs, 3), "health"))
	assert_between(three, MORTAL_HEALTH / 3.0, MORTAL_HEALTH * 2.0 / 3.0, "the three leave him a third to two thirds")
	assert_lt(three, _median(_pick(_night_fight(runs, 2), "health")), "the second fight is the closer")


# --- Below the first hall: the Cave of Hercules ---
#
# Each of the descent's three fights asks something new, and is played by scripted people
# (`VaultFight`, with the Cave's rules from `CavePlayers`) from the state that fight is met in, by the
# rules of the vault's rows above (`_row()`: five runs in the suite, a missed bar played again once; the
# bars one win looser than the worse of two measured 10-run passes, never looser than the target):
#
# - C1, the archers (the gallery, the party as the first hall leaves it: Álvar's Blood full, the
#   companions' at 30, their breath caught on the stair): the answerer (`CavePlayers.answerer()`: the
#   Eye on an archer, Gonzalo sent to the ledge, the walk taken behind cover) against the plain clicker.
# - C2, the doorway (the hall's mouth, Álvar's Blood at 90 and the companions' at 30, the party whole
#   as it arrives): the holder (`CavePlayers.holder()`: Gonzalo in front, Álvar behind him) against the
#   plain clicker, who lets them into the open.
# - C3, the wardens (the lock open, they woken, the party whole and drawn back into the middle of the
#   hall as the opening leaves it; the companions' Blood at 20): Álvar at the Blood of the sergeant's
#   drink (60) as a careful person (Iron Sinew while he can pay for it, else kept moving, blows seen
#   coming stepped back from: `CavePlayers.careful_in_the_hall()`), the plain clicker at 60 using no
#   Rite, and a party with no Blood at all, kept moving (`CavePlayers.mover()`): the proof that a party
#   with little or no Blood (the Blood of leaving the sergeant, 20, among them) is not walled in. The
#   movers see only what a person sees (`CavePlayers.Seen`).
# - And each fight's plain clicker once the guard has tired to `Main.TIRING_FLOOR` (as rows H and I,
#   the guard's strength set, not played), and, from the real restart, his falls until he wins (F1-F3:
#   below the first hall the guard tires from the first fall, `Room.tires_from_fall`): no one is
#   walled in.
#
#   row  bar (of 10)                              measured, seeds 1000 / 1010      target
#   C1a  answerer clears >= 9                     10 / 10                          >= 7
#   C1b  clicker clears >= 6 fewer than C1a       2 / 3 (gaps 8 / 7)               3 fewer
#   C2a  holder clears >= 7 (**)                  10 / 10                          >= 7
#   C2b  clicker clears >= 7 fewer than C2a       0 / 0 (gaps 9 / 10)              3 fewer
#   C3a  drank (60), careful clears >= 9          10 / 10                          >= 7
#   C3c  clicker at 60 clears >= 3 fewer than C3a 6 / 5 (gaps 4 / 5)               3 fewer
#   C3d  no Blood, kept moving clears >= 6        7 / 9                            >= 3
#   C1t  clicker at the floor clears >= 9         10 / 10                          >= 8
#   C2t  clicker at the floor clears >= 9         10 / 10                          >= 8
#   C3t  clicker at the floor clears >= 9         10 / 10                          >= 8
#   F1-3 clicker wins within 3 falls >= 9         10, 10, 10 / 10, 10, 10          >= 9
#
# Fix round 1 of milestone 8 measured the whole file again (ten runs, seeds 1000 / 1010, alone, 20.6 /
# 20.2 min): the vault's and the night's rows as their tables, to the bar; C2a 10 / 10; C3c and C3d one
# run more than recorded (6 / 5, 7 / 9: bars by the rule, C3c 3 fewer, C3d 6); F3: 2 0 0 2 2 0 0 0 0 2 /
# 2 0 0 2 0 2 2 0 0 2. They moved at 586f316 (the last door's leaves made pieces of their own, the hall
# rebuilt and rebaked around the wardens' ground), found by bisecting the Cave's rows from 23623eb to
# e3242f2 (C3c 5 before it, 6 from it): a change of the room, not of the rules.
#
# (**) C2a's bar is kept one looser than the rule would now give (8): the doorway's rows moved by a run
# with what is loaded with the room before (Task 5), and its target is 7. C2b's bar (7 fewer) is kept
# one looser than the rule gives too (8, from the worse gap of 9). At the suite's five runs the tired
# rows C1t, C2t and C3t need 5 of 5 (a bar of 9 in 10 rounded up).
#
# The final fix wave changed the fights' ground and the archers' fight, so every Cave row was measured
# again, whole file, both seed sets. The gallery's water steps got sloped cheeks at their open ends and
# the navmesh keeps off the lips beside them: a party wading no longer stalls against a step's side,
# and the plain clicker, whose three losses in ten had come from that stall, then won all ten (C1b 10 /
# 10 against C1a's 10 / 10, below its floor). The archers' fight was retuned in the order ruled: the
# crossbow every 3 s (was 4) for 55 a bolt (was 50: two still leave Álvar's 120 standing), the aim and
# the stagger as before, which moved nothing (the clicker 5 of 5 in quick looks); the men-at-arms on the
# walk sturdier, 170 health against the crusader's 120 (`Room.spawn_health`), which alone moved little
# (5 of 5 at 160 and 200); and the men standing 3 m further west on the walk (x 2.6-4.2, the stair's
# foot still out of the fight), so that the party meets them in the archers' line, not behind the pier
# at x = 2. The answerer, who stills an archer, sends a companion to the ledge and takes the walk behind
# cover, wins all twenty, sooner than before (about 21 s, was 38); the plain clicker wins 2 and 3 of 10
# and through within three falls every time once the guard tires (F1: 1 1 1 1 1 2 0 2 0 1 / 1 1 0 1 1 1
# 0 0 1 1). The rig now holds the world from the first tick of each fight (`_cave_fight()`,
# `_falls_until_won()`), so no enemy sights the party against a half-synced map: alone it moves no C1
# row (C1b 10 with and without it on the new gallery, 7 with and without it on the old). The other
# rows by the file's rule: C1t 10 / 10 (bar 9, no longer on its floor), C3c gaps 5 / 6 (bar 4), C3d
# 6 / 9 (bar 5); C2a, C2b, C2t, C3a, C3t as before. Falls until a win, F2: 2 2 2 2 2 2 2 2 1 1 / 2 1 2
# 2 2 1 2 3 2 2; F3: 2 2 0 2 2 0 0 0 0 2 / 2 0 0 2 2 2 2 0 0 2. In the same passes the vault's and the
# night's rows measured as their tables above, to the run.
#
# Measured by this whole file at ten runs (`FIGHT_RUNS=10`, `FIGHT_SEED` 1000 and 1010), its own row
# order, alone, on a quiet machine (11.5 min a pass); the wardens at 120 health taking half of a plain
# blow (a Rite, or a blow with Iron Sinew, whole), 16 a blow every 3.4 s wound up for 1.1 s; a feed below
# the first hall worth 10 Blood; the party whole on entering the hall and as the lock opens. A row run
# alone measures differently (the first fight loads the rooms below and their kinds mid-row): measure
# the file whole. Rows C1a, C1b, C2a and C3d play the full ten in the suite, as row B does (C3d's first
# five seeds of 1000 clear 3, against its bar of 3 in 5): five seeds are
# too few to tell a gap from one smaller by a run, or 7 of 10 from 6. The plain clicker wins the doorway
# in the open once in 20 or less: "not never" holds there through the tiring guard, within three
# falls. At 20 Blood the careful person cannot pay for Iron Sinew above the Fury's line, and the
# companions at 20 for none of their Rites: a row for the careful person at 20 (C3b, measured 8 / 7,
# bar 6) played the same fight as C3d but for the Blood, and measured alike, so it was dropped; C3d
# stands for both.

## Each Cave row's bar: the share of runs it must clear at least.
const CAVE_BARS: Dictionary = {"C1a": 0.9, "C2a": 0.7, "C3a": 0.9, "C3d": 0.6, "C1t": 0.9, "C2t": 0.9, "C3t": 0.9}
## Each clicker's row clears at least this share fewer than its fight's careful player's.
const CAVE_FEWER: Dictionary = {"C1b": 0.6, "C2b": 0.7, "C3c": 0.3}
## Álvar's Blood as the wardens wake for the party that gave the sergeant a drink (the scripted descents
## leave about 60; about 20 for one that left him, which row C3d's dry party stands for), and the
## companions'.
const DRANK_AT_C3: int = 60
const COMPANIONS_AT_C3: int = 20


static func _cave_c1() -> GameState:
	var state: GameState = Descent.below(&"flooded_gallery", [&"cave_stair_spoken"])
	state.set_vitals(&"alvar", -1, 100)
	state.set_vitals(&"zahra", -1, 30)
	state.set_vitals(&"gonzalo", -1, 30)
	return state


static func _cave_c2() -> GameState:
	var state: GameState = Descent.below(&"hall_of_locks", [&"captain_spoke"])
	state.set_vitals(&"alvar", -1, 90)
	state.set_vitals(&"zahra", -1, 30)
	state.set_vitals(&"gonzalo", -1, 30)
	return state


## The wardens woken, the doorway won, Álvar's Blood at `blood` and the companions' at `COMPANIONS_AT_C3`
## (as the scripted descents leave them).
static func _cave_c3(blood: int) -> GameState:
	var state: GameState = Descent.below(&"hall_of_locks", [&"captain_spoke", &"zahra_spoke_of_his_men",
			&"hall_of_locks_cleared", CaveDescent.WARDENS_WOKEN])
	for marker: StringName in CaveDescent.DOORWAY_FIGHT:
		state.set_flag(Encounter.fallen_flag(CaveDescent.HALL_OF_LOCKS, marker))
	for wheel: StringName in CaveWay.ORDER:
		state.set_flag(WheelLock.turned_flag(CaveWay.LOCK, wheel))
	state.set_flag(WheelLock.open_flag(CaveWay.LOCK))
	for marker: StringName in CaveDescent.WARDENS:
		state.set_flag(Encounter.woken_flag(CaveDescent.HALL_OF_LOCKS, marker))
	for member: StringName in GameState.MEMBERS:
		state.set_vitals(member, -1, blood if member == GameState.LEADER else COMPANIONS_AT_C3)
	return state


## Every member's Blood at 0: a party with none at all.
static func _cave_c3_dry() -> GameState:
	var state: GameState = _cave_c3(0)
	for member: StringName in GameState.MEMBERS:
		state.set_vitals(member, -1, 0)
	return state


## A row below: `make` the state, `kind` the person, `rules` a Callable giving [first, watch] for a run
## (each run its own, as they remember what they saw).
func _cave_row(label: String, make: Callable, kind: VaultFight.Kind, rules: Callable, misses: Callable,
		tired: bool = false, at_the_waking: bool = false, runs_in_suite: int = RUNS) -> Array[Dictionary]:
	if _played.has(label):
		return _played[label]
	var play := func() -> Array[Dictionary]:
		var runs: Array[Dictionary] = []
		for run: int in _runs(runs_in_suite):
			runs.append(await _cave_fight(make, kind, rules, _seed_base() + run, tired, at_the_waking))
		return runs
	var runs: Array[Dictionary] = await play.call()
	gut.p(_table_line(label, runs))
	var missed: Array[String] = misses.call(runs)
	if not missed.is_empty():
		gut.p("BALANCE | %s | first play missed: %s | replaying once" % [label, "; ".join(missed)])
		runs = await play.call()
		gut.p(_table_line(label + " (replay)", runs))
		missed = misses.call(runs)
		gut.p("BALANCE | %s | replay %s" % [label, "missed: " + "; ".join(missed) if not missed.is_empty() else "held every bar"])
	_played[label] = runs
	return runs


func _cave_fight(make: Callable, kind: VaultFight.Kind, rules: Callable, seed_value: int, tired: bool,
		at_the_waking: bool = false) -> Dictionary:
	if is_instance_valid(main):
		Story.finish(main)
		main.queue_free()
		await wait_physics_frames(2)
	seed(seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	main = Story.boot(self, make.call())
	# Held from the first tick (`VaultFight.settle()` lets go once the navigation map has synced): no
	# enemy sights the party and plans against a half-synced map in ticks whose number depends on load.
	main.set_paused(true)
	await wait_physics_frames(3)
	if tired:
		# The guard at the tiring floor without playing the falls (the rows F1-F3 play them): the room's
		# count of falls set to reach it, and the checkpoint played again, as after the last of them.
		var falls: Dictionary = main.get(&"_falls")
		while main.guard_strength() > Main.TIRING_FLOOR:
			falls[main.room.room_id] = int(falls.get(main.room.room_id, 0)) + 1
		main.reload_checkpoint()
		await wait_physics_frames(3)
	if at_the_waking:
		_to_the_waking()
	await VaultFight.settle(self, main)
	VaultFight.jitter(main, rng)
	VaultFight.speed_up()
	var script := VaultFight.new(main, kind)
	script.walk_when_hidden = true
	var given: Array = rules.call()
	script.first = given[0]
	script.watch = given[1]
	var result: Dictionary = await script.play(self, LIMIT)
	VaultFight.slow_down()
	return result


## Where the party stands as the wardens wake: drawn back from the wheels into the middle of the hall
## by the opening's end (`Mark_Talk2`), the companions beside Álvar.
const AT_THE_WAKING: Array[Vector3] = [Vector3(0, 0.3, 2.0), Vector3(-1.2, 0.3, 2.6), Vector3(1.2, 0.3, 2.6)]


func _to_the_waking() -> void:
	for index: int in main.party.size():
		main.party[index].global_position = AT_THE_WAKING[index]


static func _no_rules() -> Array:
	return [Callable(), Callable()]


static func _clears_at_least(label: String) -> Callable:
	return func(runs: Array[Dictionary]) -> Array[String]:
		return _failed([[_count(runs, "cleared") >= _at_least(CAVE_BARS[label], runs.size()),
				"%s clears %d of 10 at least" % [label, roundi(CAVE_BARS[label] * 10)]]])


## A clicker's row held against its fight's careful row, `careful` as played.
static func _clears_fewer(label: String, careful: Array[Dictionary]) -> Callable:
	return func(runs: Array[Dictionary]) -> Array[String]:
		var gap: float = float(_count(careful, "cleared")) / careful.size() - float(_count(runs, "cleared")) / runs.size()
		return _failed([[gap >= CAVE_FEWER[label] - 0.0001, "%s clears at least %d in 10 fewer than the careful (%.1f)"
				% [label, roundi(CAVE_FEWER[label] * 10), gap]]])


func _c1a() -> Array[Dictionary]:
	return await _cave_row("C1a archers, answerer", _cave_c1, VaultFight.Kind.PLAYER,
			func() -> Array: return [CavePlayers.answerer(), Callable()], _clears_at_least("C1a"), false, false, PLAYER_RUNS)


func _c2a() -> Array[Dictionary]:
	return await _cave_row("C2a doorway, holder", _cave_c2, VaultFight.Kind.PLAYER,
			func() -> Array: return [CavePlayers.holder(), Callable()], _clears_at_least("C2a"), false, false, PLAYER_RUNS)


## The wardens fought as a careful person does: Iron Sinew while Álvar can pay for it, else kept moving,
## blows seen coming stepped back from.
static func _careful_with_the_wardens() -> Array:
	var seen := CavePlayers.Seen.new()
	return [CavePlayers.careful_in_the_hall(seen), CavePlayers.mover_watch(seen)]


static func _kept_moving() -> Array:
	var seen := CavePlayers.Seen.new()
	return [CavePlayers.mover(seen), CavePlayers.mover_watch(seen)]


func _c3a() -> Array[Dictionary]:
	return await _cave_row("C3a wardens, drank, Iron Sinew", func() -> GameState: return _cave_c3(DRANK_AT_C3),
			VaultFight.Kind.PLAYER, _careful_with_the_wardens, _clears_at_least("C3a"), false, true)


func test_c1_the_archers_answered_are_won() -> void:
	var runs: Array[Dictionary] = await _c1a()
	assert_eq(_clears_at_least("C1a").call(runs), [] as Array[String])


func test_c1_a_plain_clicker_wins_the_archers_clearly_less() -> void:
	var careful: Array[Dictionary] = await _c1a()
	var misses: Callable = _clears_fewer("C1b", careful)
	var runs: Array[Dictionary] = await _cave_row("C1b archers, clicker", _cave_c1, VaultFight.Kind.SPAM, _no_rules, misses,
			false, false, PLAYER_RUNS)
	assert_eq(misses.call(runs), [] as Array[String])


func test_c2_the_doorway_held_is_won() -> void:
	var runs: Array[Dictionary] = await _c2a()
	assert_eq(_clears_at_least("C2a").call(runs), [] as Array[String])


func test_c2_a_plain_clicker_who_lets_them_into_the_open_wins_clearly_less() -> void:
	var careful: Array[Dictionary] = await _c2a()
	var misses: Callable = _clears_fewer("C2b", careful)
	var runs: Array[Dictionary] = await _cave_row("C2b doorway, clicker", _cave_c2, VaultFight.Kind.SPAM, _no_rules, misses)
	assert_eq(misses.call(runs), [] as Array[String])


func test_c3_the_blood_of_the_drink_and_iron_sinew_win_against_the_wardens() -> void:
	var runs: Array[Dictionary] = await _c3a()
	assert_eq(_clears_at_least("C3a").call(runs), [] as Array[String])


func test_c3_a_plain_clicker_wins_against_the_wardens_clearly_less() -> void:
	var careful: Array[Dictionary] = await _c3a()
	var misses: Callable = _clears_fewer("C3c", careful)
	var runs: Array[Dictionary] = await _cave_row("C3c wardens, drank, clicker", func() -> GameState: return _cave_c3(DRANK_AT_C3),
			VaultFight.Kind.SPAM, _no_rules, misses, false, true)
	assert_eq(misses.call(runs), [] as Array[String])


func test_c3_with_no_blood_at_all_keeping_moving_still_wins() -> void:
	var runs: Array[Dictionary] = await _cave_row("C3d wardens, no Blood, kept moving", _cave_c3_dry,
			VaultFight.Kind.PLAYER, _kept_moving, _clears_at_least("C3d"), false, true, PLAYER_RUNS)
	assert_eq(_clears_at_least("C3d").call(runs), [] as Array[String])


func test_below_after_enough_falls_a_plain_clicker_wins_each_fight() -> void:
	var rows: Array = [["C1t", "C1t archers, clicker, guard at the floor", _cave_c1],
		["C2t", "C2t doorway, clicker, guard at the floor", _cave_c2],
		["C3t", "C3t wardens, clicker, guard at the floor", func() -> GameState: return _cave_c3(DRANK_AT_C3)]]
	for row: Array in rows:
		var runs: Array[Dictionary] = await _cave_row(row[1], row[2], VaultFight.Kind.SPAM, _no_rules,
				_clears_at_least(row[0]), true)
		assert_eq(_clears_at_least(row[0]).call(runs), [] as Array[String], row[1])


# --- Falls until a win, below ---
#
# "Not never" for the plain clicker rests on the tiring guard, which below the first hall tires from the
# first fall (`Room.tires_from_fall`). Each run plays a fight's plain clicker from the state it is met in;
# at each fall the fall is answered as a person answers it (`Main.reload_checkpoint()`: the real restart,
# at the checkpoint, the guard tired by the room's rule) and the clicker plays on, until he wins, or
# `MOST_FALLS` falls. The bar: a win within `FALLS_BAR` falls in at least 9 of 10 runs, for each fight.

const FALLS_BAR: int = 3
const FALLS_SHARE: float = 0.9
const MOST_FALLS: int = 6


func _falls_until_won(make: Callable, seed_value: int, at_the_waking: bool) -> Dictionary:
	if is_instance_valid(main):
		Story.finish(main)
		main.queue_free()
		await wait_physics_frames(2)
	seed(seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	main = Story.boot(self, make.call())
	# Held from the first tick, as `_cave_fight()` holds it, and again after each fall's reload.
	main.set_paused(true)
	await wait_physics_frames(3)
	if at_the_waking:
		_to_the_waking()
	var falls: int = 0
	var time: float = 0.0
	while true:
		await VaultFight.settle(self, main)
		VaultFight.jitter(main, rng)
		VaultFight.speed_up()
		var script := VaultFight.new(main, VaultFight.Kind.SPAM)
		script.walk_when_hidden = true
		var result: Dictionary = await script.play(self, LIMIT)
		VaultFight.slow_down()
		time += result.time
		if result.outcome != "fall" or falls >= MOST_FALLS:
			return {"outcome": result.outcome, "falls": falls, "time": time}
		falls += 1
		main.reload_checkpoint()
		main.set_paused(true)
		await wait_physics_frames(3)
	return {}


static func _falls_line(label: String, runs: Array[Dictionary]) -> String:
	return "BALANCE | %s | runs %d | won within %d falls %d | falls %s" % [label, runs.size(), FALLS_BAR,
		_won_within(runs), " ".join(runs.map(func(r: Dictionary) -> String: return "%s%d" % [r.outcome.left(1), r.falls]))]


static func _won_within(runs: Array[Dictionary]) -> int:
	return runs.filter(func(r: Dictionary) -> bool: return r.outcome == "cleared" and r.falls <= FALLS_BAR).size()


## Plays a falls row and prints its line; a row that misses its bar is played once more, as `_cave_row()`
## does, and the second play is the row's: under load a run can drift, a regression fails both.
func _falls_row(label: String, make: Callable, at_the_waking: bool) -> Array[Dictionary]:
	var play := func() -> Array[Dictionary]:
		var runs: Array[Dictionary] = []
		for run: int in _runs():
			runs.append(await _falls_until_won(make, _seed_base() + run, at_the_waking))
		return runs
	var runs: Array[Dictionary] = await play.call()
	gut.p(_falls_line(label, runs))
	if _won_within(runs) < _at_least(FALLS_SHARE, runs.size()):
		gut.p("BALANCE | %s | first play missed its bar | replaying once" % label)
		runs = await play.call()
		gut.p(_falls_line(label + " (replay)", runs))
	return runs


func test_below_a_plain_clicker_wins_each_fight_within_three_falls() -> void:
	var rows: Array = [["F1 archers, clicker, falls until a win", _cave_c1, false],
		["F2 doorway, clicker, falls until a win", _cave_c2, false],
		["F3 wardens, drank, clicker, falls until a win", func() -> GameState: return _cave_c3(DRANK_AT_C3), true]]
	for row: Array in rows:
		var runs: Array[Dictionary] = await _falls_row(row[0], row[1], row[2])
		assert_gte(_won_within(runs), _at_least(FALLS_SHARE, runs.size()), row[0])


# --- The last lock: Doña Sancha's fight at the ninth seal ---
#
# Elena kneels at the ninth seal; the party holds the well until the seal closes (`Room.fight_clock`) or
# Sancha falls; only Álvar's fall loses it. Four states, each a row group: L1 Gonzalo with them (told to
# choose), the letter kept (Sancha with two Blood-Forged); L2 with him, the letter handed over (four);
# L3 Gonzalo standing out (told to obey: a party of two), the letter kept; L4 standing out, handed over.
# Each state's fight start is played once from the last door (`LockWay.at_the_door()`: the door's moment,
# Elena's talk and Sancha's, `LockWay`, `End.NONE`) and kept as its checkpoint; each run boots it as a
# reload at the fight's start brings it (the party at the way in), the party moved within
# `VaultFight.JITTER`. The party comes with the Blood the careful scripted descent leaves it (`AT_THE_WELL`) and whole in health (it catches its breath as Sancha's talk
# begins). Two people play each state, as a person would, only through clicks, keys and panel presses:
#
# - the answerer (`VaultFight.Kind.PLAYER` with `LockPlayers.answerer()` and `answerer_watch()`): steps
#   any member out of her wound-up blow half a second after it is seen, into the open ground round the
#   ring; strikes her when one of the party is stilled (by Tab or a panel when Álvar is the stilled one);
#   while her Iron Sinew is on and she is after him, meets it with his own when he can pay, else keeps
#   away; his Baleful Eye on her while she is after a companion with it; fights her men, not her, while
#   any stands; feeds when short (the kind's own rules). He need not fell her.
# - the plain clicker (`Kind.SPAM`): the nearest foe every 1.2 s, nothing else; at each fall the real
#   restart (`Main.reload_checkpoint()`: the guard tires from the first fall, `Room.tires_from_fall`)
#   until he wins, or `MOST_FALLS`. His first-try wins are recorded, not barred.
#
# Bars by the file's rule (one win looser than the worse of two measured ten-run passes, never looser
# than the target): the target is the answerer winning at least 7 of 10 in L1-L3 and 6 in L4, and the
# plain clicker through within three falls (`FALLS_BAR`) in at least 9 of 10.
#
#   row  bar (of 10)                      measured, seeds 1000 / 1010              target
#   L1a  answerer wins >= 9               10 / 10 (her fall 10 / 10)               >= 7
#   L2a  answerer wins >= 9               10 / 9  (her fall 9 / 8)                 >= 7
#   L3a  answerer wins >= 9               10 / 10 (the clock 10 / 10)              >= 7
#   L4a  answerer wins >= 9               10 / 10 (the clock 10 / 10)              >= 6
#   L1-4 the answerer's end by her fall   (L1, L2) / the clock (L3, L4), by the     the fight's shape
#        file's rule (`LOCK_END_SHARES`): L1 >= 9, L2 >= 7, L3 >= 9, L4 >= 9,
#        held under the row's replay as its wins are
#   L1f  clicker within 3 falls >= 9      10 / 10 (falls 1 1 1 1 2 1 1 1 1 1 /     >= 9
#                                                  1 1 1 1 1 1 1 1 1 2)
#   L2f  clicker within 3 falls >= 9      10 / 10 (2 1 2 2 2 1 1 1 2 1 /           >= 9
#                                                  1 1 1 1 1 1 1 2 1 2)
#   L3f  clicker within 3 falls >= 9      10 / 10 (2 in every run, both passes)    >= 9
#   L4f  clicker within 3 falls >= 9      10 / 10 (2 in every run, both passes)    >= 9
#
# Measured again in the final fix wave, her wind-up lengthened to 1.1 s (the whole file alone, ten runs,
# 1000 / 1010, about 20 min a pass): every row of the file held its bar in both passes; the rows above as
# shown; the older rows within a run of their records (B 7 / 8, C 4 / 5, E 10 / 9, F 10 / 6, C2a 9 / 10,
# C3c 6 / 5, C3d 7 / 9). Before it (0.9 s) the L tables were: L2a her fall 7 / 8; L1f 1 1 1 2 2 2 1 1 1 1 /
# 1 in every run; L2f 2 1 2 2 2 2 1 1 1 2 / 1 1 2 1 1 1 1 2 1 1.
#
# Measured in fix round 1 (whole file, alone, ten runs): each run reaches the fight from the checkpoint at
# its start (`_lock_start()`: the talk played once per state, then booted as a reload there brings it,
# the party at the way in); the guard here tires by 0.3 a fall (`Room.tiring_step`), so a party of two
# that falls is through at the second fall (it was the third, at the floor, every run). Not bars,
# measured: the plain clicker's first try wins 0 of 10 in every state, both passes (the answerer's 10);
# tried for L1 and set back: her blow 16 (0 of 5), her blow 16 with 1600 health (0 of 5). He wins by her
# fall once the guard has tired. The answerer with Gonzalo fells her (about 50 s of the helper's clock);
# without him he holds until the seal closes (64.3 s on the helper's clock, which counts six physics
# ticks a look while seven pass: the room's 75 s). The answerer's rows play the full ten in the suite (five
# seeds sit on their bar of 9); the falls rows five, with the replay rule (their falls are clear of the
# bar).

# The numbers so measured: Doña Sancha (`scenes/units/sancha.tscn`) 2000 health, a meal only at a
# twentieth of it (`Unit.feed_below`), a blow of 20 every 3 s wound up for 1.1 s with her feet planted
# (`MeleeAttack.plants`: a step back half a second after the swing is seen escapes it, and one 0.8 s
# after it, the slow answerer's, most of the time), Iron Sinew x1.6
# for 6 s every 15 s, the Baleful Eye 4 s every 12 s; her men 40 health and a blow of 3 (`Room.spawn_health`,
# `Room.spawn_blow`); a feed below worth 10 Blood (the Cave's); the seal's clock 75 s.

## The fight's four states, each a row group: Gonzalo with them (told to choose) or standing out (told to
## obey); the letter kept (Sancha comes with two Blood-Forged) or handed over (with four).
const LOCK_STATES: Dictionary = {
	"L1": {"gonzalo": "choose", "letter": "kept"},
	"L2": {"gonzalo": "choose", "letter": "handed"},
	"L3": {"gonzalo": "obey", "letter": "kept"},
	"L4": {"gonzalo": "obey", "letter": "handed"},
}
## The party's Blood as the careful scripted descent (`Descent.careful()`) leaves it at the last door,
## whatever the sergeant's answer: Álvar's spent on Iron Sinew against the wardens, the companions' as
## the Cave left them. Their health is whole: they catch their breath as Sancha's talk begins
## (`LastLock`).
const AT_THE_WELL: Dictionary = {&"alvar": 10, &"zahra": 10, &"gonzalo": 30}
## The answerer's share of wins, at least, by state (the table above).
const LOCK_BARS: Dictionary = {"L1": 0.9, "L2": 0.9, "L3": 0.9, "L4": 0.9}
## How the answerer's fight ends in each state, at least `LOCK_END_SHARES` of the time: her fall (the
## encounter's `WON_BY_CENTRE`) with Gonzalo, the seal's clock without him. Each share is the file's bar:
## one run looser than the worse of the two measured passes.
const LOCK_ENDS: Dictionary = {"L1": "centre", "L2": "centre", "L3": "clock", "L4": "clock"}
const LOCK_END_SHARES: Dictionary = {"L1": 0.9, "L2": 0.7, "L3": 0.9, "L4": 0.9}

## The game time of the talk to the fight: the door's moment, Elena's talk and Sancha's, at most.
const LOCK_TALK_LIMIT: float = 240.0


static func _lock_state(label: String) -> GameState:
	return LockWay.at_the_door(LOCK_STATES[label], GameState.CONSCIENCE_START)


## The party's Blood set as the descent leaves it (`AT_THE_WELL`) as it enters the first lock: a save
## resting at the last door would bring it as it stood at the door.
static func _as_the_descent_leaves_them(on: Main) -> void:
	for member: Unit in on.party:
		if AT_THE_WELL.has(member.member_id):
			member.stats.blood = AT_THE_WELL[member.member_id]


## Each member of the party who fights moved within `VaultFight.JITTER` of where the talk left him, by
## `rng` (not one standing out, nor the enemies, who come in by the stair's narrow passage).
static func _jitter_the_party(on: Main, rng: RandomNumberGenerator) -> void:
	for member: Unit in on.party:
		if member.standing_out:
			continue
		var angle: float = rng.randf() * TAU
		var radius: float = sqrt(rng.randf()) * VaultFight.JITTER
		member.global_position += Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)


## The answerer's rules: `LockPlayers.answerer()` before the kind's own, `LockPlayers.answerer_watch()`.
static func _lock_answerer() -> Array:
	return [LockPlayers.answerer(), LockPlayers.answerer_watch()]


## One fight at the well in state `label`, by `kind` (with the answerer's rules for `PLAYER`), from the
## talk's end, seeded with `seed_value`; with `falls`, a plain clicker's fall answered by the real
## restart (the guard tired by the room's rule, the party moved within `VaultFight.JITTER` of where it
## comes back) until he wins or `MOST_FALLS`. The outcome as
## `VaultFight.play()` gives it, with `falls`, `by` ("clock", "centre", "" when not won) and the time
## over all tries.
func _lock_fight(label: String, kind: VaultFight.Kind, seed_value: int, falls_on: bool = false,
		rules: Array = []) -> Dictionary:
	if is_instance_valid(main):
		Story.finish(main)
		main.queue_free()
		await wait_physics_frames(2)
	var start: Dictionary = await _lock_start(label)
	seed(seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# The fight's start as its checkpoint holds it, booted as a reload there brings it.
	main = Story.boot(self, GameState.from_dict(start))
	main.set_paused(true)
	await wait_physics_frames(3)
	await VaultFight.settle(self, main)
	var by: Array[StringName] = [&""]
	var encounter := main.find_child("Encounter") as Encounter
	encounter.fight_won.connect(func(reason: StringName) -> void: by[0] = reason)
	_jitter_the_party(main, rng)
	var falls: int = 0
	var time: float = 0.0
	while true:
		VaultFight.speed_up()
		var script := VaultFight.new(main, kind)
		var given: Array = rules if not rules.is_empty() else _lock_answerer() if kind == VaultFight.Kind.PLAYER else []
		if not given.is_empty():
			script.first = given[0]
			script.watch = given[1]
		var result: Dictionary = await script.play(self, LIMIT)
		VaultFight.slow_down()
		time += result.time
		if not falls_on or result.outcome != "fall" or falls >= MOST_FALLS:
			result.falls = falls
			result.time = time
			result.by = String(by[0]) if result.outcome == "cleared" else ""
			return result
		falls += 1
		main.reload_checkpoint()
		main.set_paused(true)
		await wait_physics_frames(3)
		await VaultFight.settle(self, main)
		_jitter_the_party(main, rng)
	return {}


## The fight's start in state `label`, as the checkpoint at the end of Sancha's talk holds it: played once
## per state from the last door (`LockWay`, `End.NONE`, the party's Blood set as the descent leaves it on
## entering the first lock), kept for every run after.
func _lock_start(label: String) -> Dictionary:
	if _lock_starts.has(label):
		return _lock_starts[label]
	main = Story.boot(self, _lock_state(label))
	main.set_paused(true)
	await wait_physics_frames(3)
	await VaultFight.settle(self, main)
	VaultFight.speed_up()
	var way := LockWay.new(main, LockWay.End.NONE)
	var arrived: Array[bool] = [false]
	way.each_step = func(w: LockWay) -> void:
		if not arrived[0] and w.main.room.room_id == LastLock.FIRST_LOCK:
			arrived[0] = true
			_as_the_descent_leaves_them(w.main)
	await way.play(self, LOCK_TALK_LIMIT, func(w: LockWay) -> bool: return (w.main.state.has_flag(LastLock.SANCHA_SPOKE)
			and not w.main.is_talking() and w._encounter().enemies_awake() > 0))
	VaultFight.slow_down()
	_lock_starts[label] = (main.get(&"_last_checkpoint") as Dictionary).duplicate(true)
	Story.finish(main)
	main.queue_free()
	await wait_physics_frames(2)
	return _lock_starts[label]


static func _lock_line(label: String, runs: Array[Dictionary]) -> String:
	var won: Array[Dictionary] = runs.filter(func(r: Dictionary) -> bool: return r.outcome == "cleared")
	return "%s | by her fall %d | falls %s" % [_table_line(label, runs),
		won.filter(func(r: Dictionary) -> bool: return r.by == "centre").size(),
		" ".join(runs.map(func(r: Dictionary) -> String: return "%s%d" % [r.outcome.left(1), r.falls]))]


## Plays a lock row (or returns it, played before in this run), prints its line; a row that misses its
## bar is played once more, as `_row()` does, and the second play is the row's.
func _lock_row(label: String, state: String, kind: VaultFight.Kind, misses: Callable, falls_on: bool,
		runs_in_suite: int = RUNS, rules: Array = []) -> Array[Dictionary]:
	if _played.has(label):
		return _played[label]
	var play := func() -> Array[Dictionary]:
		var runs: Array[Dictionary] = []
		for run: int in _runs(runs_in_suite):
			runs.append(await _lock_fight(state, kind, _seed_base() + run, falls_on, rules))
		return runs
	var runs: Array[Dictionary] = await play.call()
	gut.p(_lock_line(label, runs))
	var missed: Array[String] = misses.call(runs)
	if not missed.is_empty():
		gut.p("BALANCE | %s | first play missed: %s | replaying once" % [label, "; ".join(missed)])
		runs = await play.call()
		gut.p(_lock_line(label + " (replay)", runs))
		missed = misses.call(runs)
		gut.p("BALANCE | %s | replay %s" % [label, "missed: " + "; ".join(missed) if not missed.is_empty() else "held every bar"])
	_played[label] = runs
	return runs


## The answerer's bars in `state`: his wins, and how his fight ends (`LOCK_ENDS`, `LOCK_END_SHARES`), both
## under the row's replay.
static func _lock_answerer_misses(state: String) -> Callable:
	return func(runs: Array[Dictionary]) -> Array[String]:
		var by: String = LOCK_ENDS[state]
		var ended_so: int = runs.filter(func(r: Dictionary) -> bool: return r.outcome == "cleared" and r.by == by).size()
		return _failed([[_count(runs, "cleared") >= _at_least(LOCK_BARS[state], runs.size()),
				"%s the answerer wins %d of 10 at least" % [state, roundi(LOCK_BARS[state] * 10)]],
				[ended_so >= _at_least(LOCK_END_SHARES[state], runs.size()),
				"%s the answerer's fight ends by %s %d of 10 at least" % [state, by, roundi(LOCK_END_SHARES[state] * 10)]]])


static func _lock_clicker_misses(runs: Array[Dictionary]) -> Array[String]:
	return _failed([[_won_within(runs) >= _at_least(FALLS_SHARE, runs.size()),
			"the plain clicker is through within %d falls 9 of 10" % FALLS_BAR]])


## The first-try wins of a falls row: those won with no fall.
static func _first_tries(runs: Array[Dictionary]) -> int:
	return runs.filter(func(r: Dictionary) -> bool: return r.outcome == "cleared" and r.falls == 0).size()


func _lock_state_rows(state: String) -> void:
	var answered: Array[Dictionary] = await _lock_row("%sa %s, answerer" % [state, state], state, VaultFight.Kind.PLAYER,
			_lock_answerer_misses(state), false, PLAYER_RUNS)
	# His wins, and how his fight ends, the fight's shape: with Gonzalo (L1, L2) by her fall, without him
	# (L3, L4) by the seal's clock (`LOCK_ENDS`, `LOCK_END_SHARES`), both held through the replay.
	assert_eq(_lock_answerer_misses(state).call(answered), [] as Array[String], state)
	var clicked: Array[Dictionary] = await _lock_row("%sf %s, clicker, falls until a win" % [state, state], state,
			VaultFight.Kind.SPAM, _lock_clicker_misses, true)
	assert_eq(_lock_clicker_misses(clicked), [] as Array[String], state)
	gut.p("BALANCE | %s | first try: answerer %d of %d, clicker %d of %d" % [state, _count(answered, "cleared"),
			answered.size(), _first_tries(clicked), clicked.size()])


func test_l1_with_gonzalo_the_letter_kept() -> void:
	await _lock_state_rows("L1")


func test_l2_with_gonzalo_the_letter_handed_over() -> void:
	await _lock_state_rows("L2")


func test_l3_gonzalo_out_the_letter_kept() -> void:
	await _lock_state_rows("L3")


func test_l4_gonzalo_out_the_letter_handed_over() -> void:
	await _lock_state_rows("L4")


# --- The slow answerer: a decent newcomer's odds, recorded, not barred ---
#
# `LockPlayers.slow_answerer()`: as the browser's player plays, a round every 1.2 s, Álvar kept selected,
# Iron Sinew whenever he can pay, a marked foe fed on while his Blood is short, else her men, else her;
# her blow stepped out of only when it is at Álvar, 0.8 s after it is seen. At each fall the real
# restart, as the plain clicker's rows. Played only when the environment asks (`FIGHT_SLOW`), with the
# file's runs: no bar holds it, so the suite does not spend its minutes on it.
#
# Measured with her wind-up at 0.9 s (ten runs, these rows alone, seeds 1000 / 1010): first try won
#   L1  2 / 0 (falls before the win: 0 1 1 1 1 1 1 1 1 0 / 1 in every run)
#   L2  0 / 0 (1 1 1 1 2 1 1 1 1 1 / 1 in every run)
#   L3  0 / 0 (2 in every run, both passes)
#   L4  0 / 0 (2 in every run, both passes)
# every run through by the third try; won by her fall in nearly all (the tired guard's). Fewer than 3 of 10
# in L1: by the fix wave's ruling her wind-up was lengthened to 1.1 s and measured again:
#   L1  8 / 7 (falls 0 1 0 0 1 0 0 0 0 0 / 0 0 0 0 0 1 0 1 0 1)
#   L2  0 / 0 (1 in every run, both passes)
#   L3  0 / 0 (2 in every run, both passes)
#   L4  0 / 0 (2 in every run, both passes)
# So a decent newcomer who steps out of her blow at Álvar mostly wins L1 on the first try; with four of
# her men (L2) or without Gonzalo (L3, L4) he falls once or twice and is through on the tired guard. Every
# run won by the third try. The expert rows held (the table above).


## The slow answerer's rules (`LockPlayers.slow_answerer()`, `slow_answerer_watch()`).
static func _lock_slow() -> Array:
	return [LockPlayers.slow_answerer(), LockPlayers.slow_answerer_watch()]


func _slow_row(state: String) -> void:
	if not OS.get_environment("FIGHT_SLOW").is_valid_int():
		pending("recorded only when FIGHT_SLOW is set")
		return
	var runs: Array[Dictionary] = await _lock_row("%ss %s, slow answerer, falls until a win" % [state, state], state,
			VaultFight.Kind.SPAM, func(_runs: Array[Dictionary]) -> Array[String]: return [] as Array[String], true,
			RUNS, _lock_slow())
	gut.p("BALANCE | %s | slow answerer first try %d of %d" % [state, _first_tries(runs), runs.size()])
	assert_eq(runs.size(), _runs(), "%s: played" % state)


func test_l1_slow_answerer_recorded() -> void:
	await _slow_row("L1")


func test_l2_slow_answerer_recorded() -> void:
	await _slow_row("L2")


func test_l3_slow_answerer_recorded() -> void:
	await _slow_row("L3")


func test_l4_slow_answerer_recorded() -> void:
	await _slow_row("L4")
