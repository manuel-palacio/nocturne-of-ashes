class_name Encounter
extends Node
## The fight in a room: spawns the room's crusaders, a sergeant at each of its sergeant markers, unless
## the room was cleared before; tells whether a fight is on; signals the room cleared once, when its last
## enemy falls, and records that in the game state (a room that remembers who fell,
## `Room.remembers_fallen`, clears whenever no enemy is awake, keeps each fallen enemy's marker in the
## state, `fallen_flag()`, and spawns none there again; a cleared flag there keeps only the staged out of
## the fight's markers); raises the party's fallen at once then, and otherwise after `calm_time` without
## a fight; and marks the enemies the selected member can feed on. A room is
## one fight: when its first enemy falls, or `ALERT_TIME` seconds after the first blow lands on anyone,
## whichever comes first, every living enemy is alerted (`CombatBrain.alerted`) and comes for the party
## from wherever it stands. Nothing advances while Álvar is down or while `paused`.
##
## The enemies of the room's `staged_spawns` wait for the story: they stand as scenery, seen by no
## brain and no click (out of the `&"units"` group, on no physics layer), until a conversation wakes
## them by their markers' names (`wake()`), when they come for the party at once. A scripted fight
## (`begin_scripted_fight()`) wakes them into a fight that cannot be won or lost: none of them goes
## under a tenth of its health, no party member under 1, and it ends by rule, once Álvar is under a
## tenth of his health or its time is up: they stand down, Álvar stops, and `scripted_fight_ended` is
## emitted, at the end of that frame. No one falls in it, so there is no fall prompt and no reload.
##
## A room can give its fight a clock and a centre (`Room.fight_clock`, `Room.fight_centre`): the clock
## runs, on game time, only while the fight is live (an enemy awake, the fight not over) and nothing
## holds it (`paused`, which the world held sets; Álvar down); its share run is `clock_progress()`,
## which a piece of the room shows (`FightClockGlow`). The fight is won (`fight_won`) when the clock
## runs out or the centre falls, whichever comes first, once: in the tick both happen, by the centre.
## Then the room is cleared as by its last enemy's fall, and every enemy still standing stands down
## where it is, its brain off and any blow it was winding dropped (`MeleeAttack.cancel()`), for the scene to send away or fell (`remaining()`;
## `SceneRunner.withdraw_remaining()`, `fell_remaining()`). The clock is saved nowhere: a reload
## begins the fight, and its clock, again.

## The room's last enemy fell. Not emitted for a room entered already cleared.
signal cleared
## A scripted fight ended by its rule; emitted at the end of the frame it ended in.
signal scripted_fight_ended
## The fight with a clock or a centre was won, `reason` `WON_BY_CLOCK` or `WON_BY_CENTRE`; emitted once,
## before `cleared`.
signal fight_won(reason: StringName)
## Staged enemies were woken into the fight (`wake()`): those woken, at least one. For their sound.
signal woke(units: Array[Unit])

## Why a fight with a clock or a centre was won (`fight_won`).
const WON_BY_CLOCK: StringName = &"clock"
const WON_BY_CENTRE: StringName = &"centre"

const CRUSADER: PackedScene = preload("res://scenes/units/crusader.tscn")
const SERGEANT: PackedScene = preload("res://scenes/units/crusader_sergeant.tscn")
## Every kind of enemy a room's marker can hold (`Room.spawn_kinds`), by name: a scene, loaded with the
## game (a new game begins in the burning quarter's street, whose first looter stands there from the
## moment New game is pressed), or a scene's path, loaded when a room first puts one on its floor (the
## kinds of the rooms below the first hall, which no room before them needs).
const KINDS: Dictionary = {
	&"crusader": CRUSADER,
	&"sergeant": SERGEANT,
	&"blood_forged": preload("res://scenes/units/blood_forged.tscn"),
	&"boy": preload("res://scenes/units/boy.tscn"),
	&"looter": preload("res://scenes/units/looter.tscn"),
	&"crossbowman": "res://scenes/units/crossbowman.tscn",
	&"warden": "res://scenes/units/warden.tscn",
	&"captain": "res://scenes/units/captain.tscn",
	&"sergeant_wounded": "res://scenes/units/sergeant_wounded.tscn",
	&"sancha": "res://scenes/units/sancha.tscn",
}
## Seconds after the first blow of a room's fight before all its enemies are alerted.
const ALERT_TIME: float = 10.0
## In a scripted fight no enemy goes under this share of its maximum health, and the fight ends once
## Álvar is under it.
const SCRIPTED_FLOOR: float = 0.1
## The physics layer of a fighter that can be clicked (the "units" layer).
const UNITS_LAYER: int = 0b10

