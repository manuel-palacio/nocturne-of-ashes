class_name SoundEvents
extends Node
## The one place the game's events become sounds: `EVENTS` maps each event to the sounds it plays, and
## this node connects the signals the game already raises (and a few added for it: `MeleeAttack.struck`,
## `Feeder.began`, `UnitVisual.stepped`, `Encounter.woke`, `SceneRunner.acted`, `Travel.went_through`,
## `DialogueRunner.chose`, `Main.restarted`) to them, for one `Main`, through its `AudioLayer`. Nothing
## else in the game asks for a sound, but the story's own calls (`SceneRunner.music()`, `sound()`).
##
## Each event names a chain of sounds, the most particular first, with `{on}` (what a blow or bolt lands
## on: `SURFACES`, flesh by default), `{by}` (the striker's kind, its scene's name), `{rite}` (a Rite's
## id), `{side}` ("party" or "enemy") and `{ground}` ("stone" or "water") filled in: the first the table
## has plays, so a table can give the warden's stone its own hit, or a hammer its own swing, and fall
## back on the general sound. An enemy's Rite with no sound of its own plays the party's lower
## (`AudioLayer.ENEMY_PITCH`). The last of each chain is the sound the table must have
## (`sound_names()`).
##
## No sound comes from a unit while the world is held for anything but a conversation (a pause, a card,
## the title, the closing screen), from a figure staged as scenery, or from one not drawn; a room's
## units are new at each entry, so a reload connects nothing twice; the scenes' own acts (a stone
## falling, a bar drawn) are heard in their conversations.

## Each event's sounds, most particular first.
const EVENTS: Dictionary = {
	# A blow comes down (landing or not); a heavy one's wind-up begins; a blow lands; stone turns one.
	&"blow_swing": [&"blow_swing_{by}", &"blow_swing"],
	&"blow_windup": [&"blow_windup_{by}", &"blow_windup"],
	&"blow_hit": [&"blow_hit_{on}_{by}", &"blow_hit_{on}"],
	&"blow_turned": [&"blow_turned"],
	&"fall": [&"fall_{on}", &"fall"],
	&"bolt_loose": [&"bolt_loose"],
	&"bolt_hit": [&"bolt_hit_{on}", &"bolt_hit"],
	&"bolt_miss": [&"bolt_miss"],
	&"rite_cast": [&"rite_{rite}_cast_{side}", &"rite_{rite}_cast"],
	&"rite_land": [&"rite_{rite}_land_{side}", &"rite_{rite}_land"],
	&"feed": [&"feed"],
	&"fury_start": [&"fury_start"],
	&"fury_end": [&"fury_end"],
	&"step": [&"step_{ground}"],
	&"door": [&"door"],
	&"wheel_turn": [&"wheel_turn"],
	&"lock_bite": [&"lock_bite"],
	&"lock_open": [&"lock_open"],
	&"warden_wake": [&"warden_wake"],
	&"seal_close": [&"seal_close"],
	# The scenes' acts (`SceneRunner.acted`).
	&"crack": [&"kerb_crack"],
	&"drop": [&"stone_fall"],
	&"land": [&"stone_land"],
	&"dust": [&"dust"],
	&"slide": [&"bar_draw"],
	&"swing": [&"door_swing"],
	# The interface.
	&"ui_click": [&"ui_click"],
	&"ui_choice": [&"ui_choice"],
	&"ui_card": [&"ui_card"],
	&"ui_hint": [&"ui_hint"],
	&"fall_prompt": [&"ui_fall_prompt"],
}
## What a unit's body is to a blow or a bolt, by its scene's name; any other is flesh.
const SURFACES: Dictionary = {
	&"warden": &"stone",
	&"crusader": &"mail",
	&"crusader_sergeant": &"mail",
	&"captain": &"mail",
	&"sancha": &"mail",
	&"crossbowman": &"mail",
}
const SURFACE_KINDS: Array[StringName] = [&"flesh", &"mail", &"stone"]
const GROUNDS: Array[StringName] = [&"stone", &"water"]
## Where the Rites are, each `<id>.tres`: their ids fill `{rite}`.
const RITES_DIR: String = "res://resources/gifts/"
## A unit's sound comes from this high over its feet.
const BODY_HEIGHT: float = 1.0

