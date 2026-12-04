extends SceneTree
## Captures frames of who stands at the well of the first lock, in the room, from the game's camera, into
## `build/shots/`: Doña Sancha among the four Blood-Forged with the party, at the default turn and a
## quarter turn (`lock-cast-fight-<turn>`); her Rite's tell, the Baleful Eye announced at Zahra
## (`lock-cast-tell`), her heavy blow wound up at Álvar at three moments of the wind-up
## (`lock-cast-windup-<n>`), her Iron Sinew on (`lock-cast-sinew`); Elena kneeling at the ninth seal with
## the casket open on the kerb, at two turns and from nearer (`lock-cast-kneel-<turn>`,
## `lock-cast-kneel-near`); the ninth seal's sign at nothing, half and full of the clock, at two turns
## (`lock-cast-seal-<share>-<turn>`); Elena with the shut casket by the conduit's arch
## (`lock-cast-arch`); Gonzalo standing aside in his recess at the default turn and the opposite one
## (`lock-cast-aside-<turn>`); and the hall's last door shut, as the hall's look tests see it
## (`lock-cast-door-shut`). It draws, so it needs a window (not `--headless`):
##
##     godot --path . -s tools/rooms/lock_cast_frames.gd

const OUT: String = "res://build/shots/"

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
	# Elena's talk and Sancha's said: the room's story stands still, and nobody is walked into a talk.
	state.set_flag(LastLock.WELL_SPOKEN)
	state.set_flag(LastLock.SANCHA_SPOKE)
	await _boot(state)
	var runner := _main.find_child("SceneRunner", true, false) as SceneRunner
	var encounter := _main.find_child("Encounter", true, false) as Encounter
	_still()
	await runner.keep_in_place("elena", "Place_Seal", "kneel")
	await _frames(10)
	_still()
	var seal: Vector3 = _mark("Seal9")
	# Elena at her task, at two turns, and nearer.
	for turn: int in 2:
		await _party_at(seal + Vector3(0, 0, 2.2))
		await _save("lock-cast-kneel-%d" % turn)
		_main.rig.rotate_by(PI / 2)
	_main.rig.rotation.y = 0.0
	var distance: float = _main.rig.distance
	_main.rig.distance = 14.0
	await _party_at(Vector3(-0.4, 0, 5.0))
	await _save("lock-cast-kneel-near")
	_main.rig.distance = distance
	# The ninth seal's sign as the clock runs, at two turns.
	for turn: int in 2:
		for share: float in [0.0, 0.5, 1.0]:
			encounter._clock_run = encounter.room_clock() * share
			await _party_at(Vector3(0, 0, 4.8))
			await _save("lock-cast-seal-%d-%d" % [roundi(share * 100), turn])
		_main.rig.rotate_by(PI / 2)
	_main.rig.rotation.y = 0.0
	encounter._clock_run = 0.0
	# Sancha and the four with the party on the fight's ground, at two turns: woken, so their marks show,
	# their brains then stilled; the clock held at nothing.
	var names: Array[StringName] = [&"EnemySpawnSancha", &"EnemySpawnForged1", &"EnemySpawnForged2", &"EnemySpawnForged3",
			&"EnemySpawnForged4"]
	encounter.wake(names)
	await _frames(2)
	_still()
	var her: Unit = encounter.enemy_named(&"EnemySpawnSancha")
	var forged: Array[Unit] = []
	for k: int in 4:
		forged.append(encounter.enemy_named(StringName("EnemySpawnForged%d" % (k + 1))))
	var places: Array[Vector3] = [Vector3(-1.2, 0, 4.4), Vector3(1.4, 0, 4.3), Vector3(0.1, 0, 4.9)]
	for i: int in _main.party.size():
		_main.party[i].global_position = places[i]
	her.global_position = Vector3(0.3, 0, 6.4)
	her.face(Vector3(0, 0, 5))
	var spots: Array[Vector3] = [Vector3(-2.4, 0, 5.8), Vector3(2.6, 0, 5.6), Vector3(-1.4, 0, 7.1), Vector3(1.9, 0, 7.2)]
	for k: int in 4:
		forged[k].global_position = spots[k]
		forged[k].face(Vector3(0, 0, 5))
	_still()
	encounter._clock_run = 0.0
	for turn: int in [0, 1]:
		_main.rig.rotation.y = turn * PI / 2
		_main.rig.snap_to_target()
		await _frames(20)
		await _save("lock-cast-fight-%d" % turn)
	_main.rig.rotation.y = 0.0
	_main.rig.snap_to_target()
	# Gonzalo standing aside in his recess during the fight, at the default turn and the opposite one.
	var gonzalo: Unit = _main.party[2]
	var aside_place: Vector3 = _mark("Mark_GonzaloAside")
	gonzalo.global_position = aside_place
	gonzalo.face(Vector3(0, 0, 0))
	runner.stand_out("gonzalo", true)
	for turn: int in [0, 2]:
		_main.rig.rotation.y = turn * PI / 2
		_main.rig.snap_to_target()
		await _frames(20)
		await _save("lock-cast-aside-%d" % turn)
	runner.stand_out("gonzalo", false)
	gonzalo.global_position = places[2]
	_main.rig.rotation.y = 0.0
	_main.rig.snap_to_target()
	# Her tell: the Baleful Eye announced at Zahra.
	var gifts := her.get_node("Gifts") as GiftUser
	var brain := her.get_node("Brain") as RiteBrain
	var zahra: Unit = _main.party[1]
	gifts.announce(brain.eye_index(), zahra, brain.tell_time)
	await _frames(6)
	await _save("lock-cast-tell")
	await _seconds(brain.tell_time + 0.3)
	# Her Iron Sinew on.
	gifts.reset_cooldowns()
	gifts.use(brain.sinew_index())
	await _seconds(0.9)
	await _save("lock-cast-sinew")
	# Her heavy blow wound up at Álvar, stood before her: the start, the middle and the end of the wind-up.
	_main.player.global_position = her.global_position + Vector3(-1.2, 0, -0.3)
	her.face(_main.player.global_position)
	_main.rig.snap_to_target()
	await _frames(10)
	var melee := her.get_node("Melee") as MeleeAttack
	melee.try_hit(_main.player)
	for n: int in 3:
		await _seconds(melee.windup / 3.0 - 0.02)
		await _save("lock-cast-windup-%d" % n)
	# Elena let go, the shut casket in her hand, under the conduit's arch.
	runner.release_place("elena")
	await _frames(3)
	var elena: Follower = _main.followers()[0]
	(elena.get_node("Brain") as CombatBrain).enabled = false
	for k: int in 4:
		forged[k].global_position = Vector3(k, -50, 30)
	her.global_position = Vector3(0, -50, 34)
	elena.global_position = _mark("Mark_Conduit") + Vector3(0.4, 0, -0.4)
	elena.face(_mark("Mark_Talk3"))
	(elena.get_node("Visual") as UnitVisual).posed = &"talk"
	await _party_at(_mark("Mark_Conduit") + Vector3(-0.6, 0, 2.0))
	await _save("lock-cast-arch")
	# The hall's last door, shut, as on the live site.
	_main.queue_free()
	await _frames(3)
	await _boot(PageBoot.at_the_last_door())
	_still()
	await _party_at(_mark("Mark_Door") + Vector3(0, 0, 1.5))
	await _save("lock-cast-door-shut")
	_main.store.clear()
	quit(0)


func _boot(state: GameState) -> void:
	_main = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	_main.show_title = false
	_main.opening_enabled = false
	_main.store = SaveStore.new()
	_main.store.path = "user://lock_cast_frames.json"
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


## Álvar at `at`, his companions a step behind, the camera on him.
func _party_at(at: Vector3) -> void:
	var places: Array[Vector3] = [Vector3.ZERO, Vector3(-0.8, 0, 0.9), Vector3(0.8, 0, 0.9)]
	for i: int in _main.party.size():
		_main.party[i].global_position = at + places[i].rotated(Vector3.UP, _main.rig.rotation.y)
		_main.party[i].velocity = Vector3.ZERO
	_main.rig.snap_to_target()
	await _frames(20)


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
