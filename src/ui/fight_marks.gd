class_name FightMarks
extends Control
## The reading aids drawn over a fight, in the HUD, while the room has a fight on (living enemies):
## - a health bar over each hurt fighter, enemies and party alike;
## - a sergeant's bar wider, with a chevron at its left end, and his name over it while the pointer is
##   near him or he is stilled;
## - beside the bar of an enemy one can drink from, the feed mark's drop, larger, pulsing while a click
##   on him would feed; on an enemy being drunk from, a drop that drains;
## - under the bar, a word for a fighter who is feeding, stilled or in the Fury.
## They are placed every frame from the units' places through the camera, after the camera has moved,
## so they follow its turns and zoom; marks that would overlap are nudged apart upward so each can be
## read, and any that would fall under a party panel, the Rite bar or another part of the HUD is not
## drawn there. They read the units and change nothing; they catch no click and take no focus. They
## stay on through the pause, when the player reads the fight, and hide while `setup()`'s `covered`
## says the screen is taken (a conversation, a card, the title, the fall).

## A bar's size at the default zoom, in pixels, and its bounds as the zoom changes.
const BAR_SIZE: Vector2 = Vector2(44.0, 5.0)
const BAR_MIN_WIDTH: float = 28.0
const BAR_MAX_WIDTH: float = 64.0
## Pixels between the top of the head and the bottom of the bar.
const BAR_ABOVE: float = 10.0
## A sergeant's bar is this much wider than another's.
const SERGEANT_WIDTH: float = 1.4
## The camera distance the bar has `BAR_SIZE` at, and how gently it follows the zoom (1 would be
## exactly as the figures grow).
const DEFAULT_DISTANCE: float = 32.0
const ZOOM_FOLLOW: float = 0.6
## The fill of an enemy's bar, and of a party member's: the panels' own red.
const ENEMY_RED: Color = Color(0.86, 0.16, 0.1)
const PARTY_RED: Color = Color(0.72, 0.1, 0.07)
## The empty part of a bar, and its thin frame: dark for a crusader, the chevron's gold for a
## sergeant, pale bone for a party member.
const BAR_BACK: Color = Color(0.1, 0.03, 0.03, 0.85)
const ENEMY_FRAME: Color = Color(0.03, 0.02, 0.02, 0.95)
const SERGEANT_FRAME: Color = MarkShapes.CHEVRON_COLOUR
const PARTY_FRAME: Color = Color(0.9, 0.88, 0.8, 0.95)
## The chevron's size, left of a sergeant's bar.
const CHEVRON_SIZE: Vector2 = Vector2(12.0, 11.0)
## The drop's height beside a bar, and the seconds one pulse takes.
const DROP_HEIGHT: float = 16.0
const PULSE_TIME: float = 1.1
## A sergeant's name shows while the pointer is this near his bar, in pixels.
const NAME_NEAR: float = 60.0
## Font sizes of the words under the bars and the names over them.
const WORD_SIZE: int = 14
const NAME_SIZE: int = 15
const TEXT_COLOUR: Color = Color(0.95, 0.9, 0.8)
const NAME_COLOUR: Color = Color(0.95, 0.76, 0.4)
const TEXT_OUTLINE: Color = Color(0.0, 0.0, 0.0)
## Pixels kept between two nudged marks, and between a bar and what is beside it.
const GAP: float = 1.0
const SPACE: float = 3.0

## The words under the bars: as the party panels say them, and the stun of a Rite.
const FEEDING_TEXT: String = "Feeding"
const FURY_TEXT: String = "The Fury"
const STILLED_TEXT: String = "Stilled"

## What a mark shows beside its bar.
enum Drop { NONE, SHOWN, PULSING, DRAINING }

## What is drawn for one fighter, in this control's coordinates (as the HUD's). Reused from frame to
## frame.
class Mark:
	var unit: Unit
	var enemy: bool = false
	var sergeant: bool = false
	## Where the head is on screen.
	var head: Vector2 = Vector2.ZERO
	## The bar's rect, with its frame, drawn when `bar_shown`; and everything the mark draws, which
	## nudging keeps apart.
	var bar: Rect2 = Rect2()
	var bar_shown: bool = false
	var whole: Rect2 = Rect2()
	var share: float = 1.0
	var drop: Drop = Drop.NONE
	## For a draining drop, the share of it still full.
	var drop_full: float = 1.0
	var drop_rect: Rect2 = Rect2()
	var chevron: Rect2 = Rect2()
	## The word under the bar and the name over it, translated; empty for none.
	var word: String = ""
	var word_at: Vector2 = Vector2.ZERO
	var name: String = ""
	var name_at: Vector2 = Vector2.ZERO
	var drawn: bool = false

	func shift(by: float) -> void:
		bar.position.y += by
		whole.position.y += by
		drop_rect.position.y += by
		chevron.position.y += by
		word_at.y += by
		name_at.y += by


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
## The words, translated, kept until the language changes.
var _feeding: String = ""
var _fury: String = ""
var _stilled: String = ""
var _font: Font
## Time spent placing and drawing the marks, for the cost test.
var _cost_usec: int = 0
var _cost_frames: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_font = get_theme_font(&"font", &"Label")
	_show_texts()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_show_texts()


