extends SceneTree
## Captures frames of the well of the first lock from the game's camera into `build/shots/`, and measures
## what a frame draws there with the largest cast the last lock puts in it (the party, Elena, the named
## enemy and four Blood-Forged), for judging the room before its story is staged:
##
##     godot --path . -s tools/rooms/lock_room_frames.gd
##
## `lock-room-entry-<turn>` (from the way in, four turns), `lock-room-ring-<turn>` (the ring from the
## fight's ground on the camera's side, four turns), `lock-room-arch-<turn>` (the conduit's mouth from
## before it, four turns), `lock-room-aside` (the recess), `lock-room-seal-half` and `-full` (the ninth
## seal's sign at half and full clock), `lock-room-cast` (everyone on the fight's ground; the drawn
## primitives printed), `lock-room-crack`, `lock-room-fall` and `lock-room-dust` (a kerb stone cracking,
## a rib falling, its dust), and `lock-room-door-open` (the hall's last door, its leaves open). The named
## enemy is Task 1's stand-in (`tests/fixtures/units/rite_enemy.tscn`); Elena is her own figure, kneeling
## (`sit`) at the ninth seal. It draws, so it needs a window (not `--headless`).

const OUT: String = "res://build/shots/"
const RITE_ENEMY: String = "res://tests/fixtures/units/rite_enemy.tscn"