var _main: Main
var _audio: AudioLayer
var _encounter: Encounter
var _world_hold: WorldHold
var _party: Party
## The Rite each caster announced and has not yet cast, by its `GiftUser`.
var _announced: Dictionary = {}  # GiftUser -> int


## Connects `main`'s events to `audio`. Called once, by the layer, as `main` is ready.
func watch(main: Main, audio: AudioLayer) -> void:
	_main = main
	_audio = audio
	_encounter = main.get_node(^"Encounter") as Encounter
	_world_hold = main.get_node(^"WorldHold") as WorldHold
	_party = main.get_node(^"Party") as Party
	var units: Node = main.get_node(^"Units")
	units.child_entered_tree.connect(_on_unit_entered)
	for child: Node in units.get_children():
		_on_unit_entered(child)
	main.room_started.connect(_on_room_started)
	main.restarted.connect(audio.reloaded)
	_encounter.fight_won.connect(_on_fight_won)
	_encounter.woke.connect(_on_woke)
	(main.get_node(^"SceneRunner") as SceneRunner).acted.connect(_on_acted)
	(main.get_node(^"Travel") as Travel).went_through.connect(func(_door: Door) -> void: _emit(&"door"))
	_party.member_fell.connect(_on_member_fell)
	main.hud.story_card_toggled.connect(func(open: bool) -> void:
		if open:
			_emit(&"ui_card"))
	(main.get_node(^"Hints") as Hints).shown.connect(func(_id: StringName) -> void: _emit(&"ui_hint"))
	main.dialogue.chose.connect(func(_index: int) -> void: _emit(&"ui_choice"))
	get_tree().node_added.connect(_on_node_added)
	for button: Node in main.find_children("*", "BaseButton", true, false):
		_on_node_added(button)
	main.tree_exiting.connect(_on_main_leaving, CONNECT_ONE_SHOT)
	if main.room != null:
		_on_room_started()


## The sounds the table must have for every event (the last of each chain, filled in every way it can
## be), sorted.
static func sound_names() -> Array[StringName]:
	var fills: Dictionary = {&"on": SURFACE_KINDS, &"ground": GROUNDS, &"rite": rites(), &"by": [&""], &"side": [&""]}
	var found: Array[StringName] = []
	for event: StringName in EVENTS:
		var general: String = String((EVENTS[event] as Array)[-1])
		var names: Array[String] = [general]
		for key: StringName in fills:
			if not general.contains("{%s}" % key):
				continue
			var filled: Array[String] = []
			for each: String in names:
				for value: Variant in fills[key]:
					filled.append(each.replace("{%s}" % key, String(value)))
			names = filled
		for each: String in names:
			if not found.has(StringName(each)):
				found.append(StringName(each))
	found.sort()
	return found


## The Rites' ids, from their resources.
static func rites() -> Array[StringName]:
	var found: Array[StringName] = []
	for file: String in ResourceLoader.list_directory(RITES_DIR):
		if file.ends_with(".tres"):
			var gift := load(RITES_DIR + file) as Gift
			if gift != null and not gift.id.is_empty():
				found.append(gift.id)
	found.sort()
	return found


