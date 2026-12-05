class_name StoryHooks
extends RefCounted
## The only object a conversation can call: reads and changes the story through a `GameState`, gives
## Blood to Álvar, and stages scenes through a `SceneRunner`. Conversation files name these methods
## directly, e.g. `do set_flag("spared")` or `[if conscience() >= 8 /]`. Names arrive from
## conversations as strings. Once revoked, at the end of its conversation, every hook does nothing and
## answers 0 or false.
##
## The staging calls take time, and the conversation waits for each before its next line, its box
## hidden meanwhile: `walk`, `linger`, `fade_out`, `fade_in`, `card`, `bring`, `swing`, `slide`,
## `run_off`, `walk_out`, `step_away`, `keep_in_place`, `drop`; `shake`, `leave` and `withdraw_remaining` send figures away without waiting for
## them, and `pose`, `release`, `release_place`, `face`, `fall`, `fell_remaining`, `disarm`, `sheathe`, `shift_view`, `close_view`, `end_scene`, `music`, `music_stop` and `sound` act at once. While one runs the hooks
## are busy (`is_busy()`), and the runner's watchdog waits with them. If the conversation is stopped
## or goes wrong meanwhile, the call returns at once and nothing it began is left (`SceneRunner`).
## `fight`, `scripted_fight` and `end_chapter` take effect when the conversation has ended. Never use
## the add-on's own `wait`: `linger` is the one the game knows how to interrupt.

## The hooks became busy with a staging call, or free again.
signal busy_changed(busy: bool)

## The conversation the hooks were given to, a dialogue resource: where `scripted_fight()` goes on.
var conversation: Resource
## The cue it was started at.
var cue: String = ""

var _state: GameState
## Returns Álvar's unit, or null when there is none; asked each time, so no stale unit is kept.
var _alvar: Callable
## Stages the scenes; null where there is none (the hooks then stage nothing).
var _scene: SceneRunner
var _revoked: bool = false
## How many staging calls are under way.
var _busy: int = 0


func _init(state: GameState, alvar: Callable, scene: SceneRunner = null) -> void:
	_state = state
	_alvar = alvar
	_scene = scene


## New hooks on the same state, Álvar and scenes, not revoked and not busy.
func copy() -> StoryHooks:
	return StoryHooks.new(_state, _alvar, _scene)


## Whether a staging call is under way.
func is_busy() -> bool:
	return _busy > 0


## Makes every hook do nothing from now on.
func revoke() -> void:
	_revoked = true


func conscience() -> int:
	if _revoked:
		return 0
	return _state.conscience


func change_conscience(delta: int) -> void:
	if _revoked:
		return
	_state.change_conscience(delta)


func has_flag(key: String) -> bool:
	if _revoked:
		return false
	return _state.has_flag(StringName(key))


func set_flag(key: String) -> void:
	if _revoked:
		return
	_state.set_flag(StringName(key))


## The count kept under `key` in the state (a lock's wrong tries: `WheelLock.wrong_key()`), 0 for
## none: `[if count("hall_of_locks_wheels_wrong") >= 2]`.
func count(key: String) -> int:
	if _revoked:
		return 0
	return _state.count(StringName(key))


func join(member: String) -> void:
	if _revoked:
		return
	_state.join(StringName(member))


## `member` leaves the party; he is gone from the room at the end of the frame, so walk him out first
## (`walk_out`): `do leave_party("gonzalo")`. The leader never leaves.
func leave_party(member: String) -> void:
	if _revoked:
		return
	_state.leave(StringName(member))


func has_joined(member: String) -> bool:
	if _revoked:
		return false
	return _state.has_joined(StringName(member))


func learn(member: String, gift: String) -> void:
	if _revoked:
		return
	_state.learn(StringName(member), StringName(gift))


## Gives Álvar `amount` Blood, capped at his maximum. Does nothing when he is not there, or mortal.
func give_blood(amount: int) -> void:
	var alvar: Unit = _unit()
	if alvar != null and not alvar.mortal:
		alvar.stats.gain_blood(amount)


## Álvar's Blood; 0 when he is not there, or mortal.
func blood() -> int:
	var alvar: Unit = _unit()
	return alvar.stats.blood if alvar != null and not alvar.mortal else 0