var _main: Main


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size = Vector2i(1280, 720)
	var state: GameState = PageBoot.haven_finished()
	state.set_flag(&"vault_cleared")
	state.follow(&"elena")
	state.room = &"first_lock"
	state.entry = &"start"
	await _boot(state)
	var runner := _main.find_child("SceneRunner", true, false) as SceneRunner
	var encounter := _main.find_child("Encounter", true, false) as Encounter
	_still()
	await runner.keep_in_place("elena", "Place_Seal", "sit")
	await _frames(10)
	_still()
	for turn: int in 4:
		await _at(_mark("Entry_start"), "lock-room-entry-%d" % turn)
		var look := Vector3(-sin(_main.rig.rotation.y), 0, -cos(_main.rig.rotation.y))
		await _at(-look * 4.6, "lock-room-ring-%d" % turn)
		await _at(Vector3(0, 0, -6.0), "lock-room-arch-%d" % turn)
		_main.rig.rotate_by(PI / 2)
	await _at(_mark("Mark_GonzaloAside"), "lock-room-aside")
	# The ninth seal's sign as the clock runs.
	encounter._clock_run = encounter.room_clock() * 0.5
	await _at(Vector3(0, 0, 4.6), "lock-room-seal-half")
	encounter._clock_run = encounter.room_clock()
	await _at(Vector3(0, 0, 4.6), "lock-room-seal-full")
	var fill := _main.room.find_child("Seal9Fill", true, false) as FightClockGlow
	var sign := fill.get_node(fill.mesh) as MeshInstance3D
	print("lock_room_frames: the ninth seal shows %.2f of its fill, energy %.2f" % [fill.shown_progress(),
			(sign.get_active_material(0) as StandardMaterial3D).emission_energy_multiplier])
	encounter._clock_run = 0.0
	# The largest cast: the party on the fight's ground, Elena at the seal, the named enemy and four
	# Blood-Forged among them.
	var sergeant: Unit = encounter.enemy_named(&"EnemySpawnSancha")
	var her: Unit = (load(RITE_ENEMY) as PackedScene).instantiate()
	(her.get_node("Brain") as CombatBrain).enabled = false
	_main.find_child("Units", true, false).add_child(her)
	if sergeant != null:
		sergeant.global_position = Vector3(0, -50, 30)
	var places: Array[Vector3] = [Vector3(-1.0, 0, 5.2), Vector3(1.2, 0, 4.9), Vector3(0.2, 0, 6.3)]
	for i: int in _main.party.size():
		_main.party[i].global_position = places[i]
	her.global_position = Vector3(0, 0, 7.6)
	her.face(Vector3(0, 0, 5))
	var k: int = 0
	for at: Vector3 in [Vector3(-2.2, 0, 6.8), Vector3(2.4, 0, 6.6), Vector3(-1.6, 0, 7.9), Vector3(1.8, 0, 8.0)]:
		k += 1
		var forged: Unit = encounter.enemy_named(StringName("EnemySpawnForged%d" % k))
		forged.global_position = at
		forged.face(Vector3(0, 0, 5))
	_still()
	var most: int = 0
	for turn: int in 4:
		_main.rig.snap_to_target()
		for frame: int in 20:
			await process_frame
			most = maxi(most, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		if turn == 0:
			await _save("lock-room-cast")
		_main.rig.rotate_by(PI / 2)
	print("lock_room_frames: the largest cast on the fight's ground draws at most %d primitives a frame" % most)
	# The collapse's pieces: a kerb stone cracks, a rib falls, its dust.
	for i: int in _main.party.size():
		_main.party[i].global_position = places[i] - Vector3(0, 0, 9.0)
	her.global_position = Vector3(0, -50, 30)
	for n: int in 4:
		encounter.enemy_named(StringName("EnemySpawnForged%d" % (n + 1))).global_position = Vector3(n, -50, 30)
	_main.player.global_position = Vector3(0, 0, 4.4)
	_main.rig.snap_to_target()
	await _frames(20)
	runner.crack("Kerb1")
	await _frames(8)
	await _save("lock-room-crack")
	_main.player.global_position = Vector3(0, 0, -4.4)
	_main.rig.snap_to_target()
	await _frames(20)
	runner.drop("Fall2", "Landing_Fall2", 1.2)
	await _seconds(0.8)
	await _save("lock-room-fall")
	await _seconds(0.55)
	await _save("lock-room-dust")
	# The hall's last door, opened by the story.
	var hall: GameState = PageBoot.at_the_last_door()
	for flag: StringName in [&"cave_stair_spoken", &"captain_spoke", &"zahra_spoke_of_his_men", CaveDescent.LAST_DOOR_OPEN]:
		hall.set_flag(flag)
	_main.queue_free()
	await _frames(3)
	await _boot(hall)
	_main.hud.hide_closing()
	_still()
	await _at(_mark("Mark_Door") + Vector3(0, 0, 1.5), "lock-room-door-open")
	_main.store.clear()
	quit(0)


func _boot(state: GameState) -> void:
	_main = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	_main.show_title = false
	_main.opening_enabled = false
	_main.store = SaveStore.new()
	_main.store.path = "user://lock_room_frames.json"
	_main.store.clear()
	_main.state = state
	root.add_child(_main)
	await _frames(40)


func _still() -> void:
	for unit: Node in get_nodes_in_group(&"units"):
		var brain: Node = unit.get_node_or_null("Brain")
		if brain != null:
			brain.set(&"enabled", false)
		if unit is Unit:
			(unit as Unit).velocity = Vector3.ZERO


func _mark(path: String) -> Vector3:
	return (_main.room.find_child(path, true, false) as Node3D).global_position


## Álvar at `at`, his companions a step behind, the camera on him; then the frame.
func _at(at: Vector3, frame_name: String) -> void:
	var places: Array[Vector3] = [Vector3.ZERO, Vector3(-0.8, 0, 0.9), Vector3(0.8, 0, 0.9)]
	for i: int in _main.party.size():
		_main.party[i].global_position = at + places[i].rotated(Vector3.UP, _main.rig.rotation.y)
		_main.party[i].velocity = Vector3.ZERO
	_main.rig.snap_to_target()
	await _frames(20)
	await _save(frame_name)


func _frames(count: int) -> void:
	for frame: int in count:
		await process_frame


func _seconds(seconds: float) -> void:
	var begun: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - begun < seconds * 1000.0:
		await process_frame


func _save(frame_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var out: String = OUT + frame_name + ".png"
	image.save_png(ProjectSettings.globalize_path(out))
	print("saved %s" % out)
