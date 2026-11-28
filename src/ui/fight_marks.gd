class_name FightMarks
extends Control
## The reading aids drawn over a fight, in the HUD: a health bar over each hurt fighter, enemies and
## party alike, while the room has a fight on (living enemies). They are placed every frame from the
## units' places through the camera, after the camera has moved, so they follow its turns and zoom; bars
## that would overlap are nudged apart upward so each can be read, and any that would fall under a
## party panel, the Rite bar or another part of the HUD is not drawn there. They read the units and
## change nothing; they catch no click and take no focus. They stay on through the pause, when the
## player reads the fight, and hide while `setup()`'s `covered` says the screen is taken (a
## conversation, a card, the title, the fall).

## A bar's size at the default zoom, in pixels, and its bounds as the zoom changes.
const BAR_SIZE: Vector2 = Vector2(44.0, 5.0)
const BAR_MIN_WIDTH: float = 28.0
const BAR_MAX_WIDTH: float = 64.0
## Pixels between the top of the head and the bottom of the bar.
const BAR_ABOVE: float = 10.0
## The camera distance the bar has `BAR_SIZE` at, and how gently it follows the zoom (1 would be
## exactly as the figures grow).
const DEFAULT_DISTANCE: float = 32.0
const ZOOM_FOLLOW: float = 0.6
## The fill of an enemy's bar, and of a party member's: the panels' own red.
const ENEMY_RED: Color = Color(0.86, 0.16, 0.1)
const PARTY_RED: Color = Color(0.72, 0.1, 0.07)
## The empty part of a bar, and its thin frame: dark for an enemy, pale gold for a party member.
const BAR_BACK: Color = Color(0.1, 0.03, 0.03, 0.85)
const ENEMY_FRAME: Color = Color(0.03, 0.02, 0.02, 0.95)
const PARTY_FRAME: Color = Color(0.93, 0.74, 0.44, 0.95)
## Pixels kept between two nudged marks.
const GAP: float = 1.0

## The part of the HUD that a mark is drawn for, in this control's coordinates (as the HUD's).
## One per fighter; reused from frame to frame.
class Mark:
	var unit: Unit
	var enemy: bool = false
	## Where the head is on screen.
	var head: Vector2 = Vector2.ZERO
	## The bar's rect, with its frame; and everything the mark draws, which nudging keeps apart.
	var bar: Rect2 = Rect2()
	var whole: Rect2 = Rect2()
	var share: float = 1.0
	var drawn: bool = false

	func shift(by: float) -> void:
		bar.position.y += by
		whole.position.y += by


var _input: PlayerInput
var _party: Party
var _encounter: Encounter
var _covered: Callable = Callable()
var _taken: Callable = Callable()

## The marks of this frame: the first `_count` of `_pool`.
var _pool: Array[Mark] = []
var _count: int = 0
var _fight_on: bool = false
var _showing: bool = false
## The HUD's own rects this frame, where nothing is drawn.
var _taken_rects: Array[Rect2] = []
## Time spent placing and drawing the marks, for the cost test.
var _cost_usec: int = 0
var _cost_frames: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


## Follows the fight of `encounter` and the members of `party` through `input` (its camera, its pointer
## and its picking). `covered` answers, with no arguments, whether the screen is taken and the aids
## hide; `taken`, called with an `Array[Rect2]` to fill, gives the HUD's rects nothing is drawn over.
func setup(input: PlayerInput, party: Party, encounter: Encounter, covered: Callable, taken: Callable) -> void:
	_input = input
	_party = party
	_encounter = encounter
	_covered = covered
	_taken = taken