## Plays the event `event` at `at` (a `Vector3`, or null for no place), its chain filled with `fill`;
## `opts` as `AudioLayer.play()` takes them.
func _emit(event: StringName, at: Variant = null, fill: Dictionary = {}, opts: Dictionary = {}) -> void:
	var chain: Array[StringName] = []
	for pattern: Variant in EVENTS[event]:
		var sound_name: String = String(pattern)
		for key: Variant in fill:
			sound_name = sound_name.replace("{%s}" % key, String(fill[key]))
		if not sound_name.contains("{"):
			chain.append(StringName(sound_name))
	var chosen: StringName = _audio.first_known(chain)
	if fill.get(&"side") == &"enemy" and not String(chosen).ends_with("_enemy"):
		opts = opts.duplicate()
		opts["pitch"] = float(opts.get("pitch", 1.0)) * AudioLayer.ENEMY_PITCH
	_audio.play(chosen, at, opts)


# --- Units ---

func _on_unit_entered(node: Node) -> void:
	var unit := node as Unit
	if unit == null:
		return
	if unit.died.is_connected(_on_died):
		return
	unit.died.connect(_on_died)
	unit.blow_turned.connect(func(_source: Unit) -> void: _unit_event(unit, &"blow_turned"))
	unit.fury_started.connect(func() -> void: _unit_event(unit, &"fury_start"))
	unit.fury_ended.connect(func() -> void: _unit_event(unit, &"fury_end"))
	for child: Node in unit.get_children():
		if child is MeleeAttack:
			var melee := child as MeleeAttack
			melee.swung.connect(func(_target: Unit) -> void: _unit_event(unit, &"blow_windup", {&"by": _kind(unit)}))
			melee.struck.connect(func(_target: Unit) -> void: _unit_event(unit, &"blow_swing", {&"by": _kind(unit)}))
			melee.hit.connect(func(target: Unit, _amount: int) -> void:
				if _heard(unit):
					_unit_event(target, &"blow_hit", {&"on": _surface(target), &"by": _kind(unit)}))
		elif child is RangedAttack:
			(child as RangedAttack).shot.connect(_on_shot.bind(unit))
		elif child is Feeder:
			(child as Feeder).began.connect(func(_target: Unit) -> void: _unit_event(unit, &"feed"))
		elif child is GiftUser:
			var gifts := child as GiftUser
			gifts.gift_announced.connect(_on_rite_announced.bind(gifts, unit))
			gifts.gift_used.connect(_on_rite_used.bind(gifts, unit))
		elif child is UnitVisual:
			(child as UnitVisual).stepped.connect(func() -> void:
				_unit_event(unit, &"step", {&"ground": &"water" if unit.is_wading() else &"stone"}))


func _on_died(unit: Unit) -> void:
	_unit_event(unit, &"fall", {&"on": _surface(unit)})


## The event `event` of `unit`, at it, unless no sound may come from it now (`_heard()`).
func _unit_event(unit: Unit, event: StringName, fill: Dictionary = {}) -> void:
	if not _heard(unit):
		return
	_emit(event, _at(unit), fill)


## Whether a sound may come from `unit` now: it is in the room, drawn, not staged as scenery, and the
## world is not held but for a conversation.
func _heard(unit: Unit) -> bool:
	if not is_instance_valid(unit) or not unit.is_inside_tree() or _world_hold.is_air_held():
		return false
	if _encounter.is_staged(unit):
		return false
	var visual := unit.get_node_or_null(^"Visual") as Node3D
	return visual == null or visual.is_visible_in_tree()


func _on_shot(bolt: Bolt, _target: Unit, shooter: Unit) -> void:
	_unit_event(shooter, &"bolt_loose")
	bolt.landed.connect(func(target: Unit, _amount: int) -> void:
		_unit_event(target, &"bolt_hit", {&"on": _surface(target)}))
	bolt.missed.connect(func() -> void:
		if is_instance_valid(bolt) and not _world_hold.is_air_held():
			_emit(&"bolt_miss", bolt.global_position))


func _on_rite_announced(index: int, _target: Unit, gifts: GiftUser, caster: Unit) -> void:
	_announced[gifts] = index
	var gift: Gift = gifts.gift(index)
	if gift != null:
		_unit_event(caster, &"rite_cast", {&"rite": gift.id, &"side": _side(caster)})


