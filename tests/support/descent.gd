class_name Descent
extends RefCounted
## Test helper: plays the descent below the first hall as a person does, from wherever the story stands
## to the voice behind the last door. It talks through each conversation as it comes (the choice
## given for its cue, else the first; a story card closed once it answers); fights through a scripted
## person (`VaultFight`, of `kind`, with the room's own first rule from `first_for`) while the room's
## fight is on; and otherwise walks on, only through `PlayerInput.click_at`: along the gallery to its
## east end and the way on, into the hall past its middle, to the wheels (turning them in each order of
## `wrong_orders` first, then in the kings' order), and to the last door. A fall is answered as a person
## answers it: the checkpoint is played again (`Main.reload_checkpoint()`). Runs on game time, faster
## than the clock (`VaultFight.speed_up()`).
##
## It records the conversations talked through, the falls in each room, and the party's Blood when each
## fight first wakes (`blood_at`: "gallery", "doorway", "wardens").

## The kings' order, the lock's.
const ORDER: Array[StringName] = [&"goth", &"moor", &"castile"]
const STEP: float = 0.1
const BASE_TICKS: int = 60
## The strides tried, in order, for a click on bare ground (`_walk_towards()`), in metres: at most 6 m
## from Álvar, so a click lands on screen.
const STRIDES: Array[float] = [6.0, 4.5, 3.0, 2.0, 5.2]
## An enemy awake this near Álvar, flat, or a fight on anywhere, is a fight to be fought.
const FIGHT_NEAR: float = 14.0
## Each scripted fight's enemies, by room: when the first of them wakes the party's Blood is noted.
const FIGHTS: Dictionary = {
	"gallery": {"room": &"flooded_gallery", "enemies": CaveDescent.GALLERY_FIGHT},
	"doorway": {"room": &"hall_of_locks", "enemies": CaveDescent.DOORWAY_FIGHT},
	"wardens": {"room": &"hall_of_locks", "enemies": CaveDescent.WARDENS},
}

var main: Main
## The choice taken at each conversation's choices, by its cue; the first where none is given.
var choices: Dictionary = {}
## Orders of wheels, by id, turned (each to its first wrong wheel) before the kings' order.
var wrong_orders: Array = []
## The kind of scripted person who fights, and its first rule in each room, by room id.
var kind: VaultFight.Kind = VaultFight.Kind.PLAYER
var first_for: Dictionary = {}
## Its rule for what is reacted to as it happens (`VaultFight.watch`), by room id.
var watch_for: Dictionary = {}
## The cues talked through, in order; the lines shown, in order, each as "speaker: line" in the box's
## language; the cues that began while a fight was on; the falls, by room; the Blood at each fight's
## waking.
var talked: Array[String] = []
var lines: Array[String] = []
var talked_in_a_fight: Array[String] = []
var falls: Dictionary = {}
var blood_at: Dictionary = {}
## The fight each fall came in, in order: the label (`FIGHTS`) of the last fight woken in its room.
var fell_in: Array[String] = []
## Called with this helper every `STEP`, to look at the descent as it plays.
var each_step: Callable = Callable()
## The rooms passed through, in order.
var rooms: Array[StringName] = []

var _clock: float = 0.0
var _fighter: VaultFight
## The room node the fighter was made for.
var _fighter_room: int = 0
var _next_walk: float = 0.0
## The wrong orders not yet turned, and the wheels left of the order being turned.
var _orders_left: Array = []
var _turning: Array[StringName] = []
## The lock's wrong tries when the wrong order being turned began; -1 while the kings' order is.
var _turning_wrong_before: int = -1


func _init(on: Main, with_choices: Dictionary = {}) -> void:
	main = on
	choices = with_choices


## A state below the first hall, at the start of `room_id`, as `PageBoot.below()`, with `flags` set.
static func below(room_id: StringName, flags: Array[StringName] = []) -> GameState:
	var state: GameState = PageBoot.below(room_id)
	for flag: StringName in flags:
		state.set_flag(flag)
	return state


## A careful person's rules: the archers answered in the gallery (`CavePlayers.answerer()`); in the
## hall, the doorway held with Gonzalo in front and the wardens met with Iron Sinew while it can be paid
## for, else kept moving (`CavePlayers.careful_in_the_hall()`), their blows stepped back from
## (`CavePlayers.mover_watch()`).
func careful() -> Descent:
	var seen := CavePlayers.Seen.new()
	first_for = {CaveDescent.FLOODED_GALLERY: CavePlayers.answerer(), CaveDescent.HALL_OF_LOCKS: CavePlayers.careful_in_the_hall(seen)}
	watch_for = {CaveDescent.HALL_OF_LOCKS: CavePlayers.mover_watch(seen)}
	return self


