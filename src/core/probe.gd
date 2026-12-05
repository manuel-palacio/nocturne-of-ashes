extends Node
## Lets browser tests read the game. Active only when `ProbeGate` allows it: on the web with `probe=1`
## in the page URL, in the test build (never in the public build the site serves):
## `Main` registers itself through `watch()`; the probe then sets `window.nocturneStarted` once `Main`
## is ready and installs `window.nocturneProbe()`, which writes the game's state to
## `window.nocturneState`. Two test aids go with it: with `calm=1` the enemies' brains are removed at
## every room start, so a test can walk without being attacked; with `frail=1` Álvar's health is set
## to 1 whenever a room with enemies starts, after that room entry's checkpoint, so that save keeps his
## real health; a later checkpoint in the room (the end of a conversation, a cleared room) can save his
## low health; with `wade=1` the companions are left in the flooded gallery's water when its fight is
## won (`WADE_SPOTS`), standing there until a conversation walks them, and set there again after each
## of its conversations until the sergeant has his answer: each of the gallery's staged walks starts
## in the water, as it does after a fight fought wading. Elsewhere `watch()` does nothing.

## How high up a character or door its screen point is taken, in metres.
const PERSON_HEIGHT: float = 0.9
## How high up an enemy's head is, in metres: in a crowd seen from above, the part least often covered.
const HEAD_HEIGHT: float = 1.6

## Where `wade=1` leaves the companions in the flooded gallery: where browser runs found them stuck
## when a conversation walked them out of the water (by the ledge's steps; on the walk's steps by the
## east end).
const WADE_SPOTS: Dictionary = {&"zahra": Vector3(6.24, -0.55, -1.1), &"gonzalo": Vector3(7.74, -0.11, 1.71)}

var _main: Main
var _calm: bool = false
var _frail: bool = false
var _wade: bool = false
## Held so the JavaScript callback stays alive.
var _probe_callback: JavaScriptObject


## Starts reporting `main`, if the page asked for the probe.
func watch(main: Main) -> void:
	if not ProbeGate.allows():
		return
	_main = main
	_calm = PageParams.is_on("calm")
	_frail = PageParams.is_on("frail")
	_wade = PageParams.is_on("wade")
	_probe_callback = JavaScriptBridge.create_callback(_write_state)
	JavaScriptBridge.get_interface("window").nocturneProbe = _probe_callback
	_main.room_started.connect(_on_room_started)
	_main.ready.connect(_on_main_ready, CONNECT_ONE_SHOT)
	if _wade:
		_main.room_cleared.connect(_into_the_water)
		_main.ready.connect(func() -> void:
				(_main.get_node(^"Conversation") as Conversation).ended.connect(_into_the_water), CONNECT_ONE_SHOT)


func _on_main_ready() -> void:
	JavaScriptBridge.eval("window.nocturneStarted = true;")


func _on_room_started() -> void:
	if _frail:
		# At the end of the frame: the room entry's checkpoint is taken right after this signal.
		_make_frail.call_deferred()
	if not _calm:
		return
	for enemy: Unit in _main.enemies:
		for child: Node in enemy.get_children():
			if child is CombatBrain:
				enemy.remove_child(child)
				child.queue_free()


## `wade=1`: in the flooded gallery, its fight won and the sergeant not yet answered, the companions
## are set down in the water and stand there (their brains off) until a conversation walks them; past
## the sergeant's answer they follow again.
func _into_the_water() -> void:
	if _main.room == null or _main.room.room_id != CaveDescent.FLOODED_GALLERY or not _main.is_cleared():
		return
	var done: bool = _main.state.has_flag(CaveDescent.SERGEANT_ANSWERED)
	for member: Unit in _main.party:
		if not WADE_SPOTS.has(member.member_id) or not member.is_alive():
			continue
		var brain := member.get_node_or_null(^"Brain") as CombatBrain
		if brain != null:
			brain.enabled = done
		if not done:
			member.stop()
			member.global_position = WADE_SPOTS[member.member_id]


func _make_frail() -> void:
	if is_instance_valid(_main.player) and _main.player.is_alive() and _main.enemies_alive() > 0:
		_main.player.stats.take_damage(_main.player.stats.health - 1)