## Seconds without a fight before fallen companions rise.
@export var calm_time: float = 3.0
## The share of its tuned strength, health and blow alike (`Unit.tire()`), each enemy of the next
## `begin()` has, as a guard tired by Álvar's falls (`Main.guard_strength()`); 1 is the guard as tuned.
var guard_strength: float = 1.0

## While true the fight does not advance; the feed marks still follow, so they are right while the
## player plans.
var paused: bool = false
var enemies: Array[Unit] = []

var _party: Party
var _state: GameState
## The state flag recording that this room was cleared.
var _cleared_flag: StringName
## The room's id, and whether it remembers who fell (`Room.remembers_fallen`).
var _room_id: StringName
var _remembers: bool = false
var _cleared: bool = false
## Seconds since a fight was last on or a party member last fell.
var _calm_for: float = 0.0
## Whether the room's enemies have all been alerted.
var _alerted: bool = false
## Seconds of fight since the first blow landed on an enemy or a party member, until the room is
## cleared; negative before it.
var _since_first_blow: float = -1.0
## The enemies still waiting for the story, by their markers' names.
var _staged: Dictionary = {}  # StringName -> Unit
## Whether a bolt has been loosed at a party member in this room since it began (`has_shot_at_party()`).
var _shot_at_party: bool = false
## Whether an enemy's stone has turned a party member's plain blow since the room began
## (`has_turned_a_blow()`).
var _turned_a_blow: bool = false
## The enemies of the scripted fight under way, and its seconds left; empty and negative when none.
var _scripted: Array[Unit] = []
var _scripted_left: float = -1.0
## The room's clock (`Room.fight_clock`) and centre (`Room.fight_centre`), the seconds the clock has run
## and whether the fight they end has been won.
var _clock_length: float = 0.0
var _centre_marker: StringName = &""
var _clock_run: float = 0.0
var _won: bool = false


func _ready() -> void:
	add_to_group(&"encounter")


## Follows `party`'s falls and selection. Called once, before anything else connects to `party`, so the
## marks are right by the time others hear of a change.
func watch(party: Party) -> void:
	_party = party
	party.member_fell.connect(_on_member_fell)
	party.selection_changed.connect(_on_selection_changed)


