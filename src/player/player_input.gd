class_name PlayerInput
extends Node
## Turns mouse clicks and keys into orders for the controlled unit, Gift uses, selection requests, and
## moves for the camera rig. It never calls `Main`; selection goes out through its signals.
## It also marks what the leader can use, one use ring at a time: the usable interactable under the
## mouse if there is one, else the nearest usable one within `NEAR_USE` of the leader. None shows while
## input is off, as it is on the title, in a conversation and while the leader is down, nor while the
## mouse is outside the window or over the HUD.

## A click landed on a living friend of the controlled unit, or a party member was pressed.
signal select_requested(unit: Unit)
## The `select_next` action was pressed.
signal select_next_requested
## Targeting opened for the Gift at `index`, or closed when `index` is −1.
signal targeting_changed(index: int)
## Something the player asked for went otherwise, and should be said: `text`, a source text, with its
## `%s` places filled by `args`, as `Hud.show_notice()` takes them.
signal notice_requested(text: String, args: Array)

## Said when a click to feed finds the controlled unit's Blood and health both full, and it attacks
## instead.
const FULL_BLOOD_TEXT: String = "%s's Blood is full"
## Said when the panel of a member standing out of the fight is pressed (`Unit.standing_out`): he is not
## selected.
const STANDING_OUT_TEXT: String = "%s stands aside from this fight."

## The keys' actions taken in the order they arrive among clicks (and polled, for presses that send no
## event). The pause and Enter on the fall prompt stay with `Main`: their order against a click does
## not change what the click does.
const KEY_ACTIONS: Array[StringName] = [&"select_next", &"gift_1", &"gift_2", &"cancel"]

## A usable interactable this near the leader, flat, in metres, shows its ring when the mouse is on
## nothing usable.
const NEAR_USE: float = 4.0
## The nearest keeps its ring until another is this much nearer, so two at about the same distance do
## not swap it while the leader walks.
const NEAR_MARGIN: float = 0.5

## The controlled unit. Changing it closes targeting.
var unit: Unit:
	set(value):
		unit = value
		cancel_targeting()
var rig: CameraRig
## The party's leader, who uses whatever is `Interactable.leader_only`, whoever is controlled. Set by
## the party's owner whenever the party or the selection changes.
var leader: Unit
## When false, clicks and keys give no orders and targeting closes.
var enabled: bool = true:
	set(value):
		enabled = value
		_marks_stale = true
		if not enabled:
			cancel_targeting()
			_pointing = false

## When true a left click in the world waits for the end of its frame before it is taken, so a key
## pressed with it is taken first, whichever the engine handed over first. On the web the engine hands
## a frame's key events over after its clicks (it buffers keys and passes them on later in the frame),
## so a Rite's key and a click on an enemy, pressed together, would otherwise attack and then open
## targeting; there it is on. Elsewhere events come in the order they were made.
var clicks_wait_for_keys: bool = OS.has_feature("web")

## While true no key or click gives an order or changes targeting, and targeting stays as it is: a
## card covers the game (the controls card). Unlike `enabled` it leaves the use ring as it was.
var suspended: bool = false

## Answers, for a point in the viewport, whether a part of the HUD that takes clicks is there (set by
## the HUD): the mouse over one is not over the world, so nothing behind it is pointed at or ringed.
## What a click does is left as it was: the HUD takes its own clicks.
var over_hud: Callable = Callable()

## The index of the Gift waiting for a click on its target, or −1.
var _targeting: int = -1
## Clicks held to the end of their frame (`clicks_wait_for_keys`), in the order they came.
var _held_clicks: Array[Vector2] = []
## The process frame each of `KEY_ACTIONS` was last taken from its event in, so polling skips it then
## and in the next frame.
var _taken_in_frame: Dictionary = {}  # StringName -> int
## Where the mouse is over the world, while it is.
var _pointer: Vector2 = Vector2.ZERO
var _pointing: bool = false
## Where the mouse last moved in the window, over the world or the HUD, and whether it is in the window.
var _mouse: Vector2 = Vector2.ZERO
var _mouse_in: bool = false
## The interactable whose ring is lit, and the one that was nearest the leader.
var _lit: Interactable
var _nearest: Interactable
## What the ring was last chosen from: pointer, leader's place, camera; and whether to choose again.
var _marked_pointer: Vector2 = Vector2.ZERO
var _marked_pointing: bool = false
var _marked_leader_at: Vector3 = Vector3.INF
var _marked_camera: Transform3D = Transform3D()
var _marks_stale: bool = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_pointing = false
		_mouse_in = false