## Plays on until `done(self)` holds, the voice behind the last door is heard ("heard"), the closing card
## opens ("rested"), the party leaves the rooms below ("left"), or `limit` seconds of game time pass
## ("timeout").
func play(test: GutTest, limit: float, done: Callable = Callable()) -> String:
	_orders_left = wrong_orders.duplicate(true)
	var ticks: int = roundi(STEP * BASE_TICKS)
	for step: int in roundi(limit / STEP):
		if done.is_valid() and done.call(self):
			return "done"
		# The voice behind the last door heard: the descent is over (the door's moment goes on into the
		# first lock, `LastLock`).
		if main.state.has_flag(CaveDescent.DOOR_HEARD):
			return "heard"
		if main.is_closing_open():
			return "rested"
		if not CaveDescent.BELOW.has(main.room.room_id):
			return "left"
		if rooms.is_empty() or rooms[-1] != main.room.room_id:
			rooms.append(main.room.room_id)
		_note_the_fights()
		if not main.player.is_alive():
			falls[main.room.room_id] = int(falls.get(main.room.room_id, 0)) + 1
			var last_woken: String = ""
			for label: String in blood_at:
				if FIGHTS[label]["room"] == main.room.room_id:
					last_woken = label
			fell_in.append(last_woken)
			main.reload_checkpoint()
			await test.wait_physics_frames(3)
			_fighter = null
			continue
		if main.is_talking():
			await talk_on(test)
		elif main.hud.is_story_card_open():
			pass
		else:
			_act()
		if each_step.is_valid():
			each_step.call(self)
		await test.wait_physics_frames(ticks)
		_clock += STEP
	return "timeout"


## Seconds of game time played.
func clock() -> float:
	return _clock


## One step of the conversation on show: a card closed once it answers, the choice for its cue taken,
## a plain line gone on from; nothing while the conversation stages (no line on show).
func talk_on(test: GutTest) -> void:
	var card := main.hud.find_child("StoryCard", true, false) as StoryCard
	if card != null and card.is_open():
		if card.accepts_answer():
			card.close()
		return
	if main.dialogue.line_text().is_empty():
		return
	var cue: String = _cue()
	if talked.is_empty() or talked[-1] != cue:
		talked.append(cue)
		if _encounter().fight_is_on():
			talked_in_a_fight.append(cue)
	var shown: String = "%s: %s" % [DialogueRunner.speaker_name(main.dialogue.speaker()), main.dialogue.line_text()]
	if lines.is_empty() or lines[-1] != shown:
		lines.append(shown)
	if not main.dialogue.choice_texts().is_empty():
		main.dialogue.choose(int(choices.get(cue, 0)))
	else:
		main.dialogue.advance()
	await test.wait_physics_frames(1)


func _cue() -> String:
	var hooks: StoryHooks = main.dialogue.get("_hooks")
	return hooks.cue if hooks != null else ""


func _encounter() -> Encounter:
	return main.find_child("Encounter") as Encounter


## Notes the party's Blood the first time each fight's enemies wake to it.
func _note_the_fights() -> void:
	for label: String in FIGHTS:
		if blood_at.has(label) or FIGHTS[label]["room"] != main.room.room_id:
			continue
		for marker: StringName in FIGHTS[label]["enemies"]:
			var enemy: Unit = _encounter().enemy_named(marker)
			if enemy != null and enemy.is_alive() and not _encounter().is_staged(enemy) and enemy.attack_target() != null:
				blood_at[label] = {"alvar": main.player.stats.blood, "share": (main.find_child("Party") as Party).blood_share()}
				break


## Fights while a fight is on near, else walks on.
func _act() -> void:
	if _fighting():
		if _fighter == null or _fighter_room != main.room.get_instance_id():
			_fighter = VaultFight.new(main, kind)
			_fighter.walk_when_hidden = true
			_fighter.first = first_for.get(main.room.room_id, Callable())
			_fighter.watch = watch_for.get(main.room.room_id, Callable())
			_fighter_room = main.room.get_instance_id()
		_fighter.look(STEP)
		return
	if _clock < _next_walk:
		return
	_next_walk = _clock + 1.0
	if main.room.room_id == CaveDescent.FLOODED_GALLERY:
		_gallery()
	else:
		_hall()