## Starts the fight of `room`, with its enemies added under `parent` unless `state` says the room was
## cleared. A room without enemies has nothing to clear, so it starts cleared too. The last fight's
## enemies must already be freed.
func begin(room: Room, state: GameState, parent: Node) -> void:
	_state = state
	enemies.clear()
	_calm_for = 0.0
	_alerted = false
	_since_first_blow = -1.0
	_staged.clear()
	_scripted.clear()
	_scripted_left = -1.0
	_shot_at_party = false
	_turned_a_blow = false
	_clock_length = maxf(room.fight_clock, 0.0)
	_centre_marker = room.fight_centre
	_clock_run = 0.0
	_won = false
	_cleared_flag = StringName("%s_cleared" % room.room_id)
	_room_id = room.room_id
	_remembers = room.remembers_fallen
	var was_cleared: bool = state.has_flag(_cleared_flag)
	# A fight won by its clock or its centre's fall stays won: nobody stands there again, and what follows
	# the win is the chapter script's to play again, from its tick (`is_won()`: `LastLock`).
	if state.has_flag(won_flag(room.room_id)):
		_won = true
		_cleared = true
		return
	var markers: Array[Marker3D] = []
	markers.assign(room.enemy_markers().filter(func(marker: Marker3D) -> bool:
		var marker_name := StringName(marker.name)
		if not room.holds_enemy(marker_name, state):
			return false
		if _remembers:
			return not state.has_flag(fallen_flag(room.room_id, marker_name)) and (
					not was_cleared or room.staged_spawns.has(marker_name))
		return true))
	_cleared = was_cleared or markers.is_empty()
	if was_cleared and not _remembers:
		return
	for member: Unit in _party.members:
		if not member.was_hit.is_connected(_on_blow):
			member.was_hit.connect(_on_blow)
	for marker: Marker3D in markers:
		var enemy: Unit = _make_enemy(room, StringName(marker.name))
		enemy.set_meta(&"marker", StringName(marker.name))
		if room.spawn_health.has(StringName(marker.name)):
			enemy.toughen(int(room.spawn_health[StringName(marker.name)]))
		if room.spawn_blow.has(StringName(marker.name)):
			enemy.strike_with(int(room.spawn_blow[StringName(marker.name)]))
		if guard_strength < 1.0:
			enemy.tire(guard_strength)
		parent.add_child(enemy)
		enemy.global_transform = marker.global_transform
		enemy.was_hit.connect(_on_blow)
		enemy.blow_turned.connect(_on_blow_turned)
		var weapon := enemy.get_node_or_null(^"Ranged") as RangedAttack
		if weapon != null:
			weapon.shot.connect(_on_shot)
		enemies.append(enemy)
		if room.staged_spawns.has(StringName(marker.name)):
			_stage(enemy)
			_staged[StringName(marker.name)] = enemy
	# A fight a conversation started is part of the state: it is on again after a fall or a reload.
	var woken: Array[StringName] = []
	for marker_name: StringName in _staged:
		if state.has_flag(woken_flag(room.room_id, marker_name)):
			woken.append(marker_name)
	wake(woken)
	if _remembers:
		_cleared = enemies_awake() == 0


## The enemy for the marker `marker_name` of `room`: of the kind the room names for it (an unknown
## kind is an error, and a crusader stands there), wearing the dress the room gives it, if any.
func _make_enemy(room: Room, marker_name: StringName) -> Unit:
	var scene: PackedScene = SERGEANT if room.sergeant_spawns.has(marker_name) else CRUSADER
	if room.spawn_kinds.has(marker_name):
		var kind: StringName = StringName(room.spawn_kinds[marker_name])
		if KINDS.has(kind):
			scene = kind_scene(kind)
		else:
			push_error("Room %s puts an unknown kind %s at %s; a crusader stands there" % [room.room_id, kind, marker_name])
	var enemy: Unit = scene.instantiate()
	if room.enemy_feed_value >= 0 and enemy.gives_blood:
		enemy.feed_value = room.enemy_feed_value
	var dress := room.spawn_dresses.get(marker_name) as Dress
	var visual := enemy.get_node_or_null(^"Visual") as UnitVisual
	if dress != null and visual != null:
		visual.dress = dress
	return enemy


## The kinds given by path loaded so far (`load_kinds()`, `kind_scene()`), kept so no spawn loads one.
static var _loaded_kinds: Dictionary = {}  # StringName -> PackedScene


## The scene of the enemy kind `kind` (`KINDS`), loaded if need be (and kept); null for an unknown kind.
static func kind_scene(kind: StringName) -> PackedScene:
	var found: Variant = KINDS.get(kind)
	if found is String:
		if not _loaded_kinds.has(kind):
			_loaded_kinds[kind] = load(found) as PackedScene
		return _loaded_kinds[kind]
	return found as PackedScene