## Takes a key's press of one of `KEY_ACTIONS` as it arrives, in its order among the frame's clicks:
## the Rite's key then a click on an enemy casts the Rite on it. Returns whether the event was one.
func _take_key_action(event: InputEvent) -> bool:
	for action: StringName in KEY_ACTIONS:
		if event.is_action_pressed(action):
			_taken_in_frame[action] = Engine.get_process_frames()
			_act(action)
			get_viewport().set_input_as_handled()
			return true
	return false


## Keeps the click at `screen_position` until the end of this frame, for a key pressed with it to be
## taken first (`clicks_wait_for_keys`).
func _hold_click(screen_position: Vector2) -> void:
	if _held_clicks.is_empty():
		_release_held_clicks.call_deferred()
	_held_clicks.append(screen_position)


func _release_held_clicks() -> void:
	var held: Array[Vector2] = _held_clicks.duplicate()
	_held_clicks.clear()
	for screen_position: Vector2 in held:
		if not suspended:
			click_at(screen_position)


## What a press of `action` does, by event or by polling.
func _act(action: StringName) -> void:
	match action:
		&"select_next":
			if enabled:
				select_next_requested.emit()
		&"gift_1":
			press_gift(0)
		&"gift_2":
			press_gift(1)
		&"cancel":
			cancel_targeting()


# Every motion first counts as off the world; it comes back in `_unhandled_input` unless the HUD took it.
func _input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		_pointing = false
		_mouse = motion.position
		_mouse_in = true


func _unhandled_input(event: InputEvent) -> void:
	if suspended:
		return
	if not event is InputEventMouse and _take_key_action(event):
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		# Over a part of the HUD that lets motion through (a panel, a Gift button): not over the world.
		if not (over_hud.is_valid() and over_hud.call(motion.position)):
			point_at(motion.position)
		return
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	match button.button_index:
		MOUSE_BUTTON_LEFT:
			if clicks_wait_for_keys:
				_hold_click(button.position)
			else:
				click_at(button.position)
		MOUSE_BUTTON_RIGHT:
			cancel_targeting()
		MOUSE_BUTTON_WHEEL_UP:
			rig.zoom_by(-1)
		MOUSE_BUTTON_WHEEL_DOWN:
			rig.zoom_by(1)


func _process(delta: float) -> void:
	if suspended:
		return
	# Also polled, so presses made with Input.action_press, which send no event, count too; a press
	# whose event was already taken is not taken again. On the web events arrive between frames, so the
	# event may have been taken in the frame before the one whose polling sees the press.
	for action: StringName in KEY_ACTIONS:
		if Input.is_action_just_pressed(action) and Engine.get_process_frames() - _taken_in_frame.get(action, -10) > 1:
			_act(action)
	_close_stale_targeting()
	_show_use_marks()
	if rig == null:
		return
	var turn: float = Input.get_action_strength(&"camera_right") - Input.get_action_strength(&"camera_left")
	if turn != 0.0:
		rig.rotate_by(turn * rig.rotate_speed * delta)


## The index of the Gift waiting for a click on its target, or −1.
func targeting_gift() -> int:
	return _targeting


## Uses the controlled unit's SELF Gift at `index` at once; opens targeting for a targeted Gift that is
## ready apart from its target. Pressing the Gift being targeted closes targeting. A Gift that is not
## ready is ignored, and so is every Gift of a mortal unit.
func press_gift(index: int) -> void:
	if not enabled or suspended or unit == null or unit.mortal:
		return
	if index == _targeting:
		cancel_targeting()
		return
	var gifts: GiftUser = _gifts()
	if gifts == null or not gifts.is_ready(index):
		return
	if gifts.gift(index).targeting == Gift.Targeting.SELF:
		cancel_targeting()
		gifts.use(index)
	else:
		_set_targeting(index)


func cancel_targeting() -> void:
	_set_targeting(-1)


## While targeting, uses the Gift on a unit under the point that it can target, else does nothing;
## targeting whose Gift is no longer ready is closed first, and the click counts as a plain one.
## Otherwise asks to select a living friend under the point; feeds on a living hostile there when the
## unit can and is short of Blood or of health, else attacks it, saying the Blood is full when that
## was why (both full), and
## leaves an attack already on that very enemy going as it is (no new chase); else has an interactable
## under it used, by the leader when it is leader-only, which leaves the selection as it is, else by
## the unit, and does nothing when that one may not use it; else walks to the ground under it. A click
## on the controlled unit itself does nothing.
func click_at(screen_position: Vector2) -> void:
	if not enabled or suspended or unit == null or not unit.is_alive():
		return
	_close_stale_targeting()
	var intent: ClickIntent = intent_at(screen_position)
	match intent.action:
		ClickIntent.Action.RITE:
			_use_targeted_on(intent.unit)
		ClickIntent.Action.FEED:
			unit.order_feed(intent.unit)
		ClickIntent.Action.ATTACK:
			if unit.can_feed_on(intent.unit):
				notice_requested.emit(FULL_BLOOD_TEXT, [unit.display_name])
			if unit.current_order() != Unit.Order.ATTACK or unit.attack_target() != intent.unit:
				unit.order_attack(intent.unit)
		ClickIntent.Action.SELECT:
			select_requested.emit(intent.unit)
		ClickIntent.Action.USE:
			intent.user.order_interact(intent.thing)
		ClickIntent.Action.MOVE:
			unit.order_move(intent.ground)