func _write_state(_args: Array) -> void:
	if not is_instance_valid(_main) or not _main.is_node_ready():
		return
	var party: Array[Dictionary] = []
	for member: Unit in _main.party:
		party.append(_member_state(member))
	var selected: Unit = _main.selected
	var view: Vector2 = Vector2(get_window().size) / DisplayServer.screen_get_scale()
	var title: bool = _main.is_title_open()
	var story: GameState = _main.state
	var state: Dictionary = {
		"party": party,
		"selected": _main.party.find(selected),
		"enemies": _main.enemies_alive(),
		"marked": _enemy_points(view, true),
		"foes": _enemy_points(view, false),
		"foe_details": _foe_details(view),
		"fallen": is_instance_valid(_main.player) and not _main.player.is_alive(),
		"paused": _main.is_paused(),
		"cleared": _main.is_cleared(),
		"targeting": _main.input.targeting_gift(),
		"fps": int(Engine.get_frames_per_second()),
		"view": [roundi(view.x), roundi(view.y)],
		"room": String(_main.room.room_id) if _main.room != null and not title else "",
		"conscience": story.conscience if story != null else 0,
		"flags": story.to_dict()["flags"] if story != null else [],
		"talking": _main.is_talking(),
		"speaker": _main.dialogue.speaker(),
		"speaker_name": DialogueRunner.speaker_name(_main.dialogue.speaker()),
		"line": _main.dialogue.line_text(),
		"choices": _main.dialogue.choice_texts(),
		"notice": _main.hud.notice(),
		"fallen_ready": _main.hud.is_fallen_answerable(),
		"title": title,
		# The title still says the rooms are being prepared (their shaders compiled behind it).
		"preparing": title and _title() != null and _title().is_preparing_shown(),
		"saved": _main.store != null and _main.store.has_save(),
		"asking": _title() != null and _title().is_asking(),
		"new_game": _title_point(view),
		# While the title offers the two beginnings: each one's button middle, in CSS pixels.
		"beginnings": _beginnings(view),
		"people": _people(view),
		# What the pointer's label says over the world, as shown; empty for none.
		"hover": _main.hud.fight_marks().hover_text(),
		# Álvar before the Turning.
		"mortal": story != null and story.mortal,
		# Who walks with the party: each follower's shown name and screen point.
		"followers": _followers(view),
		# The story card on show, and whether it takes an answer yet.
		"card": _main.hud.is_story_card_open(),
		# The story card's text as shown (its title, body and hint, translated); empty with none.
		"card_text": ((_main.hud.find_child("StoryCard", true, false) as StoryCard).text()
				if _main.hud.is_story_card_open() else ""),
		# The room's marks (`Mark_…`): each its screen point and its world x and z.
		"marks": _marks(view),
		# The bolts in flight, and each lock of wheels: {lock id: {turned, wrong, open}}.
		"bolts": _bolts(),
		"wheels": _wheels(),
		# The last frame's drawn primitives (triangles, after culling), for the triangle budget.
		"drawn_primitives": _drawn_primitives(),
		# The closing screen of the story on show (after the end).
		"end": _main.is_end_open(),
		# A fight's clock (the ninth seal's): its share run, 0 to 1, and whether the fight is won; -1 and
		# false in a room without one.
		"clock": _clock()[0],
		"won": _clock()[1],
		# The sound (`AudioLayer.probe_state()`): whether it has started (the first input), the last sounds
		# asked for, the buses' levels; empty without the layer.
		"sound": sound_state(),
	}
	# The selected member's, under the names the single-character tests read.
	if is_instance_valid(selected):
		state["pos"] = [selected.global_position.x, selected.global_position.z]
		state["health"] = selected.stats.health
	JavaScriptBridge.eval("window.nocturneState = %s;" % JSON.stringify(state))


## The audio layer's state for the probe (`AudioLayer.probe_state()`); empty without it.
func sound_state() -> Dictionary:
	var audio := get_node_or_null(^"/root/Audio") as AudioLayer
	return audio.probe_state() if audio != null else {}


func _member_state(member: Unit) -> Dictionary:
	var effects: Array[String] = []
	for id: StringName in member.effect_ids():
		effects.append(String(id))
	return {
		"name": tr(member.display_name),
		"pos": [member.global_position.x, member.global_position.z],
		"health": member.stats.health,
		"blood": member.stats.blood,
		"alive": member.is_alive(),
		"fury": member.is_in_fury(),
		# Has a feed order: walking in to a weakened enemy, or drinking.
		"feeding": member.feed_target() != null,
		# Has an enemy to strike, walking to it or striking.
		"attacking": member.attack_target() != null,
		"effects": effects,
		# Standing in water, walking slowly (`Water`).
		"wading": member.is_wading(),
	}