func _process(_delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	_place()
	queue_redraw()
	_cost_usec += Time.get_ticks_usec() - started
	_cost_frames += 1


## Whether the room has a fight on: living enemies.
func is_fight_on() -> bool:
	return _fight_on


## Whether the aids are on show: set up, and the screen not taken.
func is_showing() -> bool:
	return _showing


func has_bar(unit: Unit) -> bool:
	var mark: Mark = _mark_of(unit)
	return mark != null and mark.drawn


## The rect of `unit`'s bar, frame included; empty without one.
func bar_rect(unit: Unit) -> Rect2:
	var mark: Mark = _mark_of(unit)
	return mark.bar if mark != null and mark.drawn else Rect2()


## The rect of everything drawn for `unit`; empty when nothing is.
func mark_rect(unit: Unit) -> Rect2:
	var mark: Mark = _mark_of(unit)
	return mark.whole if mark != null and mark.drawn else Rect2()


func bar_colour(unit: Unit) -> Color:
	var mark: Mark = _mark_of(unit)
	return ENEMY_RED if mark != null and mark.enemy else PARTY_RED


## Whether any mark is drawn over `point`.
func is_drawn_over(point: Vector2) -> bool:
	for i: int in _count:
		if _pool[i].drawn and _pool[i].whole.has_point(point):
			return true
	return false


## Starts the cost count afresh.
func reset_cost() -> void:
	_cost_usec = 0
	_cost_frames = 0


func frames_measured() -> int:
	return _cost_frames


## Milliseconds a frame spent placing and drawing the marks since `reset_cost()`.
func cost_per_frame_ms() -> float:
	return _cost_usec / 1000.0 / maxi(_cost_frames, 1)


func _mark_of(unit: Unit) -> Mark:
	for i: int in _count:
		if _pool[i].unit == unit:
			return _pool[i]
	return null


## Places this frame's marks.
func _place() -> void:
	_count = 0
	_showing = _input != null and _encounter != null and not (_covered.is_valid() and _covered.call())
	_fight_on = _encounter != null and _encounter.enemies_alive() > 0
	if not _showing or not _fight_on:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	_taken_rects.clear()
	if _taken.is_valid():
		_taken.call(_taken_rects)
	var width: float = _bar_width()
	for member: Unit in _party.members:
		_add(member, false, camera, width)
	for enemy: Unit in _encounter.enemies:
		_add(enemy, true, camera, width)
	_nudge()
	for i: int in _count:
		var mark: Mark = _pool[i]
		for rect: Rect2 in _taken_rects:
			if rect.intersects(mark.whole):
				mark.drawn = false
				break


## Adds the mark of `unit`, if it has one: alive, hurt and in front of the camera.
func _add(unit: Unit, enemy: bool, camera: Camera3D, width: float) -> void:
	if not is_instance_valid(unit) or not unit.is_alive() or unit.stats.health >= unit.stats.max_health:
		return
	var top: Vector3 = unit.global_position + Vector3.UP * _height_of(unit)
	if camera.is_position_behind(top):
		return
	if _count == _pool.size():
		_pool.append(Mark.new())
	var mark: Mark = _pool[_count]
	_count += 1
	mark.unit = unit
	mark.enemy = enemy
	mark.drawn = true
	mark.head = camera.unproject_position(top)
	mark.share = float(unit.stats.health) / unit.stats.max_health
	var height: float = clampf(BAR_SIZE.y * width / BAR_SIZE.x, 4.0, 7.0)
	mark.bar = Rect2(mark.head.x - width / 2.0, mark.head.y - BAR_ABOVE - height, width, height)
	mark.whole = mark.bar


## Moves marks up, the nearest the camera (lowest on screen) keeping its place, until none overlaps
## another.
func _nudge() -> void:
	# Insertion sort by head height, lowest on screen first: few marks, and no allocation.
	for i: int in range(1, _count):
		var mark: Mark = _pool[i]
		var j: int = i - 1
		while j >= 0 and _pool[j].head.y < mark.head.y:
			_pool[j + 1] = _pool[j]
			j -= 1
		_pool[j + 1] = mark
	for i: int in range(1, _count):
		var mark: Mark = _pool[i]
		for _round: int in _count:
			var moved: bool = false
			for j: int in i:
				var other: Rect2 = _pool[j].whole
				if mark.whole.intersects(other):
					mark.shift(other.position.y - GAP - mark.whole.end.y)
					moved = true
			if not moved:
				break


## The base bar width for the camera's zoom.
func _bar_width() -> float:
	var distance: float = _input.rig.distance if _input.rig != null else DEFAULT_DISTANCE
	return clampf(BAR_SIZE.x * pow(DEFAULT_DISTANCE / distance, ZOOM_FOLLOW), BAR_MIN_WIDTH, BAR_MAX_WIDTH)


## How tall `unit` stands, by its dress.
static func _height_of(unit: Unit) -> float:
	var visual := unit.get_node_or_null(^"Visual") as UnitVisual
	return visual.dress.height if visual != null and visual.dress != null else 1.8


func _draw() -> void:
	var started: int = Time.get_ticks_usec()
	for i: int in _count:
		var mark: Mark = _pool[i]
		if not mark.drawn:
			continue
		var inner: Rect2 = mark.bar.grow(-1.0)
		draw_rect(mark.bar, ENEMY_FRAME if mark.enemy else PARTY_FRAME)
		draw_rect(inner, BAR_BACK)
		draw_rect(Rect2(inner.position, Vector2(inner.size.x * mark.share, inner.size.y)),
				ENEMY_RED if mark.enemy else PARTY_RED)
	_cost_usec += Time.get_ticks_usec() - started