## What a left click at `screen_position` would do now, as `click_at()` describes it, found by the same
## picks; it changes nothing. A Rite whose targeting has gone stale (no longer ready) counts as closed,
## as `click_at()` closes it first.
func intent_at(screen_position: Vector2) -> ClickIntent:
	var intent := ClickIntent.new()
	if rig == null or not _takes_clicks():
		return intent
	var cam: Camera3D = rig.camera()
	var other: Unit = Picker.unit_at(cam, screen_position)
	var action: ClickIntent.Action = _click_on(other)
	if action == ClickIntent.Action.RITE:
		intent.action = action
		intent.unit = other
		intent.gift_index = _targeting
		intent.rite_lands = other != null and _gifts().can_use(_targeting, other)
		return intent
	if other == unit:
		return intent
	if action != ClickIntent.Action.NONE:
		intent.unit = other
		intent.action = action
		return intent
	var thing: Interactable = Picker.interactable_at(cam, screen_position)
	if thing != null:
		intent.thing = thing
		var user: Unit = leader if thing.leader_only else unit
		if user != null and user.is_alive() and thing.can_be_used_by(user):
			intent.action = ClickIntent.Action.USE
			intent.user = user
		return intent
	var on_ground: Variant = Picker.ground_at(cam, screen_position)
	if on_ground != null:
		intent.action = ClickIntent.Action.MOVE
		intent.ground = on_ground
		intent.wades = Water.path_wades(unit, on_ground)
	return intent


## Whether a click landing on `other` would feed on it now, as `intent_at()` decides: the same gates,
## through `_click_on()`.
func would_feed_on(other: Unit) -> bool:
	return _takes_clicks() and _click_on(other) == ClickIntent.Action.FEED


## Whether the mouse is over the world (not off the window, not over the HUD) while input is on.
func is_pointing() -> bool:
	return _pointing


## Where the mouse was last over the world, in the viewport's coordinates.
func pointer_position() -> Vector2:
	return _pointer


## Whether the mouse is in the window, over the world or the HUD, while input is on.
func is_mouse_in() -> bool:
	return _mouse_in and enabled


## Where the mouse last moved in the window, in the viewport's coordinates.
func mouse_position() -> Vector2:
	return _mouse


## Whether a click in the world is taken now: input on and the controlled unit alive.
func _takes_clicks() -> bool:
	return enabled and not suspended and unit != null and unit.is_alive()


## What a click landing on `other` (null for none) does as far as the unit there decides it, for both
## `intent_at()` and `would_feed_on()`, so the two cannot drift apart: the Rite while one waits for its
## target and is ready; nothing on the controlled unit itself, on none or on a fallen one (the click
## then falls through to what lies behind); else `_action_on()`. Call only while `_takes_clicks()`.
func _click_on(other: Unit) -> ClickIntent.Action:
	var gifts: GiftUser = _gifts()
	if _targeting >= 0 and gifts != null and gifts.is_ready(_targeting):
		return ClickIntent.Action.RITE
	if other == null or other == unit or not other.is_alive():
		return ClickIntent.Action.NONE
	return _action_on(other)


## What a plain click (no Rite waiting) on `other`, a living unit that is not the controlled one, does:
## feeds when the unit can and is short of Blood or of health, attacks a hostile, selects a friend.
func _action_on(other: Unit) -> ClickIntent.Action:
	var short: bool = unit.stats.blood < unit.stats.max_blood or unit.stats.health < unit.stats.max_health
	if unit.can_feed_on(other) and short:
		return ClickIntent.Action.FEED
	if unit.is_hostile_to(other):
		return ClickIntent.Action.ATTACK
	return ClickIntent.Action.SELECT


## The mouse is over `screen_position`: what lies under it there is marked if usable, from now on
## as the camera moves.
func point_at(screen_position: Vector2) -> void:
	_pointer = screen_position
	_pointing = true


