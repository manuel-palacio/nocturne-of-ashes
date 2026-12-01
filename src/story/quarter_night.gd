class_name QuarterNight
extends Node
## The burning quarter's own script, for `Main`: what happens in the prologue's two streets when the
## party gets somewhere, beyond what a room and its characters do by themselves. Each moment is a
## conversation of `DIALOGUE`, started once its time has come and nothing holds the screen, or a fight
## woken; what a conversation sets (its flags, at its end a checkpoint) is what keeps it from coming
## again.
##
## The quarter's street: the opening card on arriving; the pair round the corner wake once the first
## looter has fallen and Álvar comes near them (woken by this script, not by a conversation, so a fall
## restarts the street whole); once both have fallen, the boy who yields. The man-at-arms by the well
## is the room's own character, and the School's door is barred until the street is quiet.
##
## The way to the gate: the meeting with Elena on arriving; once the first fight is over and Álvar walks
## on past each of the marks `Mark_Talk1` and `Mark_Talk2` with no enemy awake near him and her beside
## him, her two lines; after the second the three looters ahead wake (or sooner, if Álvar or the fight
## comes within `SECOND_SEES` of them; her lines then wait for the quiet). When they have fallen the way's
## fights are behind the party (`FOUGHT`, which keeps the room's looters away on a reload, and a
## checkpoint at the gate's entry), and at the gate, with Elena beside him, the ambush begins. Until
## then Malakor and his two Blood-Forged wait unseen in the gate's passage (`SHADOWS`).

## Loaded with the game: a new game's first moment is this file's opening card, so the street needs it
## the moment New game is pressed.
const DIALOGUE: Resource = preload("res://dialogue/quarter.dialogue")
const STREET: StringName = &"quarter_street"
const GATE_WAY: StringName = &"gate_way"
## The flags the conversations set at their moments.
const BEGUN: StringName = &"night_begun"
const BOY_ANSWERED: StringName = &"boy_answered"
const MET_ELENA: StringName = &"met_elena"
const SPOKE_OF_THE_LETTER: StringName = &"elena_spoke_of_the_letter"
const SPOKE_OF_THE_SOUTH: StringName = &"elena_spoke_of_the_south"
## Set here once the way's two fights are over; the room's looters stand there no more
## (`Room.spawn_unless`) and the party comes back at the gate's entry, `GATE_ENTRY`.
const FOUGHT: StringName = &"gate_way_fought"
const GATE_ENTRY: StringName = &"gate"
## The street's enemies, by their markers' names.
const LOOTER: StringName = &"EnemySpawn1"
const PAIR: Array[StringName] = [&"EnemySpawn2", &"EnemySpawn3"]
const BOY: StringName = &"EnemySpawn4"
## The way's enemies, by their markers' names.
const FIRST_FIGHT: Array[StringName] = [&"EnemySpawn1", &"EnemySpawn2"]
const SECOND_FIGHT: Array[StringName] = [&"EnemySpawn3", &"EnemySpawn4", &"EnemySpawn5"]
## Where Malakor and the two Blood-Forged wait in the gate's passage until they come out of it.
const SHADOWS: Dictionary = {&"EnemySpawn8": &"Mark_Shadow1", &"EnemySpawn6": &"Mark_Shadow2", &"EnemySpawn7": &"Mark_Shadow3"}
## The boy, at the gate if he was sent there.
const GATE_BOY: StringName = &"EnemySpawn9"
## Who waits in the gate's passage unseen: the ambushers and the boy sent to the gate.
const UNSEEN: Array[StringName] = [&"EnemySpawn6", &"EnemySpawn7", &"EnemySpawn8", &"EnemySpawn9"]
## Beyond the gate, outside the river wall and out of the camera's reach, where the three ahead come
## in from when they would otherwise appear in view; they stand this far apart, in metres.
const OUTSIDE: StringName = &"Mark_ElenaGone"
const OUTSIDE_SPACING: float = 0.9
## Álvar this near the pair's corner, flat, in metres, wakes them.
const PAIR_NEAR: float = 10.0
## Álvar this near `Mark_Gate` begins the ambush.
const GATE_NEAR: float = 3.5
## The three ahead see a fight come this near them, flat, and come for Álvar.
const SECOND_SEES: float = 5.0
## Elena speaks only with no enemy awake this near Álvar, and only with her this near him.
const NO_ENEMY_NEAR: float = 12.0
const ELENA_NEAR: float = 8.0