## A Rite used: its cast at the caster, unless it was announced (heard then), and its landing on its
## target (on the caster for one with none).
func _on_rite_used(index: int, target: Unit, gifts: GiftUser, caster: Unit) -> void:
	var gift: Gift = gifts.gift(index)
	if gift == null:
		return
	var fill: Dictionary = {&"rite": gift.id, &"side": _side(caster)}
	if _announced.get(gifts, -1) != index:
		_unit_event(caster, &"rite_cast", fill)
	_announced.erase(gifts)
	var on: Unit = target if is_instance_valid(target) else caster
	if _heard(on):
		_emit(&"rite_land", _at(on), fill)


static func _side(unit: Unit) -> StringName:
	return &"party" if unit.faction == &"player" else &"enemy"


## The kind of `unit`: its scene's name (`crusader`, `alvar`); empty for one made in code.
static func _kind(unit: Unit) -> StringName:
	return StringName(unit.scene_file_path.get_file().get_basename()) if is_instance_valid(unit) else &""


static func _surface(unit: Unit) -> StringName:
	return SURFACES.get(_kind(unit), &"flesh")


static func _at(unit: Unit) -> Vector3:
	return unit.global_position + Vector3.UP * BODY_HEIGHT


# --- The room, the story, the interface ---

func _on_room_started() -> void:
	var room: Room = _main.room
	_announced.clear()
	_audio.load_room(room)
	_audio.set_bed(room.ambience if room != null else &"")
	if room == null:
		return
	for node: Node in room.find_children("*", "WheelLock", true, false):
		var lock := node as WheelLock
		if lock == null or lock.turned.is_connected(_on_wheel_turned):
			continue
		lock.turned.connect(_on_wheel_turned)
		lock.turned_wrong.connect(func(wheel: Wheel, _by: Unit, _bitten: int) -> void:
			_world_event(&"wheel_turn", wheel.global_position)
			_world_event(&"lock_bite", wheel.global_position))
		lock.opened.connect(func() -> void: _world_event(&"lock_open", lock.global_position))


func _on_wheel_turned(wheel: Wheel, _by: Unit) -> void:
	_world_event(&"wheel_turn", wheel.global_position)


## An event of the room itself at `at`: heard unless the world is held for anything but a conversation.
func _world_event(event: StringName, at: Variant = null) -> void:
	if not _world_hold.is_air_held():
		_emit(event, at)


func _on_fight_won(reason: StringName) -> void:
	if reason == Encounter.WON_BY_CLOCK:
		_world_event(&"seal_close")


## Wardens standing as statues woken by the story.
func _on_woke(woken: Array[Unit]) -> void:
	for unit: Unit in woken:
		var visual := unit.get_node_or_null(^"Visual") as UnitVisual
		if visual != null and visual.stands_as_statue:
			_emit(&"warden_wake", _at(unit))


func _on_acted(what: StringName, at: Vector3) -> void:
	if EVENTS.has(what):
		_world_event(what, at)


func _on_member_fell(unit: Unit) -> void:
	if unit == _party.leader:
		_emit(&"fall_prompt")


## A button of the game's: its press clicks. The choices of a conversation are heard as choices
## (`DialogueRunner.chose`), not clicks.
func _on_node_added(node: Node) -> void:
	var button := node as BaseButton
	if button == null or not is_instance_valid(_main) or not _main.is_ancestor_of(button):
		return
	if button.pressed.is_connected(_on_button_pressed):
		return
	var parent: Node = button.get_parent()
	while parent != null and parent != _main:
		if parent is DialogueBox:
			return
		parent = parent.get_parent()
	button.pressed.connect(_on_button_pressed)


func _on_button_pressed() -> void:
	_emit(&"ui_click")


func _on_main_leaving() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	queue_free()