## A party member was pressed outside the world, as on its HUD panel: while targeting a Gift that can
## be used on `member`, uses it on them and keeps the selection; otherwise asks to select them.
## Does nothing while input is off.
func press_member(member: Unit) -> void:
	if not enabled or suspended:
		return
	if member.standing_out:
		notice_requested.emit(STANDING_OUT_TEXT, [member.display_name])
		return
	_close_stale_targeting()
	if member_intent(member).action == ClickIntent.Action.RITE:
		_use_targeted_on(member)
		return
	select_requested.emit(member)


## What pressing `member` outside the world (`press_member()`) would do now; it changes nothing: the
## Rite waiting, when it is ready and can be used on them, else selecting them; nothing while input is
## off.
func member_intent(member: Unit) -> ClickIntent:
	var intent := ClickIntent.new()
	if not enabled or suspended or member.standing_out:
		return intent
	intent.unit = member
	var gifts: GiftUser = _gifts()
	if _targeting >= 0 and gifts != null and gifts.can_use(_targeting, member):
		intent.action = ClickIntent.Action.RITE
		intent.gift_index = _targeting
		intent.rite_lands = true
	else:
		intent.action = ClickIntent.Action.SELECT
	return intent


## Uses the Gift being targeted on `target` and closes targeting, if the Gift can be used on it.
## Returns whether it was used.
func _use_targeted_on(target: Unit) -> bool:
	var gifts: GiftUser = _gifts()
	if target != null and gifts != null and gifts.use(_targeting, target):
		cancel_targeting()
		return true
	return false


## Closes targeting once its Gift is no longer ready: the unit was stunned, fell, entered the Fury or
## lost the Blood.
func _close_stale_targeting() -> void:
	var gifts: GiftUser = _gifts()
	if _targeting >= 0 and (gifts == null or not gifts.is_ready(_targeting)):
		cancel_targeting()


func _gifts() -> GiftUser:
	return unit.get_node_or_null(^"Gifts") as GiftUser if unit != null else null


func _set_targeting(index: int) -> void:
	if index == _targeting:
		return
	_targeting = index
	targeting_changed.emit(index)


## Has the use ring chosen again on the next frame, though nothing has moved: what can be used has
## changed, as when a story flag shows or hides someone.
func refresh_use_marks() -> void:
	_marks_stale = true


## Lights one use ring: the usable interactable's under the mouse, else the nearest usable one's within
## `NEAR_USE` of the leader. Chosen again only when the pointer, the leader or the camera has moved,
## input was turned on or off, or `refresh_use_marks()` asked; only the ring that changes is touched.
func _show_use_marks() -> void:
	var leader_at: Vector3 = leader.global_position if is_instance_valid(leader) else Vector3.INF
	var camera: Transform3D = rig.camera().global_transform if rig != null else Transform3D()
	if (not _marks_stale and _pointing == _marked_pointing and _pointer == _marked_pointer
			and leader_at == _marked_leader_at and camera == _marked_camera):
		return
	_marks_stale = false
	_marked_pointing = _pointing
	_marked_pointer = _pointer
	_marked_leader_at = leader_at
	_marked_camera = camera
	var chosen: Interactable = null
	if enabled and rig != null and is_instance_valid(leader) and leader.is_alive():
		if _pointing:
			chosen = Picker.interactable_at(rig.camera(), _pointer)
			if chosen != null and not _usable(chosen):
				chosen = null
		_nearest = _nearest_usable()
		if chosen == null:
			chosen = _nearest
	if chosen != _lit:
		if is_instance_valid(_lit):
			_lit.set_use_mark(false)
		if chosen != null:
			chosen.set_use_mark(true)
		_lit = chosen


## The usable interactable nearest the leader within `NEAR_USE`; the one nearest before keeps that
## place unless another is `NEAR_MARGIN` nearer.
func _nearest_usable() -> Interactable:
	var best: Interactable = null
	var best_distance: float = NEAR_USE
	var kept_distance: float = INF
	for node: Node in get_tree().get_nodes_in_group(&"interactables"):
		var thing := node as Interactable
		if not _usable(thing):
			continue
		var distance: float = _flat_distance(thing)
		if thing == _nearest:
			kept_distance = distance
		if distance <= best_distance:
			best_distance = distance
			best = thing
	if kept_distance <= NEAR_USE and best != _nearest and best_distance > kept_distance - NEAR_MARGIN:
		return _nearest
	return best


func _flat_distance(thing: Interactable) -> float:
	var gap: Vector3 = thing.global_position - leader.global_position
	return Vector2(gap.x, gap.z).length()


## Whether the leader may use `thing` now and its ring may show: it is shown and offers him its use.
func _usable(thing: Interactable) -> bool:
	return thing != null and thing.is_visible_in_tree() and thing.offers_use_to(leader)
