class_name Room
extends Node3D
## A place the party can be in: its floor and walls, the entries the party arrives by and the markers
## where its enemies stand. An entry is a `Marker3D` named `Entry_<name>` with two `Marker3D` children,
## `Companion1` and `Companion2`, for the companions, and may have a third, `Follower`, for whoever
## follows the party (`follower_marker()`; without one she arrives behind the leader); every room has
## `Entry_start`. Enemy markers are
## `Marker3D` children whose names begin `EnemySpawn` (`ENEMY_PREFIX`; the prologue's streets say who
## stands there: `EnemySpawnBoy`, `EnemySpawnLooter1`); those listed in `staged_spawns` wait for the story (see
## `Encounter`). The characters to talk to are `Npc` children. Its lights
## and the air that moves with them are under `Lights` (see `air()`).

const ENTRY_PREFIX: String = "Entry_"
const START: StringName = &"start"
const ENEMY_PREFIX: String = "EnemySpawn"
## How far from their character someone who joins mid-room appears, in metres.
const BESIDE_NPC: float = 2.0

@export var room_id: StringName
## The enemy markers that get a sergeant instead of a crusader.
@export var sergeant_spawns: Array[StringName] = []
## Who stands at an enemy marker, by marker name: a kind of `Encounter.KINDS` (`&"crusader"`,
## `&"sergeant"`…); a marker not named here holds a crusader, or a sergeant when in `sergeant_spawns`.
@export var spawn_kinds: Dictionary = {}  # StringName marker -> StringName kind
## The health the enemy at a marker has in place of its kind's own, by marker name: a kind made
## sturdier where a room's fight asks it (the gallery's men-at-arms, under the crossbows). A tired guard
## tires from it (`Unit.tire()`).
@export var spawn_health: Dictionary = {}  # StringName marker -> int
## The melee blow of the enemy spawned at a marker, by marker name, in place of its kind's: lighter where a
## kind is met again as something less (the first lock's Blood-Forged, mortal now, not the prologue's).
## A tired guard tires from it (`Unit.tire()`).
@export var spawn_blow: Dictionary = {}  # StringName marker -> int
## What the enemy at a marker wears in place of its kind's own dress, by marker name.
@export var spawn_dresses: Dictionary = {}  # StringName marker -> Dress
## The enemy markers whose enemies wait for the story to start their fight (`Encounter.wake()`), by
## marker name, which is also the enemy's name in a conversation's calls.
@export var staged_spawns: Array[StringName] = []
## The enemy markers that stand in niches (the hall's wardens, statues until woken): off the walkable
## floor, a step from it.
@export var niche_spawns: Array[StringName] = []
## Enemy markers that hold their enemy only while a story flag is set, by marker name: the boy who was
## sent to the gate stands there only if he was (`&"EnemySpawnBoy": &"boy_at_gate"`).
@export var spawn_if: Dictionary = {}  # StringName marker -> StringName flag
## Enemy markers that hold no enemy once a story flag is set, by marker name: a fight the story has
## put behind the party is not fought again on a reload.
@export var spawn_unless: Dictionary = {}  # StringName marker -> StringName flag
## The walkable floor inside the walls, in the room's own x and z (a `Rect2`'s y is z): the camera
## keeps its focus inside it. Without area the camera is not held in.
@export var floor_rect: Rect2 = Rect2()
## How close the camera's focus may come to the wall at the top of the screen, as
## `CameraRig.far_fraction`: under the rig's 0.5 where that wall is worth seeing whole (the haven's
## horseshoe arches).
@export_range(0.0, 1.0) var camera_far_fraction: float = 0.5
## How far the camera stands from its focus on entering the room, in metres, as `CameraRig.distance`
## (the wheel still zooms from there); 0 keeps the camera's own distance. A street sets it so that the
## row of fronts across the street is seen whole.
@export_range(0.0, 60.0) var camera_distance: float = 0.0
## How far the camera's focus is carried ahead of the unit it follows, toward the top of the screen, in
## metres, as `CameraRig.look_ahead`; then held inside the floor as ever.
@export_range(0.0, 4.0) var camera_look_ahead: float = 0.0
## From this fall of Álvar's here on, its guard comes back tired (`Main.guard_strength()`); 0 for the
## game's own, `Main.TIRING_FROM_FALL` (the second). The Cave's rooms tire from the first.
@export_range(0, 9) var tires_from_fall: int = 0
## The share of its strength the guard here loses at each tiring fall; 0 for the game's own,
## `Main.TIRING_STEP` (a fifth). The first lock's tires faster (balance rows L3, L4: a party of two
## that falls is through at the second fall).
@export_range(0.0, 0.6) var tiring_step: float = 0.0
## The notice after a fall here, once its enemies come back tired; empty for the game's own
## ("The guard is tiring.", `Main.TIRING_NOTICE`). English source text, translated when shown.
@export var tiring_notice: String = ""
## Whether a fall restarts the room whole: a checkpoint taken inside it (a conversation's end) keeps the
## health and Blood the party entered it with (`Main.checkpoint()`), so a fall comes back to the room as
## it was entered, not to a hurt Álvar against whole enemies. Set by the streets' generator.
@export var fall_restarts_whole: bool = false
## Whether the story rests here for now: the room the story's last built, where the closing card says
## so, once, when its fight is over (at once, for a room without one) and `rests_after` is set.
@export var story_rests: bool = false
## With `story_rests`, a story flag that must be set too (the last conversation's); empty for none.
@export var rests_after: StringName = &""
## With `story_rests`, shown on coming back here once the closing card has been seen; empty for the
## game's own (`Main.REST_NOTICE`). English source text, translated when shown.
@export var rest_notice: String = ""
## With `story_rests`, the closing card's line on how to go on; empty for the card's own
## (`ClosingCard.HINT`). English source text, translated when shown.
@export var closing_hint: String = ""
## The Blood a feed on any enemy of this room gives, whatever its kind's own (`Unit.feed_value`), for
## a place where the Blood runs short; −1 leaves each kind its own. An enemy that gives none
## (`Unit.gives_blood` false) still gives none.
@export var enemy_feed_value: int = -1
## Whether the room remembers who fell (the Cave's rooms, whose fights come one after another): each
## time it goes quiet after a fight (no enemy awake; those waiting for the story do not count), each
## fallen enemy's marker is kept in the save and holds no enemy again, so a fight won stays won through
## leaving, a reload, or a fall in a later fight of the room; the room counts as cleared whenever no
## enemy is awake (`Encounter`). Off, the room keeps the vault's rule: its whole guard comes back until
## all of it has fallen at once.
@export var remembers_fallen: bool = false
## Seconds the room's fight lasts at most: a fight with a clock (`Encounter`), won when the clock runs
## out with enemies still standing; 0 for a fight without one. The clock runs only while the fight is
## live (an enemy awake, the fight not over) and the world is not held, and is saved nowhere.
@export var fight_clock: float = 0.0
## The enemy marker of the fight's centre, whose fall wins the fight at once, whatever stands besides
## (`Encounter`); empty for none.
@export var fight_centre: StringName = &""
## The marker where a party member standing out of the room's fight stands (`SceneRunner.stand_out()`):
## a fall or a reload mid-fight sets him there again, aside; empty for where the entry puts him.
@export var aside_mark: StringName = &""
## What the HUD says once the room's fight is over; empty for the game's own ("The vault is quiet",
## `Hud.VAULT_QUIET`). English source text, translated when shown.
@export var cleared_notice: String = ""