## Loads the kinds `room` puts on its floor (`Room.spawn_kinds`) that are given by path, ahead of
## their first spawn: the warm-up does it as it draws the room (`ShaderWarmup`).
static func load_kinds(room: Room) -> void:
	for kind: Variant in room.spawn_kinds.values():
		if KINDS.get(StringName(kind)) is String:
			kind_scene(StringName(kind))


## Whether the kind `kind`, given by path, has been loaded.
static func is_kind_loaded(kind: StringName) -> bool:
	return not KINDS.get(kind) is String or _loaded_kinds.has(kind)


## The state flag recording that the enemy of the marker `marker_name` of `room_id` has fallen, in a
## room that remembers who fell (`Room.remembers_fallen`).
static func fallen_flag(room_id: StringName, marker_name: StringName) -> StringName:
	return StringName("%s_fallen_%s" % [room_id, marker_name])


## The state flag recording that a conversation woke the staged enemy at `marker_name` of `room_id`
## into a fight (`fight()`), so that the fight is on again after a fall or a reload.
static func woken_flag(room_id: StringName, marker_name: StringName) -> StringName:
	return StringName("%s_woken_%s" % [room_id, marker_name])


## The enemy that stood at the marker `marker_name` when the room began (staged or not, standing or
## fallen); null for none.
func enemy_named(marker_name: StringName) -> Unit:
	if _staged.has(marker_name):
		return _staged[marker_name]
	for enemy: Unit in enemies:
		if enemy.has_meta(&"marker") and enemy.get_meta(&"marker") == marker_name:
			return enemy
	return null


## The living enemies not waiting for the story: those a fight is had with, and a hint or a reading
## aid speaks of.
func enemies_awake() -> int:
	var awake: int = 0
	for enemy: Unit in enemies:
		if enemy.is_alive() and not is_staged(enemy):
			awake += 1
	return awake


## Whether `enemy` waits for the story, standing as scenery.
func is_staged(enemy: Unit) -> bool:
	return _staged.values().has(enemy)


## Takes the enemy that stood at `marker_name` out of the room's fight, staged or not, and returns it
## (null for none): it no longer counts towards the room's enemies, so the room can be cleared without
## it. The unit itself is left in the world, for whoever dismissed it to walk away and free; its figure
## is staged no longer (a seated figure stands, a statue thaws).
func dismiss(marker_name: StringName) -> Unit:
	var enemy: Unit = enemy_named(marker_name)
	if enemy == null:
		return null
	_staged.erase(marker_name)
	enemies.erase(enemy)
	_scripted.erase(enemy)
	_show_staged(enemy, false)
	return enemy


## Wakes the staged enemies named `names` (their markers' names): they join the fight and come for the
## party at once; unless `alert` is false: then they stand and fight as the room's own fight does,
## coming once they see the party (a guard held only for a word, `CaveDescent`'s doorway). Names of no
## staged enemy are ignored. Returns those woken.
func wake(names: Array[StringName], alert: bool = true) -> Array[Unit]:
	var woken: Array[Unit] = []
	for marker_name: StringName in names:
		var enemy: Unit = _staged.get(marker_name)
		if enemy == null or not is_instance_valid(enemy):
			continue
		_staged.erase(marker_name)
		# Woken into a plain fight, an enemy left standing by a scripted one can fall again.
		enemy.health_floor = 0
		enemy.add_to_group(&"units")
		enemy.collision_layer = UNITS_LAYER
		_show_staged(enemy, false)
		var brain := enemy.get_node_or_null(^"Brain") as CombatBrain
		if brain != null:
			brain.alerted = alert
			brain.enabled = true
		woken.append(enemy)
	if _remembers and not woken.is_empty():
		# A later fight of a room that remembers who fell: it is not quiet now.
		_cleared = false
		_alerted = false
		_since_first_blow = -1.0
	if not woken.is_empty():
		woke.emit(woken)
	return woken


