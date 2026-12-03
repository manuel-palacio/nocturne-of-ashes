extends SceneTree
## Captures frames of the last lock's systems in their test room (`tests/fixtures/lock_room.tscn`), as
## the game's camera shows them at the default turn, into `build/shots/`, for judging what they show
## before the real room, figures and lines exist:
##
##     godot --path . -s tools/rooms/lock_frames.gd
##
## `lock-stilled.png` (Zahra stilled by the stand-in lieutenant, her bar wide with her name),
## `lock-tell.png` (the lieutenant announcing her Baleful Eye), `lock-sinew.png` (her Iron Sinew on),
## `lock-clock.png` (the clock's glow on a stand-in stone, two thirds run), `lock-aside.png` (Gonzalo
## standing out, his panel dimmed), `lock-drop.png` and `lock-dust.png` (a block falling, then its dust),
## `lock-end-en.png` and `lock-end-es.png` (the closing screen). It draws, so it needs a window (not
## `--headless`).

const OUT: String = "res://build/shots/"
const ROOM: PackedScene = preload("res://tests/fixtures/lock_room.tscn")
const RITE_ENEMY: PackedScene = preload("res://tests/fixtures/units/rite_enemy.tscn")

var _main: Main


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size = Vector2i(1280, 720)
	await _boot()
	var runner := _main.find_child("SceneRunner", true, false) as SceneRunner
	var encounter := _main.find_child("Encounter", true, false) as Encounter
	var alvar: Unit = _main.player
	var zahra: Unit = _member(&"zahra")
	var gonzalo: Unit = _member(&"gonzalo")
	for member: Unit in _main.party:
		(member.get_node("Brain") as CombatBrain).enabled = false
	alvar.global_position = Vector3(-1.5, 0, -3)
	zahra.global_position = Vector3(0.5, 0, -2.2)
	gonzalo.global_position = Vector3(-2.5, 0, -4.5)
	var her: Unit = RITE_ENEMY.instantiate()
	_main.find_child("Units", true, false).add_child(her)
	her.global_position = Vector3(1.0, 0, -0.2)
	her.face(zahra.global_position)
	(her.get_node("Brain") as CombatBrain).aggro_radius = 0.0
	encounter.enemies.append(her)
	her.take_hit(60)
	_main.rig.snap_to_target()
	await _frames(20)
	var gifts: GiftUser = her.get_node("Gifts")
	var brain: RiteBrain = her.get_node("Brain")
	# The tell: her Eye announced at Zahra, held so the frame shows it.
	gifts.announce(brain.eye_index(), zahra, 30.0)
	await _frames(12)
	await _save("lock-tell")
	gifts._announced = -1
	gifts.use(brain.eye_index(), zahra)
	await _frames(20)
	await _save("lock-stilled")
	gifts.use(brain.sinew_index())
	await _frames(12)
	await _save("lock-sinew")
	her.take_hit(5, alvar)
	her.remove_effect(&"iron_sinew")
	# The clock: the fight woken, two thirds run, on a stone in view.
	encounter.wake([&"EnemySpawnCentre", &"EnemySpawnGuard"])
	for enemy: Unit in encounter.enemies:
		(enemy.get_node("Brain") as CombatBrain).enabled = false
	encounter._clock_run = encounter.room_clock() * 0.66
	alvar.global_position = Vector3(0.5, 0, 1.5)
	_main.rig.snap_to_target()
	await _frames(20)
	await _save("lock-clock")
	# Gonzalo standing out, at the room's far side.
	alvar.global_position = Vector3(-1.5, 0, -3)
	gonzalo.global_position = Vector3(-4, 0, -4)
	runner.stand_out("gonzalo", true)
	_main.rig.snap_to_target()
	await _frames(20)
	await _save("lock-aside")
	# A block falling, then its dust.
	alvar.global_position = Vector3(4.5, 0, 4.5)
	_main.rig.snap_to_target()
	await _frames(10)
	runner.drop("Fall_Block1", "Landing_Block1", 1.2)
	await _seconds(0.75)
	await _save("lock-drop")
	await _seconds(0.6)
	await _save("lock-dust")
	# The closing screen, in both languages.
	runner.end_story()
	runner.conversation_ended()
	await _frames(20)
	await _save("lock-end-en")
	Language.apply("es")
	await _frames(10)
	await _save("lock-end-es")
	_main.store.clear()
	_main.store.forget_finished()
	quit(0)


func _boot() -> void:
	var state := GameState.fragua_beginning()
	state.join(&"zahra")
	state.join(&"gonzalo")
	state.room = &"lock_test"
	_main = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	_main.rooms.merge({&"lock_test": ROOM})
	_main.show_title = false
	_main.opening_enabled = false
	_main.store = SaveStore.new()
	_main.store.path = "user://lock_frames.json"
	_main.store.clear()
	_main.state = state
	root.add_child(_main)
	await _frames(40)


func _member(id: StringName) -> Unit:
	for member: Unit in _main.party:
		if member.member_id == id:
			return member
	return null


func _frames(count: int) -> void:
	for frame: int in count:
		await process_frame


func _seconds(seconds: float) -> void:
	var begun: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - begun < seconds * 1000.0:
		await process_frame


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var out: String = OUT + name + ".png"
	image.save_png(ProjectSettings.globalize_path(out))
	print("saved %s" % out)
