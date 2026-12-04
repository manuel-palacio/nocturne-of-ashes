class_name ShaderWarmup
extends Node
## Draws the rooms off screen while the title is up, a few kinds of thing a frame, so that their
## shaders are compiled then and not on the game's first frame. The Compatibility renderer compiles a
## shader the first time something is drawn with it, and a browser's WebGL can hold the page for a
## second for each program it links (Firefox does), so a room drawn whole took over nine seconds in a
## single frame there. Spread over frames, the title is drawn and takes clicks and keys between them.
##
## Each room gets its own small `SubViewport` with a world of its own, seen from above, with a
## selection ring (the marks have their shader too). At first only the ring shows, then, a frame each,
## the room's built pieces (those with normal maps, the stone kit, then the rest, such as the flames),
## its lights' shadows, its people, and its sparks, embers and dust, each kind drawn with the shaders the
## kinds before it already compiled. A shader's first use still costs about two seconds in Firefox,
## one for each of the two programs the renderer links for it at once; that is the longest frame.
## The frame after the last kind, the view is freed and the next room's is added. `finished` is
## emitted after the last room; `stop()` frees whatever is left without it. Either way `ended` follows,
## once. Nothing of it stays in the game's world. Each frame that draws something new is a step,
## `STEPS_PER_ROOM` a room, and `stepped` counts them, so the title can show the work advancing.

## Emitted once every room given to `start()` has been drawn whole.
signal finished
## Emitted once the warmup is over, whether it finished or was stopped.
signal ended
## Emitted after each step drawn: `done` of the `total` steps of every room given to `start()`.
signal stepped(done: int, total: int)

## Frames the title is drawn on before the first room is, so it shows before the work starts.
const TITLE_FRAMES: int = 10
## The off-screen view's size in pixels; the shaders compiled do not depend on it.
const VIEW_SIZE: Vector2i = Vector2i(320, 180)
## The view looks down at the room's middle from this far, at the game camera's pitch, wide enough
## to hold every room.
const VIEW_DISTANCE: float = 40.0
const VIEW_PITCH_DEGREES: float = 57.0
const VIEW_SIZE_METRES: float = 34.0

## What a room shows, a step at a time, after the frame with only the ring.
enum Step { KIT, PIECES, SHADOWS, PEOPLE, AIR, DONE }
## Steps drawn for each room: the frame with only the ring, then one for each `Step` before `DONE`.
const STEPS_PER_ROOM: int = 1 + Step.DONE

## When set, the warm-up draws only while this answers true (the game behind it: while its world is
## held); otherwise it waits, its view not drawn. Unset, it always draws (behind the title). Set it
## after `start()`, which clears it.
var only_while: Callable = Callable()
## Loads a room given by path when its turn comes, answering its `PackedScene`; unset, `load()`. The
## game sets its own (`Main._scene_of`), which keeps what it loads for the room's door.
var load_scene: Callable = Callable()

## The rooms still to be drawn: scenes, or scenes' paths, loaded only when their turn comes.
var _waiting: Array = []
## The path of the room being drawn now; "" with none.
var _drawing: String = ""
var _title_frames: int = 0
var _warming: bool = false
## Steps drawn so far, of `_total`.
var _done: int = 0
var _total: int = 0
var _view: SubViewport
var _step: Step = Step.DONE
## The room's drawn things by kind, hidden until their step, and its lights that cast shadows.
var _kit: Array[GeometryInstance3D] = []
var _pieces: Array[GeometryInstance3D] = []
var _people: Array[GeometryInstance3D] = []
var _air: Array[GeometryInstance3D] = []
var _shadowed: Array[Light3D] = []


func _ready() -> void:
	set_process(_warming)