## Whether a fight is on, or an enemy awake stands near Álvar.
func _fighting() -> bool:
	return _encounter().fight_is_on() or _encounter().awake_enemy_within(main.player.global_position, FIGHT_NEAR)


func _gallery() -> void:
	var state: GameState = main.state
	if not state.has_flag(CaveDescent.SERGEANT_ANSWERED):
		var past := main.room.find_child("Mark_Talk3") as Node3D
		_walk_towards(past.global_position + Vector3(2.0, 0, 0))
		return
	_click_thing(main.room.find_child("OnDoor") as Interactable)


func _hall() -> void:
	var state: GameState = main.state
	var middle := main.room.find_child("Mark_Talk2") as Node3D
	if main.player.global_position.z > middle.global_position.z - 0.5:
		_walk_towards(middle.global_position + Vector3(0, 0, -2.0))
		return
	var lock := main.room.get_node("Wheels") as WheelLock
	if not lock.is_open():
		_turn_next(lock)
		return
	_click_thing(main.room.find_child("LastDoor") as Interactable)


## Clicks the next wheel to turn: of the first wrong order left, until its first wrong wheel bites,
## then of the kings' order.
func _turn_next(lock: WheelLock) -> void:
	if _turning.is_empty():
		if not _orders_left.is_empty():
			var wrong: Array = _orders_left.pop_front()
			_turning.assign(wrong)
			_turning_wrong_before = lock.wrong_tries()
		else:
			_turning.assign(ORDER)
			_turning_wrong_before = -1
	# A wrong order ends at its bite; the kings' order goes on from what is turned.
	if _turning_wrong_before >= 0 and lock.wrong_tries() > _turning_wrong_before:
		_turning.clear()
		return
	while not _turning.is_empty() and lock.turned_ids().has(_turning[0]):
		_turning.pop_front()
	if _turning.is_empty():
		return
	_click_thing(lock.wheel(_turning[0]))



## A click on the ground towards `point`, a stride of `STRIDES` from Álvar, along the floor one can walk (as a
## person clicks round a fallen arch or the water's edge, not into it), and on bare ground: a stride
## whose spot a body or a thing covers (the fallen on the walk) is clicked shorter, or longer.
func _walk_towards(point: Vector3) -> void:
	var from: Vector3 = main.player.global_position
	var map: RID = main.get_world_3d().navigation_map
	var path: PackedVector3Array = NavigationServer3D.map_get_path(map, from, point, true)
	var camera: Camera3D = _settled_camera()
	var first: Vector2 = Vector2.INF
	for stride: float in STRIDES:
		var to: Vector3 = _along(path, from, point, stride)
		var way: Vector3 = to - from
		way.y = 0.0
		if way.length() > stride:
			way = way.normalized() * stride
		var at: Vector2 = camera.unproject_position(Vector3(from.x + way.x, to.y, from.z + way.z))
		if first == Vector2.INF:
			first = at
		if Picker.unit_at(camera, at) == null and Picker.interactable_at(camera, at) == null:
			main.input.click_at(at)
			return
	main.input.click_at(first)


## The point `stride` along `path` (from `from` to `point`), or `point` when the path is shorter or none.
static func _along(path: PackedVector3Array, from: Vector3, point: Vector3, stride: float) -> Vector3:
	if path.size() < 2:
		return point
	var left: float = stride
	for index: int in range(1, path.size()):
		var leg: float = path[index - 1].distance_to(path[index])
		if leg >= left:
			return path[index - 1].lerp(path[index], left / leg)
		left -= leg
	return path[path.size() - 1]


## A click on `thing` where a click reaches it, else on the ground towards it.
func _click_thing(thing: Interactable) -> void:
	var camera: Camera3D = _settled_camera()
	for up: float in [1.0, 1.6, 0.6, 0.3]:
		var point: Vector3 = thing.global_position + Vector3.UP * up
		if camera.is_position_behind(point):
			continue
		var at: Vector2 = camera.unproject_position(point)
		if Picker.interactable_at(camera, at) == thing:
			main.input.click_at(at)
			return
	_walk_towards(thing.global_transform * thing.use_mark_position())


func _settled_camera() -> Camera3D:
	main.rig.snap_to_target()
	return main.rig.camera()