## The Turning: Álvar is mortal no more, his Blood at its waking value (`GameState.turn()`); his unit
## follows at the end of the frame. The Rites are the story's to grant, with `learn()`.
func turn() -> void:
	if _revoked:
		return
	_state.turn()


## Whether Álvar is still mortal.
func is_mortal() -> bool:
	if _revoked:
		return false
	return _state.mortal


## `follower` walks with the party from now on (`do follow("elena")`), arriving beside her character.
## Where scenes are staged the next line waits until she is there, so the scene can walk or pose her.
func follow(follower: String) -> void:
	if _revoked:
		return
	_state.follow(StringName(follower))
	if _scene != null:
		_begin()
		await _scene.next_frame()
		_end()


## `follower` walks with the party no more; she is gone from the room at the end of the frame.
func unfollow(follower: String) -> void:
	if _revoked:
		return
	_state.unfollow(StringName(follower))


func is_following(follower: String) -> bool:
	if _revoked:
		return false
	return _state.following().has(StringName(follower))


## Whether `figure` stands within `metres` of the room's node named `mark`, flat:
## `if is_near("alvar", "Mark_Gate", 6)`. False with no scene to ask, or once revoked.
func is_near(figure: String, mark: String, metres: float) -> bool:
	if _revoked or _scene == null:
		return false
	return _scene.is_near(figure, mark, metres)


# --- Staging: these take time, and the next line waits for them. ---

## Walks `figure` (a member's or a follower's id, or an enemy's marker name) to the room's node named
## `mark`, or to stand beside the figure named `mark`, and waits until it is there:
## `do walk("elena", "Mark_Gate")`, `do walk("EnemySpawnMalakor", "alvar")`.
func walk(figure: String, mark: String, within: float = SceneRunner.ARRIVED) -> void:
	if not _stages():
		return
	_begin()
	await _scene.walk(figure, mark, within)
	_end()


## Waits `seconds`: `do linger(1.5)`.
func linger(seconds: float) -> void:
	if not _stages():
		return
	_begin()
	await _scene.linger(seconds)
	_end()


## Fades the screen to black over `seconds`: `do fade_out(1.0)`. Lines said meanwhile show over it.
func fade_out(seconds: float = 1.0) -> void:
	if not _stages():
		return
	_begin()
	await _scene.fade_out(seconds)
	_end()


## Fades the screen back over `seconds`: `do fade_in(1.0)`.
func fade_in(seconds: float = 1.0) -> void:
	if not _stages():
		return
	_begin()
	await _scene.fade_in(seconds)
	_end()


## Shows a card, `title` and `body` as English source texts (their Spanish in the interface's
## catalogue), and waits until the player closes it: `do card("Toledo, 1212", "The army…")`.
func card(title: String, body: String = "") -> void:
	if not _stages():
		return
	_begin()
	await _scene.card(title, body)
	_end()


## Brings `follower` to Álvar's side: `do bring("elena")`. Set down at once only where nobody sees
## it (after `fade_out`, or she off screen), else she walks there; a walk that cannot end in view is
## an error.
func bring(follower: String) -> void:
	if not _stages():
		return
	_begin()
	await _scene.bring(follower)
	_end()


## Holds `figure` in the clip `clip` until `release()` or the scene's end, the unit untouched:
## `do pose("alvar", "stagger")`.
func pose(figure: String, clip: String) -> void:
	if not _stages():
		return
	_scene.pose(figure, clip)


## Sends the enemy `figure` away to `mark` and out of the room's fight; the conversation does not wait,
## and it is gone once nobody sees it: `do leave("EnemySpawnBoy", "Mark_BoyRuns")`.
func leave(figure: String, mark: String) -> void:
	if not _stages():
		return
	_scene.leave(figure, mark)


## Sends `figure` off towards `mark` at its own pace and waits until nobody sees it:
## `do run_off("EnemySpawnBoy", "Mark_BoyRuns")`.
func run_off(figure: String, mark: String) -> void:
	if not _stages():
		return
	_begin()
	await _scene.run_off(figure, mark)
	_end()