## Draws each of `rooms` (a `PackedScene`, or a scene's path, loaded only when its turn comes) in
## turn, after `TITLE_FRAMES` frames, in place of any warmup still going.
func start(rooms: Array) -> void:
	stop()
	_waiting = rooms.duplicate()
	_title_frames = TITLE_FRAMES
	_done = 0
	_total = rooms.size() * STEPS_PER_ROOM
	_warming = true
	set_process(true)


## Frees the room being drawn, if any, and draws no more; `finished` is not emitted, `ended` is if it
## was warming.
func stop() -> void:
	var was_warming: bool = _warming
	_halt()
	if was_warming:
		ended.emit()


## True until every room given to `start()` has been drawn, or `stop()`.
func is_warming() -> bool:
	return _warming


## The view drawing a room now, if any.
func view() -> SubViewport:
	return _view


## Goes on behind the game: from now on draws only while `allowed` answers true (`only_while`), and
## not before `TITLE_FRAMES` frames have passed, so the game's own first frames come first.
func go_on_behind(allowed: Callable) -> void:
	only_while = allowed
	_title_frames = TITLE_FRAMES


## Takes `room` (a scene or its path) out of the rooms still to be drawn, as the game is drawing it
## itself now.
func drop(room: Variant) -> void:
	var path: String = _path_of(room)
	for waiting: Variant in _waiting:
		if _path_of(waiting) == path:
			_waiting.erase(waiting)
			_total -= STEPS_PER_ROOM
			return


## Draws `room` (a scene or its path) next, before the other rooms still to be drawn: a Continue into
## it waits for it (`Main`). Nothing changes for a room not waiting.
func first(room: Variant) -> void:
	var path: String = _path_of(room)
	for waiting: Variant in _waiting:
		if _path_of(waiting) == path:
			_waiting.erase(waiting)
			_waiting.push_front(waiting)
			return


## Whether `room` (a scene or its path) is still to be drawn whole: waiting, or being drawn now.
func is_cold(room: Variant) -> bool:
	var path: String = _path_of(room)
	if _drawing == path:
		return true
	for waiting: Variant in _waiting:
		if _path_of(waiting) == path:
			return true
	return false


## The path of `room`, a scene or a path.
static func _path_of(room: Variant) -> String:
	return room if room is String else (room as PackedScene).resource_path


func _process(_delta: float) -> void:
	if only_while.is_valid() and not only_while.call():
		if _view != null:
			_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if _view != null:
		_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# What was shown in the last frame has been drawn at its end (the engine draws after processing).
	if _title_frames > 0:
		_title_frames -= 1
		return
	if _view != null and _step != Step.DONE:
		_show(_step)
		_step = (_step + 1) as Step
		_count_step()
		return
	_free_view()
	_drawing = ""
	if _waiting.is_empty():
		_halt()
		finished.emit()
		ended.emit()
		return
	_view = _make_view()
	add_child(_view)
	# In the tree first, so that the room's people have dressed by the time they are sorted.
	var next: Variant = _waiting.pop_front()
	_drawing = _path_of(next)
	var scene: PackedScene
	if next is String:
		scene = load_scene.call(next) if load_scene.is_valid() else load(next) as PackedScene
	else:
		scene = next as PackedScene
	_fill(_view, scene)
	_step = Step.KIT
	_count_step()


func _count_step() -> void:
	_done += 1
	stepped.emit(_done, _total)


func _show(step: Step) -> void:
	match step:
		Step.KIT:
			_reveal(_kit)
		Step.PIECES:
			_reveal(_pieces)
		Step.SHADOWS:
			for light: Light3D in _shadowed:
				light.shadow_enabled = true
		Step.PEOPLE:
			_reveal(_people)
		Step.AIR:
			_reveal(_air)


func _reveal(things: Array[GeometryInstance3D]) -> void:
	for thing: GeometryInstance3D in things:
		if is_instance_valid(thing):
			thing.visible = true