## When false nothing happens by itself (the tests that play one fight alone).
var enabled: bool = true

var _party: Party
var _encounter: Encounter
## Answers the state `Main` holds, and the room the party is in.
var _state: Callable
var _room: Callable
## Starts a conversation, as `Main.talk()`.
var _talk: Callable
## Whether a conversation may start now and nothing holds the screen or the world.
var _free: Callable
## Takes a checkpoint, as `Main.checkpoint()`.
var _checkpoint: Callable
## The three ahead coming in through the gate, each with the point of the floor it walks to.
var _coming: Dictionary = {}  # Unit -> Vector3
## Whether the ambush has begun in this room: its conversation, played again or not, is under way or done.
var _gate_begun: bool = false


## Called once by `Main`, before any room.
func setup(party: Party, encounter: Encounter, state: Callable, room: Callable, talk: Callable,
		free: Callable, checkpoint: Callable) -> void:
	_party = party
	_encounter = encounter
	_state = state
	_room = room
	_talk = talk
	_free = free
	_checkpoint = checkpoint


## The room `room` has just been entered with `state`, its enemies in place: in the way to the gate,
## the ambushers are set down in the gate's shadow, where nobody sees them. A conversation played
## again on entering (`GameState.replay`) is the ambush's, begun.
func begin_room(room: Room, state: GameState) -> void:
	_gate_begun = not state.replay.is_empty() and StringName(state.replay.get("room", "")) == GATE_WAY
	_coming.clear()
	if room.room_id != GATE_WAY:
		return
	for marker_name: StringName in SHADOWS:
		var enemy: Unit = _encounter.enemy_named(marker_name)
		var shadow := room.get_node_or_null(NodePath(String(SHADOWS[marker_name]))) as Node3D
		if enemy != null and shadow != null:
			enemy.global_position = shadow.global_position
			enemy.rotation.y = shadow.global_rotation.y
	# The passage is not dark enough from the game's camera: whoever waits in it is not drawn until a
	# scene walks them out (`SceneRunner.walk()`).
	# The boy sent to the gate left his sword in the street ("The sword stays here.").
	var gate_boy: Unit = _encounter.enemy_named(GATE_BOY)
	var gate_boy_visual := gate_boy.get_node_or_null(^"Visual") as UnitVisual if gate_boy != null else null
	if gate_boy_visual != null:
		gate_boy_visual.drop_weapon()
	for marker_name: StringName in UNSEEN:
		var enemy: Unit = _encounter.enemy_named(marker_name)
		var visual := enemy.get_node_or_null(^"Visual") as Node3D if enemy != null else null
		if visual != null:
			visual.visible = false


## Whether the street's opening (its card and Álvar's first line) is still to come: the street is
## entered with its first looter awake, and nothing may be taught before the night has begun.
func opening_due() -> bool:
	if not enabled or not _state.is_valid():
		return false
	var state: GameState = _state.call()
	var room: Room = _room.call()
	return (state != null and room != null and state.chapter == Chapters.QUARTER and room.room_id == STREET
			and not state.has_flag(BEGUN))


func _physics_process(_delta: float) -> void:
	if not enabled or not _state.is_valid():
		return
	var state: GameState = _state.call()
	var room: Room = _room.call()
	if state == null or room == null or state.chapter != Chapters.QUARTER or _party.leader == null:
		return
	if room.room_id == GATE_WAY:
		_keep_the_three_unseen()
		_come_on()
	if _encounter.is_scripted_fight_on() or not _free.call():
		return
	if room.room_id == STREET:
		_street(state, room)
	elif room.room_id == GATE_WAY:
		_way(state, room)