## The screen point of each living enemy, or of each one showing the feed mark when `marked_only`,
## `PERSON_HEIGHT` up, in CSS pixels relative to the canvas, as `_people()` gives them, in no
## particular order; those behind the camera are left out.
func _enemy_points(view: Vector2, marked_only: bool) -> Array[Array]:
	var points: Array[Array] = []
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return points
	var to_css: Vector2 = view / get_viewport().get_visible_rect().size
	var encounter := _main.find_child("Encounter", false, false) as Encounter
	for enemy: Unit in _main.enemies:
		if not is_instance_valid(enemy) or not enemy.is_alive():
			continue
		# Those who stand waiting for the story are no foe to strike yet.
		if encounter != null and encounter.is_staged(enemy):
			continue
		if marked_only and not enemy.has_feed_mark():
			continue
		var point: Vector3 = enemy.global_position + Vector3.UP * PERSON_HEIGHT
		if camera.is_position_behind(point):
			continue
		var at: Vector2 = camera.unproject_position(point) * to_css
		points.append([roundi(at.x), roundi(at.y)])
	return points


## Each living enemy in front of the camera, as `_enemy_points()` places it: its point and its head's
## (`HEAD_HEIGHT` up), its kind (its
## untranslated name in lower case: "crusader", "sergeant", "looter", "blood-forged" or "boy"), whether it shows the feed mark, whether
## it is attacking a party member, and whether it is stunned. What a player sees on screen, no more.
func _foe_details(view: Vector2) -> Array[Dictionary]:
	var details: Array[Dictionary] = []
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return details
	var to_css: Vector2 = view / get_viewport().get_visible_rect().size
	for enemy: Unit in _main.enemies:
		if not is_instance_valid(enemy) or not enemy.is_alive():
			continue
		var point: Vector3 = enemy.global_position + Vector3.UP * PERSON_HEIGHT
		if camera.is_position_behind(point):
			continue
		var at: Vector2 = camera.unproject_position(point) * to_css
		var head: Vector2 = camera.unproject_position(enemy.global_position + Vector3.UP * HEAD_HEIGHT) * to_css
		var victim: Unit = enemy.attack_target()
		details.append({
			"at": [roundi(at.x), roundi(at.y)],
			"head": [roundi(head.x), roundi(head.y)],
			"kind": enemy.display_name.to_lower(),
			"marked": enemy.has_feed_mark(),
			"attacking": victim != null and _main.party.has(victim),
			"stunned": enemy.is_stunned(),
			# Has just loosed a bolt: the fight's marks say "Shooting" under him.
			"shooting": _has_just_shot(enemy),
			# Winding up a heavy blow (a warden's, Doña Sancha's), seen coming.
			"winding": enemy.has_node(^"Melee") and (enemy.get_node(^"Melee") as MeleeAttack).is_winding(),
			# The party member it is after (an index into `party`), -1 for none: whom a wound-up blow is for.
			"target": _main.party.find(victim) if victim != null else -1,
			# The word under its bar, as shown (a Rite it announces or bears: "Iron Sinew"); empty for none.
			"word": _main.hud.fight_marks().word(enemy),
		})
	return details


## The room's fight clock as `[share run, won]`: `[-1.0, false]` with none.
func _clock() -> Array:
	var encounter := _main.find_child("Encounter", false, false) as Encounter
	if encounter == null or not encounter.has_clock():
		return [-1.0, false]
	return [encounter.clock_progress(), encounter.is_won()]


## Whether `enemy` shoots and has loosed a bolt within the time the fight's marks say so.
static func _has_just_shot(enemy: Unit) -> bool:
	var weapon := enemy.get_node_or_null(^"Ranged") as RangedAttack
	return weapon != null and weapon.since_shot() < FightMarks.SHOT_WORD_TIME


## The primitives the last frame drew, as the renderer counts them (`RenderingServer.get_rendering_info`):
## what a room and its figures cost as drawn, after culling, not their meshes summed.
func _drawn_primitives() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)


## The bolts in flight (`Bolt`).
func _bolts() -> int:
	return get_tree().get_nodes_in_group(&"bolts").size()


## Each lock of wheels in the room (`WheelLock`), by its id: the wheels turned in order, the wrong tries
## and whether it is open.
func _wheels() -> Dictionary:
	var locks: Dictionary = {}
	if _main.room == null:
		return locks
	for node: Node in _main.room.find_children("*", "WheelLock", true, false):
		var lock := node as WheelLock
		var turned: Array[String] = []
		for wheel_id: StringName in lock.turned_ids():
			turned.append(String(wheel_id))
		locks[String(lock.id())] = {"turned": turned, "wrong": lock.wrong_tries(), "open": lock.is_open()}
	return locks