## An empty view, with a world of its own, a camera over a room's middle and a ring.
func _make_view() -> SubViewport:
	var view := SubViewport.new()
	view.name = &"WarmupView"
	view.size = VIEW_SIZE
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.add_child(FloorRing.new())
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = VIEW_SIZE_METRES
	camera.far = VIEW_DISTANCE * 2.0
	var pitch: float = deg_to_rad(VIEW_PITCH_DEGREES)
	camera.position = Vector3(0.0, sin(pitch), cos(pitch)) * VIEW_DISTANCE
	camera.rotation = Vector3(-pitch, 0.0, 0.0)
	camera.current = true
	view.add_child(camera)
	return view


## Puts `room` in `view` with only the ring showing: everything the room draws is hidden and sorted
## by kind, and its lights cast no shadows yet.
func _fill(view: SubViewport, room: PackedScene) -> void:
	var instance: Node = room.instantiate()
	view.add_child(instance)
	view.move_child(instance, 0)
	# Its doors and people are drawn, never used: out of the game's interactables, and still.
	for node: Node in instance.find_children("*", "Interactable", true, false):
		node.remove_from_group(&"interactables")
		node.process_mode = Node.PROCESS_MODE_DISABLED
	# What a scene shows in its place at a moment, hidden till then, is drawn too and held so, under the
	# room's lights: a stone's cracked twin (`SceneRunner.crack()`, `<piece>Cracked`) and a piece shown
	# while a place is kept (`ShownWhileKept`, the casket set down open). Its first sight in the game
	# would link its programs then. Other hidden things stay hidden (drawing the hall's wheel glows held a
	# Continue into the hall a second longer).
	for node: Node in instance.find_children("*", "Node3D", true, false):
		var hidden := node as Node3D
		if hidden.visible or not (String(hidden.name).ends_with("Cracked") or hidden is ShownWhileKept):
			continue
		hidden.visible = true
		hidden.process_mode = Node.PROCESS_MODE_DISABLED
	# The kinds of enemy it puts on its floor are loaded now too, not on its first spawn.
	if instance is Room:
		Encounter.load_kinds(instance as Room)
		_stand_in(instance as Room)
		_dust_in(instance as Room)
	_kit.clear()
	_pieces.clear()
	_people.clear()
	_air.clear()
	_shadowed.clear()
	for node: Node in instance.find_children("*", "GeometryInstance3D", true, false):
		var thing := node as GeometryInstance3D
		if not thing.visible:
			continue
		if thing is CPUParticles3D or thing is GPUParticles3D:
			_air.append(thing)
		elif _in_figure(thing, instance):
			_people.append(thing)
		elif _normal_mapped(thing):
			_kit.append(thing)
		else:
			_pieces.append(thing)
		thing.visible = false
	for node: Node in instance.find_children("*", "Light3D", true, false):
		var light := node as Light3D
		if light.shadow_enabled:
			_shadowed.append(light)
			light.shadow_enabled = false


## The party's dresses: drawn in every room.
const PARTY_DRESSES: Array[Dress] = [preload("res://resources/dress/alvar.tres"),
	preload("res://resources/dress/zahra.tres"), preload("res://resources/dress/gonzalo.tres")]
## How far apart the stand-ins stand, in metres, in a row across the room's middle.
const STAND_IN_GAP: float = 0.9