## Wakes the staged enemies named `names` into a fight that cannot be won or lost, which ends by its
## rule (Álvar under `SCRIPTED_FLOOR` of his health) or after `seconds` of fight; see `Encounter`.
## Ignored while one is under way.
func begin_scripted_fight(names: Array[StringName], seconds: float) -> void:
	if is_scripted_fight_on():
		return
	_scripted = wake(names)
	_scripted_left = maxf(seconds, 0.0)
	for enemy: Unit in _scripted:
		enemy.health_floor = maxi(ceili(enemy.stats.max_health * SCRIPTED_FLOOR), 1)
	for member: Unit in _party.members:
		member.health_floor = 1


func is_scripted_fight_on() -> bool:
	return _scripted_left >= 0.0


## A staged enemy stands as scenery: no brain, no group, no layer; its figure shows its staged clip
## (`UnitVisual.staged_clip`, the wounded sergeant seated), or, if it stands as a statue
## (`UnitVisual.stands_as_statue`, the wardens), is frozen still until woken or dismissed. Only in its
## set place (`in_place`, the room's own staging at its marker): staged again where a scripted fight
## left it, it stands at rest.
func _stage(enemy: Unit, in_place: bool = true) -> void:
	enemy.remove_from_group(&"units")
	enemy.collision_layer = 0
	var brain := enemy.get_node_or_null(^"Brain") as CombatBrain
	if brain != null:
		brain.enabled = false
	stand_down(enemy)
	_show_staged(enemy, in_place)


static func _show_staged(enemy: Unit, still: bool) -> void:
	var visual := enemy.get_node_or_null(^"Visual") as UnitVisual
	if visual == null:
		return
	visual.staged = still
	if visual.stands_as_statue:
		visual.frozen = still


## The scripted fight ends: its enemies stand where they are, staged again (out of the fight, still,
## seen by no one) while the scene plays on, keeping their floors; Álvar stops and the party's floors
## go.
func _end_scripted_fight() -> void:
	_scripted_left = -1.0
	for enemy: Unit in _scripted:
		if not is_instance_valid(enemy):
			continue
		enemy.stop()
		# Where the fight left it, not in its set place: at rest, neither a statue nor seated.
		_stage(enemy, false)
		_staged[enemy.get_meta(&"marker")] = enemy
	_scripted.clear()
	for member: Unit in _party.members:
		member.health_floor = 0
	if _party.leader != null:
		_party.leader.stop()
	scripted_fight_ended.emit.call_deferred()


## Whether the room's fight has a clock or a centre that can end it (`Room.fight_clock`,
## `Room.fight_centre`).
func has_clock() -> bool:
	return _clock_length > 0.0 or not _centre_marker.is_empty()


## The seconds the room's clock lasts; 0 for a fight without one.
func room_clock() -> float:
	return _clock_length


## The share of the clock run, from 0 to 1: 1 once it has run out, and whenever the fight is won (by
## its centre's fall too, and in a room begun won); 0 for a fight without a clock.
func clock_progress() -> float:
	if _clock_length <= 0.0:
		return 0.0
	if _won:
		return 1.0
	return clampf(_clock_run / _clock_length, 0.0, 1.0)


## The state flag a room's fight with a clock or a centre is kept won by (`<room>_won`).
static func won_flag(room_id: StringName) -> StringName:
	return StringName("%s_won" % room_id)


## Whether the fight with a clock or a centre has been won.
func is_won() -> bool:
	return _won


## The enemy of the room's centre marker; null for none.
func centre() -> Unit:
	return enemy_named(_centre_marker) if not _centre_marker.is_empty() else null


## Where the camera leans toward in this room's fight (`CameraRig.lean_toward`): its named centre's
## place while she stands in the live fight (awake, not won); null otherwise, and always in a room
## without a named centre.
func lean_point() -> Variant:
	var her: Unit = centre()
	if her == null or _won or not her.is_alive() or is_staged(her) or enemies_awake() == 0:
		return null
	return her.global_position