func _title() -> TitleScreen:
	return _main.find_child("TitleScreen", true, false) as TitleScreen


## The middle of the title's New game place, in CSS pixels relative to the canvas; empty without a
## title.
func _title_point(view: Vector2) -> Array[int]:
	var title: TitleScreen = _title()
	if title == null:
		return []
	var at: Vector2 = title.new_game_point() * view / get_viewport().get_visible_rect().size
	return [roundi(at.x), roundi(at.y)]


## The title's two beginnings, by name ("quarter", "fragua"), each its button's middle in CSS pixels
## relative to the canvas, while it offers them; empty otherwise.
func _beginnings(view: Vector2) -> Dictionary:
	var title: TitleScreen = _title()
	if title == null or not title.is_open() or not title.is_offering_beginnings():
		return {}
	var to_css: Vector2 = view / get_viewport().get_visible_rect().size
	var found: Dictionary = {}
	for pair: Array in [["quarter", "QuarterButton"], ["fragua", "FraguaButton"]]:
		var button := title.find_child(pair[1], true, false) as Control
		if button != null and button.is_visible_in_tree():
			var at: Vector2 = button.get_global_rect().get_center() * to_css
			found[pair[0]] = [roundi(at.x), roundi(at.y)]
	return found


## Each follower's shown name and screen point, `PERSON_HEIGHT` up, in CSS pixels as `_people()` gives
## them (no point for one behind the camera): `[{"name": …, "at": [x, y]}]`.
func _followers(view: Vector2) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var camera: Camera3D = get_viewport().get_camera_3d()
	if _main.room == null or camera == null:
		return found
	var to_css: Vector2 = view / get_viewport().get_visible_rect().size
	for figure: Follower in _main.followers():
		var point: Vector3 = figure.global_position + Vector3.UP * PERSON_HEIGHT
		var entry: Dictionary = {"name": tr(figure.display_name)}
		if not camera.is_position_behind(point):
			var at: Vector2 = camera.unproject_position(point) * to_css
			entry["at"] = [roundi(at.x), roundi(at.y)]
		found.append(entry)
	return found


## Each of the room's marks (nodes named `Mark_…`, where the story places people): its screen point, as
## `_people()` gives them, and where it stands in the world, flat: `{name: {"at": [x, y], "x": …, "z": …}}`.
func _marks(view: Vector2) -> Dictionary:
	var marks: Dictionary = {}
	var camera: Camera3D = get_viewport().get_camera_3d()
	if _main.room == null or camera == null:
		return marks
	var to_css: Vector2 = view / get_viewport().get_visible_rect().size
	for node: Node in _main.room.get_children():
		var mark := node as Node3D
		if mark == null or not String(mark.name).begins_with("Mark_"):
			continue
		var entry: Dictionary = {"x": mark.global_position.x, "z": mark.global_position.z}
		if not camera.is_position_behind(mark.global_position):
			var at: Vector2 = camera.unproject_position(mark.global_position) * to_css
			entry["at"] = [roundi(at.x), roundi(at.y)]
		marks[String(mark.name)] = entry
	return marks


## Each visible character's and door's screen point, `PERSON_HEIGHT` up, in CSS pixels relative to the
## canvas, whose size is `view`: a character under its untranslated label, a door or a wheel under its
## node name.
## A point off screen is reported as it is, outside the canvas; only those behind the camera are left out.
func _people(view: Vector2) -> Dictionary:
	var people: Dictionary = {}
	var camera: Camera3D = get_viewport().get_camera_3d()
	if _main.room == null or camera == null:
		return people
	var to_css: Vector2 = view / get_viewport().get_visible_rect().size
	for node: Node in _main.room.find_children("*", "Interactable", true, false):
		var thing := node as Interactable
		var key: String = ""
		if thing is Npc:
			key = thing.label
		elif thing is Door or thing is Wheel:
			key = String(thing.name)
		if key.is_empty() or not thing.is_visible_in_tree():
			continue
		var point: Vector3 = thing.global_position + Vector3.UP * PERSON_HEIGHT
		if camera.is_position_behind(point):
			continue
		var at: Vector2 = camera.unproject_position(point) * to_css
		people[key] = [roundi(at.x), roundi(at.y)]
	return people