## A room with no people of its own (the vault, the rooms below; one shown only at a story's moment does
## not count) gets the figures that will be drawn in
## it standing in its middle, under its own lights, for its people's step: the party and one of each
## kind its markers put on its floor (`Room.spawn_kinds`; a sergeant for `Room.sergeant_spawns`; else a
## crusader), dressed as its scene dresses it. A figure lit by a kind of light it has not been drawn
## under before (the hall's shaft, the game's only spot light) links a program of its own, which held
## Firefox's page for about 0.6 s on first sight of the hall.
func _stand_in(room: Room) -> void:
	for visual: Node in room.find_children("*", "UnitVisual", true, false):
		# Someone the story shows only at a moment (Elena in the hall's last door) is not the room's own
		# people: the party and its kinds are still to be drawn there.
		var npc := visual.get_parent() as Npc
		if npc == null or npc.shown_if.is_empty():
			return
	var dresses: Array[Dress] = PARTY_DRESSES.duplicate()
	var kinds: Array[StringName] = []
	for marker: Node in room.find_children("EnemySpawn*", "Node3D", true, false):
		var kind := StringName(room.spawn_kinds.get(StringName(marker.name),
				&"sergeant" if room.sergeant_spawns.has(StringName(marker.name)) else &"crusader"))
		if kinds.has(kind) or not Encounter.KINDS.has(kind):
			continue
		kinds.append(kind)
		var unit: Node = Encounter.kind_scene(kind).instantiate()
		for visual: Node in unit.find_children("*", "UnitVisual", true, false):
			if (visual as UnitVisual).dress != null and not dresses.has((visual as UnitVisual).dress):
				dresses.append((visual as UnitVisual).dress)
		unit.free()
	for k: int in dresses.size():
		var figure := UnitVisual.new()
		figure.name = &"StandIn%d" % k
		figure.dress = dresses[k]
		figure.position = Vector3((k - (dresses.size() - 1) / 2.0) * STAND_IN_GAP, 0.0, 0.0)
		room.add_child(figure)


## A room whose scenes raise dust (it names dust sources, `Dust_*`, as the first lock's collapse does) gets
## a puff of it (`DustPuff`) emitting in its middle, drawn at its air step under its own lights: made at a
## scene's moment, the dust is otherwise first drawn then, and a room with no embers of its own links a
## program for it on first sight (Firefox held the first lock's collapse under 30 frames a second).
func _dust_in(room: Room) -> void:
	if room.find_children("Dust_*", "Node3D", true, false).is_empty():
		return
	var puff := DustPuff.new()
	puff.position = Vector3(0.0, 1.0, 0.0)
	room.add_child(puff)
	puff.emitting = true


## Whether `room` (an instance) shows something only at a scene's moment that its warm-up draws and the
## game's own drawing of the room does not: dust it raises (`Dust_*`), a stone's cracked twin, a piece
## shown while a place is kept. A room entered before its turn in the warm-up with such things is warmed
## still, behind the game (`Main`), or their first sight compiles their shaders then.
static func shows_later(room: Node) -> bool:
	if not room.find_children("Dust_*", "Node3D", true, false).is_empty():
		return true
	for node: Node in room.find_children("*", "Node3D", true, false):
		if not (node as Node3D).visible and (String(node.name).ends_with("Cracked") or node is ShownWhileKept):
			return true
	return false


## Whether `thing` belongs to a person's figure (under a `UnitVisual`) inside `room`.
static func _in_figure(thing: Node, room: Node) -> bool:
	var node: Node = thing.get_parent()
	while node != null and node != room:
		if node is UnitVisual:
			return true
		node = node.get_parent()
	return false


## Whether `thing` draws its first surface with a normal-mapped material, as the stone kit does.
static func _normal_mapped(thing: GeometryInstance3D) -> bool:
	var material: Material = thing.material_override
	var mesh_instance := thing as MeshInstance3D
	if material == null and mesh_instance != null and mesh_instance.mesh != null \
			and mesh_instance.mesh.get_surface_count() > 0:
		material = mesh_instance.get_active_material(0)
	return material is BaseMaterial3D and (material as BaseMaterial3D).normal_enabled


func _halt() -> void:
	only_while = Callable()
	_waiting.clear()
	_drawing = ""
	_free_view()
	_warming = false
	set_process(false)


func _free_view() -> void:
	_step = Step.DONE
	_kit.clear()
	_pieces.clear()
	_people.clear()
	_air.clear()
	_shadowed.clear()
	if _view == null:
		return
	remove_child(_view)
	_view.queue_free()
	_view = null