## The enemies still standing and in the fight (not waiting for the story, not sent away): after a fight
## won by its clock or its centre, those the scene sends away or fells.
func remaining() -> Array[Unit]:
	var standing: Array[Unit] = []
	for enemy: Unit in enemies:
		if is_instance_valid(enemy) and enemy.is_alive() and not is_staged(enemy):
			standing.append(enemy)
	return standing


## True from the fall of the room's last enemy, or from entering a cleared room, until the next fight.
func is_cleared() -> bool:
	return _cleared


## Whether every enemy of the room has been alerted, as `Encounter` describes.
func is_alerted() -> bool:
	return _alerted


## Seconds of fight since the first blow of this round landed, on an enemy or a party member; it does
## not advance while the fight is held, while Álvar is down or once the room is cleared. Negative
## before the first blow.
func fight_time() -> float:
	return _since_first_blow


## Whether `enemy` is one of the guard's sergeants.
static func is_sergeant(enemy: Unit) -> bool:
	return enemy.scene_file_path == SERGEANT.resource_path


## Whether the fight has left a mark: an enemy is hurt or has fallen.
func is_disturbed() -> bool:
	return enemies.any(func(enemy: Unit) -> bool:
		return not enemy.is_alive() or enemy.stats.health < enemy.stats.max_health)


## True while any living enemy is attacking someone, or, awake, shooting at someone
## (`RangedAttack.engaged()`).
func fight_is_on() -> bool:
	for enemy: Unit in enemies:
		if not enemy.is_alive():
			continue
		if enemy.attack_target() != null:
			return true
		var weapon := enemy.get_node_or_null(^"Ranged") as RangedAttack
		if weapon != null and weapon.engaged() and not is_staged(enemy):
			return true
	return false


## Whether a living enemy stands within `radius` of `point`, flat on XZ.
func enemy_within(point: Vector3, radius: float) -> bool:
	for enemy: Unit in enemies:
		var gap: Vector3 = enemy.global_position - point
		if enemy.is_alive() and Vector2(gap.x, gap.z).length() <= radius:
			return true
	return false


## Whether a living enemy that is awake (not waiting for the story) stands within `radius` of `point`,
## flat on XZ.
func awake_enemy_within(point: Vector3, radius: float) -> bool:
	for enemy: Unit in enemies:
		var gap: Vector3 = enemy.global_position - point
		if enemy.is_alive() and not is_staged(enemy) and Vector2(gap.x, gap.z).length() <= radius:
			return true
	return false


func enemies_alive() -> int:
	var alive: int = 0
	for enemy: Unit in enemies:
		if enemy.is_alive():
			alive += 1
	return alive


## Marks exactly the living enemies the selected member can feed on, whatever its Blood; none while
## Álvar is down.
func update_feed_marks() -> void:
	var feeder: Unit = _party.selected if _leader_alive() else null
	for enemy: Unit in enemies:
		enemy.set_feed_mark(feeder != null and not is_staged(enemy) and feeder.can_feed_on(enemy))


func _physics_process(delta: float) -> void:
	if _state == null:
		return
	if not paused:
		_advance(delta)
	update_feed_marks()


## Signals a cleared room once and raises the fallen at once; otherwise raises them after `calm_time`
## without a fight. Nothing happens while Álvar is down.
func _advance(delta: float) -> void:
	if not _leader_alive():
		return
	if not _cleared and _since_first_blow >= 0.0:
		_since_first_blow += delta
	if is_scripted_fight_on():
		_scripted_left -= delta
		var leader: Unit = _party.leader
		if _scripted_left <= 0.0 or leader.stats.health < leader.stats.max_health * SCRIPTED_FLOOR:
			_end_scripted_fight()
	if not _cleared and not _alerted:
		if enemies_alive() < enemies.size() or _since_first_blow >= ALERT_TIME:
			_alert()
	var won_by: StringName = _run_clock(delta)
	if not _cleared and (not won_by.is_empty() or (enemies_awake() == 0 if _remembers else enemies_alive() == 0)):
		_cleared = true
		_state.set_flag(_cleared_flag)
		if _remembers:
			_remember_the_fallen()
		if not won_by.is_empty():
			fight_won.emit(won_by)
		cleared.emit()
		_party.revive_fallen()
	if fight_is_on():
		_calm_for = 0.0
		return
	_calm_for += delta
	if _calm_for >= calm_time:
		_party.revive_fallen()