## Walks `figure` out of the room towards `mark`, beyond the floor (through a gateway, into the dark),
## and waits until nobody sees it: `do walk_out("elena", "Mark_ElenaGone")`.
func walk_out(figure: String, mark: String) -> void:
	if not _stages():
		return
	_begin()
	await _scene.walk_out(figure, mark)
	_end()


## Walks `figure` `metres` straight away from the figure `from`, and waits:
## `do step_away("EnemySpawnBoy", "alvar", 2.5)`.
func step_away(figure: String, from: String, metres: float) -> void:
	if not _stages():
		return
	_begin()
	await _scene.step_away(figure, from, metres)
	_end()


## Shifts the camera's focus `x` and `z` metres from Álvar until the scene is over:
## `do shift_view(0, 3)`.
func shift_view(x: float, z: float) -> void:
	if not _stages():
		return
	_scene.shift_view(x, z)


## Centres the view on the mark `mark` (or `x`, `z` metres off it) while the scene lasts:
## `do view_on("Seal9")`, `do view_on("Mark_Talk3", 0, 1)`.
func view_on(mark: String, x: float = 0.0, z: float = 0.0) -> void:
	if not _stages():
		return
	_scene.view_on(mark, x, z)


## Turns `figure` to face the figure (or the mark) `toward`: `do face("elena", "alvar")`.
func face(figure: String, toward: String) -> void:
	if not _stages():
		return
	_scene.face(figure, toward)


## Fells the enemy `figure` where it stands: `do fall("EnemySpawnBoy")`.
func fall(figure: String) -> void:
	if not _stages():
		return
	_scene.fall(figure)


## `member` stands out of the fight, not selected, struck or in anyone's way, until `stand_in`: walk him
## to his mark first: `do stand_out("gonzalo")`.
func stand_out(member: String) -> void:
	if not _stages():
		return
	_scene.stand_out(member, true)


## `member` is back in the fight: `do stand_in("gonzalo")`.
func stand_in(member: String) -> void:
	if not _stages():
		return
	_scene.stand_out(member, false)


## Shakes the view for `seconds`, at most `strength` metres, easing to rest; the conversation goes on
## meanwhile: `do shake(0.3, 2.5)`.
func shake(strength: float, seconds: float) -> void:
	if not _stages():
		return
	_scene.shake(strength, seconds)


## Drops the room's piece `piece` onto the room's node `landing` over `seconds`, in a puff of dust, and
## waits until it has landed: `do drop("Arch_Stone2", "Landing_Arch2", 1.2)`.
func drop(piece: String, landing: String, seconds: float) -> void:
	if not _stages():
		return
	_begin()
	await _scene.drop(piece, landing, seconds)
	_end()


## Cracks the room's piece `piece`, showing its cracked twin in its place, with dust:
## `do crack("Kerb3")`.
func crack(piece: String) -> void:
	if not _stages():
		return
	_scene.crack(piece)


## Plays the music cue `cue`, fading in over `fade_in` seconds (the cue's own when negative), the cue
## before fading out: `do music("gate")`.
func music(cue: String, fade_in: float = -1.0) -> void:
	if not _stages():
		return
	_scene.music(cue, fade_in)


## Fades the music out over `fade_out` seconds (the cue's own when negative): `do music_stop(3.0)`.
func music_stop(fade_out: float = -1.0) -> void:
	if not _stages():
		return
	_scene.music_stop(fade_out)


## Plays the sound `sound_name` at the room's mark or figure `at`, or with no place:
## `do sound("bell", "Mark_Bell")`.
func sound(sound_name: String, at: String = "") -> void:
	if not _stages():
		return
	_scene.sound(sound_name, at)


## A puff of dust at the room's mark `mark`: `do dust("Dust_Vault")`.
func dust(mark: String) -> void:
	if not _stages():
		return
	_scene.dust(mark)


## Sets `figure` at a task in the room's inviolable place `place`, holding `clip`, and waits until she is
## there; she stays so through the fight, until `release_place`: `do keep_in_place("elena", "Place_Seal", "sit")`.
func keep_in_place(figure: String, place: String, clip: String) -> void:
	if not _stages():
		return
	_begin()
	await _scene.keep_in_place(figure, place, clip)
	_end()


## Ends `figure`'s task in an inviolable place: `do release_place("elena")`.
func release_place(figure: String) -> void:
	if not _stages():
		return
	_scene.release_place(figure)