func _show_texts() -> void:
	_feeding = tr(FEEDING_TEXT)
	_fury = tr(FURY_TEXT)
	_stilled = tr(STILLED_TEXT)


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
	return mark != null and mark.bar_shown


## The rect of `unit`'s bar, frame included; empty without one.
func bar_rect(unit: Unit) -> Rect2:
	var mark: Mark = _mark_of(unit)
	return mark.bar if mark != null and mark.bar_shown else Rect2()


## The rect of everything drawn for `unit`; empty when nothing is.
func mark_rect(unit: Unit) -> Rect2:
	var mark: Mark = _mark_of(unit)
	return mark.whole if mark != null else Rect2()


func bar_colour(unit: Unit) -> Color:
	var mark: Mark = _mark_of(unit)
	return ENEMY_RED if mark != null and mark.enemy else PARTY_RED


func has_chevron(unit: Unit) -> bool:
	var mark: Mark = _mark_of(unit)
	return mark != null and mark.bar_shown and mark.sergeant


## The name shown over `unit`'s bar, translated; empty when none.
func shown_name(unit: Unit) -> String:
	var mark: Mark = _mark_of(unit)
	return mark.name if mark != null else ""


## The word under `unit`'s bar, translated; empty when none.
func word(unit: Unit) -> String:
	var mark: Mark = _mark_of(unit)
	return mark.word if mark != null else ""


## What is drawn beside `unit`'s bar.
func drop_of(unit: Unit) -> Drop:
	var mark: Mark = _mark_of(unit)
	return mark.drop if mark != null else Drop.NONE


## The rect of the drop beside `unit`'s bar; empty when none.
func drop_rect(unit: Unit) -> Rect2:
	var mark: Mark = _mark_of(unit)
	return mark.drop_rect if mark != null and mark.drop != Drop.NONE else Rect2()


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


## The drawn mark of `unit`, or null.
func _mark_of(unit: Unit) -> Mark:
	for i: int in _count:
		if _pool[i].unit == unit:
			return _pool[i] if _pool[i].drawn else null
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


## Adds the mark of `unit`, if it has one (alive, in front of the camera, and hurt or with a word, a
## name or a drop to show), laid out round its head.
func _add(unit: Unit, enemy: bool, camera: Camera3D, width: float) -> void:
	if not is_instance_valid(unit) or not unit.is_alive():
		return
	var top: Vector3 = unit.global_position + Vector3.UP * _height_of(unit)
	if camera.is_position_behind(top):
		return
	if _count == _pool.size():
		_pool.append(Mark.new())
	var mark: Mark = _pool[_count]
	mark.unit = unit
	mark.enemy = enemy
	mark.sergeant = enemy and Encounter.is_sergeant(unit)
	mark.head = camera.unproject_position(top)
	mark.share = float(unit.stats.health) / unit.stats.max_health
	mark.bar_shown = unit.stats.health < unit.stats.max_health
	var stilled: bool = unit.is_stunned() and not unit.has_effect(Feeder.FED_ON)
	mark.word = _word_for(unit, stilled)
	mark.drop = Drop.NONE
	if enemy:
		mark.drop = _drop_for(unit, mark)
	var bar_width: float = width * (SERGEANT_WIDTH if mark.sergeant else 1.0)
	var bar_height: float = clampf(BAR_SIZE.y * width / BAR_SIZE.x, 4.0, 7.0)
	mark.bar = Rect2(mark.head.x - bar_width / 2.0, mark.head.y - BAR_ABOVE - bar_height, bar_width, bar_height)
	mark.name = ""
	if mark.sergeant and (stilled or _pointer_near(mark.bar)):
		mark.name = tr(unit.display_name)
	if not mark.bar_shown and mark.word.is_empty() and mark.name.is_empty() and mark.drop == Drop.NONE:
		return
	_count += 1
	mark.drawn = true
	_lay_out(mark)