## Runs the room's clock while the fight is live, and returns why the fight was won this tick, if it
## was: by its centre's fall first, else by the clock; empty otherwise, and ever after the first.
func _run_clock(delta: float) -> StringName:
	if _won or not has_clock():
		return &""
	var centre_unit: Unit = centre()
	var live: bool = not _cleared and enemies_awake() > 0
	if centre_unit != null and not centre_unit.is_alive() and not is_staged(centre_unit):
		return _win(WON_BY_CENTRE)
	if not live:
		return &""
	if _clock_length > 0.0:
		_clock_run += delta
		if _clock_run >= _clock_length:
			_clock_run = _clock_length
			return _win(WON_BY_CLOCK)
	return &""


## The fight is won: every enemy still standing stands down where it is, and the state keeps the win
## (`won_flag()`), so a reload or a page closed after it does not bring the fight back.
func _win(reason: StringName) -> StringName:
	_won = true
	_state.set_flag(won_flag(_room_id))
	for enemy: Unit in remaining():
		var brain := enemy.get_node_or_null(^"Brain") as CombatBrain
		if brain != null:
			brain.enabled = false
		stand_down(enemy)
	return reason


## `enemy` is out of the fight for good: it stops, and a blow it was winding never lands
## (`MeleeAttack.cancel()`).
static func stand_down(enemy: Unit) -> void:
	enemy.stop()
	var melee := enemy.get_node_or_null(^"Melee") as MeleeAttack
	if melee != null:
		melee.cancel()


## Keeps in the state the marker of every enemy that has fallen, so none stands there again.
func _remember_the_fallen() -> void:
	for enemy: Unit in enemies:
		if not enemy.is_alive() and enemy.has_meta(&"marker"):
			_state.set_flag(fallen_flag(_room_id, enemy.get_meta(&"marker")))


## Every living enemy comes for the party: its brain, when it has one, engages at any distance.
func _alert() -> void:
	_alerted = true
	for enemy: Unit in enemies:
		var brain := enemy.get_node_or_null(^"Brain") as CombatBrain
		if enemy.is_alive() and brain != null:
			brain.alerted = true


## Whether an enemy has loosed a bolt at a party member since the room began: a hint about archers
## can ask it (`Hints`).
func has_shot_at_party() -> bool:
	return _shot_at_party


## Whether an enemy's stone has turned a party member's plain blow since the room began: the hint on
## stone can ask it (`Hints`).
func has_turned_a_blow() -> bool:
	return _turned_a_blow


func _on_blow_turned(source: Unit) -> void:
	if _party != null and _party.members.has(source):
		_turned_a_blow = true


func _on_shot(_bolt: Bolt, target: Unit) -> void:
	if _party != null and _party.members.has(target):
		_shot_at_party = true


## The first blow of the fight, on an enemy or a party member, starts the count to `ALERT_TIME`.
func _on_blow(_amount: int, _source: Unit) -> void:
	if _since_first_blow < 0.0:
		_since_first_blow = 0.0


func _leader_alive() -> bool:
	return _party != null and _party.leader != null and _party.leader.is_alive()


func _on_member_fell(_unit: Unit) -> void:
	_calm_for = 0.0
	update_feed_marks()


func _on_selection_changed(_unit: Unit) -> void:
	update_feed_marks()