## Sends every enemy still standing in the fight away to `mark`, out of the fight, once a fight with a
## clock or a centre is won: `do withdraw_remaining("Mark_Stair")`.
func withdraw_remaining(mark: String) -> void:
	if not _stages():
		return
	_scene.withdraw_remaining(mark)


## Fells every enemy still standing in the fight: `do fell_remaining()`.
func fell_remaining() -> void:
	if not _stages():
		return
	_scene.fell_remaining()


## `figure` lets its weapon go, no longer drawn: `do disarm("EnemySpawnBoy")`.
func disarm(figure: String) -> void:
	if not _stages():
		return
	_scene.disarm(figure)


## Brings the camera nearer, to `metres` from its focus, while the scene lasts: `do close_view(28)`.
func close_view(metres: float) -> void:
	if not _stages():
		return
	_scene.close_view(metres)


## Holds the camera at turn `turn` of its four (0 the default) while the scene lasts: `do turn_view(0)`.
func turn_view(turn: int) -> void:
	if not _stages():
		return
	_scene.turn_view(turn)


## `figure` puts its weapon away while the scene lasts: `do sheathe("alvar")`.
func sheathe(figure: String) -> void:
	if not _stages():
		return
	_scene.sheathe(figure)


## Turns the room's node `mark` to `degrees` about the vertical over `seconds`, and waits:
## `do swing("GateLeafEast", -180, 1.2)`.
func swing(mark: String, degrees: float, seconds: float) -> void:
	if not _stages():
		return
	_begin()
	await _scene.swing(mark, degrees, seconds)
	_end()


## Slides the room's node `mark` along its x axis to `x` over `seconds`, and waits:
## `do slide("Bar1", 1.6, 0.9)`, an iron bar drawn back.
func slide(mark: String, x: float, seconds: float) -> void:
	if not _stages():
		return
	_begin()
	await _scene.slide(mark, x, seconds)
	_end()


## Lets `figure` go from its pose: `do release("alvar")`.
func release(figure: String) -> void:
	if not _stages():
		return
	_scene.release(figure)


## Ends the scene now: the screen clears, a card goes, the figures walked stand: `do end_scene()`.
## The conversation's end does the same by itself.
func end_scene() -> void:
	if not _stages():
		return
	_scene.end_scene()


# --- At the conversation's end ---

## When the conversation ends, the staged enemies `enemies` (marker names, separated by commas) come
## for the party: `do fight("EnemySpawnLooter1, EnemySpawnLooter2")`.
func fight(enemies: String) -> void:
	if not _stages():
		return
	_scene.fight(_names(enemies))


## When the conversation ends, the staged enemies `enemies` fight a fight that cannot be won or lost,
## ended by its rule or after `seconds`, and then the conversation at the cue `then_cue` of this file
## begins: `do scripted_fight("EnemySpawnAmbush1, EnemySpawnAmbush2", 20, "fallen")`.
func scripted_fight(enemies: String, seconds: float, then_cue: String) -> void:
	if not _stages():
		return
	_scene.scripted_fight(_names(enemies), seconds, conversation, then_cue, cue)


## When the conversation ends, the chapter ends and the next begins at its start; the end of the
## prologue is recorded on this browser: `do end_chapter()`.
func end_chapter() -> void:
	if not _stages():
		return
	_scene.end_chapter()


## When the conversation ends, the story's first part ends: the save rests after the end and the
## closing screen shows: `do end_story()`.
func end_story() -> void:
	if not _stages():
		return
	_scene.end_story()


func _stages() -> bool:
	return not _revoked and _scene != null


func _begin() -> void:
	_busy += 1
	if _busy == 1:
		busy_changed.emit(true)


func _end() -> void:
	_busy -= 1
	if _busy == 0:
		busy_changed.emit(false)


static func _names(list: String) -> Array[StringName]:
	var names: Array[StringName] = []
	for part: String in list.split(",", false):
		if not part.strip_edges().is_empty():
			names.append(StringName(part.strip_edges()))
	return names


## Álvar's unit; null when he is not there or the hooks are revoked.
func _unit() -> Unit:
	if _revoked:
		return null
	var found: Variant = _alvar.call()
	return found as Unit if is_instance_valid(found) else null