func _street(state: GameState, room: Room) -> void:
	if not state.has_flag(BEGUN):
		_talk.call(DIALOGUE, "opening")
		return
	if _staged(PAIR) and _down([LOOTER]) and _near(room, "Mark_Pair", PAIR_NEAR):
		_encounter.wake(PAIR)
		return
	var boy: Unit = _encounter.enemy_named(BOY)
	if (not state.has_flag(BOY_ANSWERED) and boy != null and boy.is_alive() and _encounter.is_staged(boy)
			and _down(PAIR)):
		_talk.call(DIALOGUE, "boy")


func _way(state: GameState, room: Room) -> void:
	if not state.has_flag(MET_ELENA):
		_talk.call(DIALOGUE, "meeting")
		return
	var first_down: bool = _down(FIRST_FIGHT)
	# The three ahead wake after her second line, or before it if the fight comes to them: a fight
	# dragged up to them, or Álvar walking into them.
	if _staged(SECOND_FIGHT) and ((first_down and state.has_flag(SPOKE_OF_THE_SOUTH) and _passed(room, "Mark_Talk2"))
			or _leader_near_any(SECOND_FIGHT, SECOND_SEES)):
		_come_in_through_the_gate(room)
		_encounter.wake(SECOND_FIGHT)
		return
	if first_down and not state.has_flag(SPOKE_OF_THE_LETTER):
		if _passed(room, "Mark_Talk1") and _quiet() and _elena_near():
			_talk.call(DIALOGUE, "way_letter")
		return
	if first_down and not state.has_flag(SPOKE_OF_THE_SOUTH):
		if _passed(room, "Mark_Talk2") and _quiet() and _elena_near():
			_talk.call(DIALOGUE, "way_south")
		return
	if not state.has_flag(FOUGHT):
		if first_down and _down(SECOND_FIGHT):
			state.set_flag(FOUGHT)
			state.entry = GATE_ENTRY
			# The gate is a new point of entry. He has caught his breath by the time they reach the gate:
			# the ambush begins with him whole (`_catch_breath()`), and a reload comes back here whole.
			_party.record(state)
			var leader: Unit = _party.leader
			state.set_vitals(leader.member_id, leader.stats.max_health, leader.stats.blood)
			_party.remember_entry_vitals(state)
			_checkpoint.call()
		return
	if not _gate_begun and _near(room, "Mark_Gate", GATE_NEAR) and _elena_near():
		_gate_begun = true
		_catch_breath()
		_talk.call(DIALOGUE, "gate")


## Álvar, come to the gate, has caught his breath: he meets the ambush whole, as the gate's checkpoint
## holds him.
func _catch_breath() -> void:
	_party.leader.stats.heal(_party.leader.stats.max_health)


## The three ahead, waiting unseen, would appear where they stand in view of the camera as they wake:
## each that would be seen is set down instead beyond the gate, outside the river wall where the camera
## does not reach (`OUTSIDE`, one behind another by `OUTSIDE_SPACING`), shown there, and walked in
## straight through the arch to the floor one can walk (`_come_on()`), so it comes at Álvar through the
## gate and never appears in view.
func _come_in_through_the_gate(room: Room) -> void:
	var outside := room.get_node_or_null(NodePath(OUTSIDE)) as Node3D
	var camera: Camera3D = room.get_viewport().get_camera_3d() if room.get_viewport() != null else null
	if outside == null or camera == null:
		return
	var map: RID = room.get_world_3d().navigation_map
	var index: int = 0
	for marker_name: StringName in SECOND_FIGHT:
		var enemy: Unit = _encounter.enemy_named(marker_name)
		var visual := enemy.get_node_or_null(^"Visual") as Node3D if enemy != null else null
		if visual == null or visual.visible or not enemy.is_alive() or not _seen(camera, enemy.global_position):
			continue
		var spot: Vector3 = outside.global_position + Vector3(0.0, 0.0, -index * OUTSIDE_SPACING)
		if _seen(camera, spot):
			continue
		index += 1
		enemy.global_position = spot
		visual.visible = true
		enemy.set_physics_process(false)
		_coming[enemy] = NavigationServer3D.map_get_closest_point(map, spot)