## The entry called `entry_name`; `Entry_start`, with a warning, when the room has no such entry; null,
## with an error, when the room has no `Entry_start` either.
func entry(entry_name: StringName) -> Marker3D:
	var found := get_node_or_null(NodePath(ENTRY_PREFIX + entry_name)) as Marker3D
	if found != null:
		return found
	var start := get_node_or_null(NodePath(ENTRY_PREFIX + START)) as Marker3D
	if start == null:
		push_error("Room %s has no %s%s (asked for entry %s); the party arrives at the room's origin"
				% [room_id, ENTRY_PREFIX, START, entry_name])
		return null
	push_warning("Room %s has no entry %s; arriving at %s instead" % [room_id, entry_name, START])
	return start


## Where the companion `index` (1 or 2) stands on arriving at `at_entry`: its `Companion<index>`
## marker, or, with an error, the entry itself when it has none.
func companion_marker(at_entry: Marker3D, index: int) -> Node3D:
	var found := at_entry.get_node_or_null(NodePath("Companion%d" % index)) as Node3D
	if found == null:
		push_error("Entry %s of room %s has no Companion%d; that companion arrives at the entry"
				% [at_entry.name, room_id, index])
		return at_entry
	return found


## Where a follower stands on arriving at `at_entry`: its `Follower` marker; null when it has none.
func follower_marker(at_entry: Marker3D) -> Node3D:
	return at_entry.get_node_or_null(^"Follower") as Node3D if at_entry != null else null


## Where someone named `display_name` who joins the party mid-room stands: `BESIDE_NPC` metres from the
## shown character whose `Npc.label` is `display_name`, toward the room's centre (its origin), or toward
## +Z when the character stands at the centre, on the navmesh; at `fallback` when no shown character
## has that label.
func arrival_point(display_name: String, fallback: Node3D) -> Vector3:
	for npc: Npc in npcs():
		# Both are the untranslated source text; never compare what `tr()` gives.
		if not npc.visible or npc.label != display_name:
			continue
		var from: Vector3 = npc.global_position
		var toward := Vector3(global_position.x - from.x, 0.0, global_position.z - from.z)
		var direction: Vector3 = toward.normalized() if toward.length() > 0.01 else Vector3.BACK
		var spot: Vector3 = from + direction * BESIDE_NPC
		var map: RID = get_world_3d().navigation_map
		if NavigationServer3D.map_get_iteration_id(map) == 0:
			return spot
		return NavigationServer3D.map_get_closest_point(map, spot)
	return fallback.global_position


## `floor_rect` in world x and z. Rooms are placed without turning, so only the room's position counts.
func floor_bounds() -> Rect2:
	return Rect2(floor_rect.position + Vector2(global_position.x, global_position.z), floor_rect.size)


## What moves in the room's air: its `Lights` node, holding the real-time lights with their flicker and
## the particles (the embers) that rise from them; null in a room without one. It stops with the
## world on a pause; see `WorldHold`.
func air() -> Node3D:
	return get_node_or_null(^"Lights") as Node3D


## The characters to talk to that are children of the room, in scene order.
func npcs() -> Array[Npc]:
	var found: Array[Npc] = []
	for child: Node in get_children():
		if child is Npc:
			found.append(child)
	return found


## Whether the enemy marker `marker_name` holds its enemy with the flags of `state` (`spawn_if`,
## `spawn_unless`).
func holds_enemy(marker_name: StringName, state: GameState) -> bool:
	if spawn_if.has(marker_name) and not state.has_flag(StringName(spawn_if[marker_name])):
		return false
	return not (spawn_unless.has(marker_name) and state.has_flag(StringName(spawn_unless[marker_name])))


## The enemy markers, in scene order.
func enemy_markers() -> Array[Marker3D]:
	var markers: Array[Marker3D] = []
	for child: Node in get_children():
		if child is Marker3D and child.name.begins_with(ENEMY_PREFIX):
			markers.append(child)
	return markers