## Places the chevron, the drop, the word and the name round the bar, and the whole they make.
func _lay_out(mark: Mark) -> void:
	var middle: float = mark.bar.get_center().y
	mark.whole = mark.bar
	mark.chevron = Rect2()
	if mark.sergeant and mark.bar_shown:
		mark.chevron = Rect2(mark.bar.position.x - SPACE - CHEVRON_SIZE.x, middle - CHEVRON_SIZE.y / 2.0, CHEVRON_SIZE.x, CHEVRON_SIZE.y)
		mark.whole = mark.whole.merge(mark.chevron)
	if mark.drop != Drop.NONE:
		var drop_width: float = DROP_HEIGHT * MarkShapes.DROP_ASPECT
		mark.drop_rect = Rect2(mark.bar.end.x + SPACE, middle - DROP_HEIGHT / 2.0, drop_width, DROP_HEIGHT)
		mark.whole = mark.whole.merge(mark.drop_rect)
	if not mark.word.is_empty():
		var size: Vector2 = _font.get_string_size(mark.word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE)
		mark.word_at = Vector2(mark.bar.get_center().x - size.x / 2.0, mark.bar.end.y + 1.0 + _font.get_ascent(WORD_SIZE))
		mark.whole = mark.whole.merge(Rect2(mark.word_at.x, mark.bar.end.y + 1.0, size.x, size.y))
	if not mark.name.is_empty():
		var size: Vector2 = _font.get_string_size(mark.name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE)
		var top: float = mark.bar.position.y - 1.0 - size.y
		mark.name_at = Vector2(mark.bar.get_center().x - size.x / 2.0, top + _font.get_ascent(NAME_SIZE))
		mark.whole = mark.whole.merge(Rect2(mark.name_at.x, top, size.x, size.y))


## The word for `unit`: the Fury, then feeding, then stilled; empty for none.
func _word_for(unit: Unit, stilled: bool) -> String:
	if unit.is_in_fury():
		return _fury
	if unit.is_feeding():
		return _feeding
	if stilled:
		return _stilled
	return ""


## The drop beside `enemy`'s bar: draining while a party member drinks from him, else the feed mark's,
## pulsing while a click on him would feed.
func _drop_for(enemy: Unit, mark: Mark) -> Drop:
	if enemy.has_effect(Feeder.FED_ON):
		for member: Unit in _party.members:
			if member.is_feeding() and member.feed_target() == enemy:
				mark.drop_full = member.feed_left()
				return Drop.DRAINING
		return Drop.NONE
	if not enemy.has_feed_mark():
		return Drop.NONE
	return Drop.PULSING if _input.would_feed_on(enemy) else Drop.SHOWN


## Whether the mouse is over the world within `NAME_NEAR` of `rect`.
func _pointer_near(rect: Rect2) -> bool:
	if not _input.is_pointing():
		return false
	var at: Vector2 = _input.pointer_position()
	var nearest := Vector2(clampf(at.x, rect.position.x, rect.end.x), clampf(at.y, rect.position.y, rect.end.y))
	return at.distance_to(nearest) <= NAME_NEAR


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


static func _frame_colour(mark: Mark) -> Color:
	if not mark.enemy:
		return PARTY_FRAME
	return SERGEANT_FRAME if mark.sergeant else ENEMY_FRAME


## How far through its pulse a pulsing drop is, from 0 to 1 and back.
static func _pulse() -> float:
	var t: float = fmod(Time.get_ticks_msec() / 1000.0, PULSE_TIME) / PULSE_TIME
	return 0.5 - 0.5 * cos(TAU * t)


func _draw() -> void:
	var started: int = Time.get_ticks_usec()
	var pulse: float = _pulse()
	for i: int in _count:
		var mark: Mark = _pool[i]
		if not mark.drawn:
			continue
		if mark.bar_shown:
			var inner: Rect2 = mark.bar.grow(-1.0)
			draw_rect(mark.bar, _frame_colour(mark))
			draw_rect(inner, BAR_BACK)
			draw_rect(Rect2(inner.position, Vector2(inner.size.x * mark.share, inner.size.y)),
					ENEMY_RED if mark.enemy else PARTY_RED)
			if mark.sergeant:
				MarkShapes.draw_chevron(self, mark.chevron)
		match mark.drop:
			Drop.SHOWN:
				MarkShapes.draw_drop(self, mark.drop_rect.get_center(), DROP_HEIGHT)
			Drop.PULSING:
				MarkShapes.draw_drop(self, mark.drop_rect.get_center(), DROP_HEIGHT * (1.0 + 0.12 * pulse), 1.0, pulse)
			Drop.DRAINING:
				MarkShapes.draw_drop(self, mark.drop_rect.get_center(), DROP_HEIGHT, mark.drop_full)
		if not mark.word.is_empty():
			draw_string_outline(_font, mark.word_at, mark.word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE, 4, TEXT_OUTLINE)
			draw_string(_font, mark.word_at, mark.word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE, TEXT_COLOUR)
		if not mark.name.is_empty():
			draw_string_outline(_font, mark.name_at, mark.name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE, 4, TEXT_OUTLINE)
			draw_string(_font, mark.name_at, mark.name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE, NAME_COLOUR)
	_cost_usec += Time.get_ticks_usec() - started