## Walks each of the three coming in through the gate a tick nearer the floor one can walk, straight at
## its own pace; there, its own moving takes over again.
func _come_on() -> void:
	for key: Variant in _coming.keys():
		var enemy := key as Unit
		if not is_instance_valid(enemy) or not enemy.is_alive():
			if is_instance_valid(enemy):
				enemy.set_physics_process(true)
			_coming.erase(key)
			continue
		# Held with the world (a pause): it waits.
		if not enemy.can_process():
			continue
		var way: Vector3 = (_coming[key] as Vector3) - enemy.global_position
		way.y = 0.0
		var step: float = maxf(enemy.walk_speed(), 0.5) * get_physics_process_delta_time()
		if way.length() <= step:
			enemy.global_position = _coming[key]
			enemy.velocity = Vector3.ZERO
			enemy.set_physics_process(true)
			_coming.erase(key)
			continue
		# The velocity is what its figure walks by; the body itself is moved here, as nothing holds it.
		enemy.velocity = way.normalized() * maxf(enemy.walk_speed(), 0.5)
		enemy.rotation.y = atan2(-way.x, -way.z)
		enemy.global_position += way.normalized() * step


static func _seen(camera: Camera3D, at: Vector3) -> bool:
	for height: float in [0.0, 1.8]:
		if camera.is_position_in_frustum(at + Vector3.UP * height):
			return true
	return false


## The three looters ahead wait by the gate unseen, as the gate's figures do, until they wake: no one
## stands idle in view while Elena speaks on the way.
func _keep_the_three_unseen() -> void:
	for marker_name: StringName in SECOND_FIGHT:
		var enemy: Unit = _encounter.enemy_named(marker_name)
		var visual := enemy.get_node_or_null(^"Visual") as Node3D if enemy != null else null
		if visual != null:
			visual.visible = not (enemy.is_alive() and _encounter.is_staged(enemy))


## Whether Álvar stands within `radius` of a living enemy of `names`, flat.
func _leader_near_any(names: Array[StringName], radius: float) -> bool:
	for marker_name: StringName in names:
		var enemy: Unit = _encounter.enemy_named(marker_name)
		if enemy != null and enemy.is_alive() and _flat(enemy.global_position, _party.leader.global_position) <= radius:
			return true
	return false


## Whether every enemy of `names` there is has fallen (none there counts as fallen).
func _down(names: Array[StringName]) -> bool:
	for marker_name: StringName in names:
		var enemy: Unit = _encounter.enemy_named(marker_name)
		if enemy != null and enemy.is_alive():
			return false
	return true


## Whether any enemy of `names` still waits for the story.
func _staged(names: Array[StringName]) -> bool:
	for marker_name: StringName in names:
		var enemy: Unit = _encounter.enemy_named(marker_name)
		if enemy != null and enemy.is_alive() and _encounter.is_staged(enemy):
			return true
	return false


## Whether Álvar stands within `radius` of the room's mark `mark_name` (a child of the room), flat.
func _near(room: Room, mark_name: String, radius: float) -> bool:
	var place := room.get_node_or_null(NodePath(mark_name)) as Node3D
	return place != null and _flat(_party.leader.global_position, place.global_position) <= radius


## Whether Álvar has come as far east as the room's mark `mark_name`: both streets run west to east.
func _passed(room: Room, mark_name: String) -> bool:
	var place := room.get_node_or_null(NodePath(mark_name)) as Node3D
	return place != null and _party.leader.global_position.x >= place.global_position.x


## Whether no living enemy awake stands within `NO_ENEMY_NEAR` of Álvar.
func _quiet() -> bool:
	for enemy: Unit in _encounter.enemies:
		if (enemy.is_alive() and not _encounter.is_staged(enemy)
				and _flat(enemy.global_position, _party.leader.global_position) <= NO_ENEMY_NEAR):
			return false
	return true


## Whether Elena follows and walks within `ELENA_NEAR` of Álvar.
func _elena_near() -> bool:
	var elena: Follower = _party.follower(&"elena")
	return elena != null and _flat(elena.global_position, _party.leader.global_position) <= ELENA_NEAR


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
