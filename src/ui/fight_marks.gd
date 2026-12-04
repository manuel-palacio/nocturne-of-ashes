class_name FightMarks
extends Control
## The reading aids drawn over a fight, in the HUD, while the room has a fight on (living enemies):
## - a health bar over each hurt fighter, enemies and party alike;
## - a sergeant's bar wider, with a chevron at its left end (the chevron alone while he is whole), and
##   his name over it while the pointer is near him or he is stilled; a named enemy's (`Unit.named`, the
##   fight's centre) wider still, drawn even while she is whole, with her name over it always;
## - beside the bar of an enemy one can drink from, the feed mark's drop, larger, pulsing while a click
##   on him would feed; on an enemy being drunk from, a hollow drop, still, its Blood falling;
## - under the bar, a word for a fighter who is feeding, stilled or in the Fury, or for an enemy who
##   has just loosed a bolt ("Shooting"), so the player sees who shot; for an enemy announcing a Rite
##   (`GiftUser.announce()`), the Rite's name while it is seen coming, and for one with a Rite of her own
##   on her (her Iron Sinew), its name while it lasts;
## - over each bolt in flight, a pale streak, so it is seen coming;
## - in a fight with a clock (`Room.fight_clock`), over the figure the scene keeps at the room's place
##   (`InviolablePlace.keepers()`: Elena at the ninth seal), a slim gold bar with her name, filling as
##   the clock runs, so what is being held for is seen where the eye is; gone once the fight is won;
## - by the pointer, a label naming what a left click there would act on and what it would do, and a
##   ring at the feet of the fighter it would act on. Both come from `PlayerInput.intent_at()`, the
##   decision the click itself carries out, so they cannot disagree with it. Out of a fight the label
##   still names people and doors (their own use ring marks them); over the HUD there is none. A walk
##   that would wade (`ClickIntent.wades`) says "Wade", with a ring the colour of water where it ends;
## They are placed every frame from the units' places through the camera, after the camera has moved,
## so they follow its turns and zoom; marks that would overlap are nudged apart, sideways or up and
## not far (`_nudge()`), so each can be read, each hung on a thin stem down to its fighter's head, drawn
## over the bars, so that in a crowd a nudged bar still shows whose it is; and any that would fall
## under a party panel, the Rite bar or another part of the HUD is not drawn there. They read the units and change nothing; they catch no click and take no focus. They
## stay on through the pause, when the player reads the fight, and hide while `setup()`'s `covered`
## says the screen is taken (a conversation, a card, the title, the fall).

## A bar's size at the default zoom, in pixels, and its bounds as the zoom changes.
const BAR_SIZE: Vector2 = Vector2(44.0, 5.0)
const BAR_MIN_WIDTH: float = 28.0
const BAR_MAX_WIDTH: float = 64.0
## Pixels between the top of the head and the bottom of the bar.
const BAR_ABOVE: float = 10.0
## A sergeant's bar is this much wider than another's, and a named enemy's this much.
const SERGEANT_WIDTH: float = 1.4
const NAMED_WIDTH: float = 2.0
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
## The share of a tired guard's bar it lost to tiredness, not to blows: flat dark grey, beyond a pale
## notch across the bar where its red's span ends.
const LOST_GREY: Color = Color(0.2, 0.2, 0.2, 0.92)
const NOTCH_COLOUR: Color = Color(0.9, 0.88, 0.8, 0.95)
const NOTCH_WIDTH: float = 1.5
const ENEMY_FRAME: Color = Color(0.03, 0.02, 0.02, 0.95)
const SERGEANT_FRAME: Color = MarkShapes.CHEVRON_COLOUR
const PARTY_FRAME: Color = Color(0.9, 0.88, 0.8, 0.95)
## The chevron's size, left of a sergeant's bar.
const CHEVRON_SIZE: Vector2 = Vector2(12.0, 11.0)
## The drop's height beside a bar, and the seconds one pulse takes.
const DROP_HEIGHT: float = 16.0
## The least each is drawn as the eye sees it, in pixels as seen (CSS pixels on the web: the window's
## device pixels over the screen's scale factor), however small the window makes the interface (it
## scales as a whole): the chevron's and the drop's height, a bar's height, the thickness of a
## sergeant's gold frame, and the font size of the words under the bars and the names over them. So a
## sergeant can be told from a still frame at 800 × 500, on any screen.
const CHEVRON_MIN_REAL: float = 14.0
const DROP_MIN_REAL: float = 14.0
const BAR_MIN_REAL: float = 4.0
const SERGEANT_FRAME_REAL: float = 2.0
const TEXT_MIN_REAL: float = 11.0
## The floors grow down to a window that draws the interface at half its size as seen (a small phone
## held sideways), and stay at that in a window smaller still (the 100 × 100 of a run without a display
## is one), rather than swamp the figures.
const MAX_PER_REAL: float = 2.0
const PULSE_TIME: float = 1.1
## A sergeant's name shows while the pointer is this near his bar, in pixels.
const NAME_NEAR: float = 60.0
## Font sizes of the words under the bars and the names over them.
const WORD_SIZE: int = 14
const NAME_SIZE: int = 15
const TEXT_COLOUR: Color = Color(0.95, 0.9, 0.8)
const NAME_COLOUR: Color = Color(0.95, 0.76, 0.4)
## The clock fight's bar over the kept figure: the seals' gold filling it, a pale frame; and how far up
## her height her head is, kneeling.
const SEAL_GOLD: Color = Color(1.0, 0.82, 0.5)
const SEAL_FRAME: Color = Color(0.9, 0.88, 0.8, 0.95)
const SEAL_HEAD: float = 0.7
const TEXT_OUTLINE: Color = Color(0.0, 0.0, 0.0)
## Pixels kept between two nudged marks, and between a bar and what is beside it.
const GAP: float = 1.0
const SPACE: float = 3.0
## How far a mark is nudged at most from its natural place over its head, up or to either side, in
## pixels. Past that it stays and may overlap another, by at most `OVERLAP_ALLOWED` of the height of the
## smaller of the two, rather than climb ever higher in a crowd.
const MAX_RISE: float = 48.0
const MAX_SIDE: float = 48.0
const OVERLAP_ALLOWED: float = 1.0 / 3.0
## The stem from a bar down to its fighter's head: its width, its outline's, and half the square dot on
## the head.
## Bone for the party, gold for a sergeant, red for a crusader, as the bars' frames and fill.
const STEM_WIDTH: float = 1.5
const STEM_OUTLINE: float = 3.5
const STEM_DOT: float = 2.5

## How many units' heights `_figures` keeps at most: a party and a few rooms' enemies.
const FIGURES_KEPT: int = 32
## Processed after every node at the default priority (0), the camera rig and `PlayerInput` among them,
## whose key turn moves the camera in its `_process()`: the marks are placed from where the camera is
## this frame, whatever the order of the nodes in the tree.
const PROCESS_AFTER_CAMERA: int = 100

## The words under the bars: as the party panels say them, and the stun of a Rite.
const FEEDING_TEXT: String = "Feeding"
const FURY_TEXT: String = "The Fury"
const STILLED_TEXT: String = "Stilled"
## Under an enemy who has just loosed a bolt, for `SHOT_WORD_TIME` seconds: who shot.
const SHOOTING_TEXT: String = "Shooting"
const SHOT_WORD_TIME: float = 2.0
## The streak drawn over a bolt in flight (`Bolt`), from its tail to its head: so long in metres, pale,
## outlined dark, as the stems are.
const STREAK_LENGTH: float = 1.2
const STREAK_COLOUR: Color = Color(1.0, 0.95, 0.8)
const STREAK_WIDTH: float = 2.0

## The pointer's label: what a click would do to what it names. A Rite and its target are written
## "Rite — target", with the dash the other labels use (the shipped fonts have no arrow), the same in
## both languages.
const RITE_TEXT: String = "%s — %s"
const ATTACK_TEXT: String = "%s — attack"
const FEED_TEXT: String = "%s — feed"
const SELECT_TEXT: String = "%s — select"
const TALK_TEXT: String = "%s — talk"
const USE_TEXT: String = "%s — use"
## The label on a wheel of a lock (`Wheel`).
const TURN_TEXT: String = "Turn the wheel"
## The label on a wheel that has a name (`Wheel.display_name`), filled with it.
const TURN_NAMED_TEXT: String = "Turn %s"
## A walk that would wade (`ClickIntent.wades`), with a ring where it ends.
const WADE_TEXT: String = "Wade"
## The label's place from the pointer, its font size, padding and back.
const LABEL_OFFSET: Vector2 = Vector2(18.0, 18.0)
const LABEL_SIZE: int = 17
const LABEL_PADDING: Vector2 = Vector2(7.0, 3.0)
const LABEL_BACK: Color = Color(0.04, 0.03, 0.03, 0.78)
## The ring at the feet of the fighter a click would act on: radius in metres, points, colours.
const RING_RADIUS: float = 0.5
const RING_POINTS: int = 24
const RING_ENEMY: Color = Color(0.98, 0.62, 0.42)
const RING_FRIEND: Color = Color(0.9, 0.88, 0.8)
## The ring where a walk that wades ends: the cold of water, not a fighter's colour.
const RING_WATER: Color = Color(0.55, 0.78, 0.95)
## The ring's line and its dark outline, thin: it is drawn under every mark, and the hovered figure's
## own mark (its bar shown even when whole, its frame and stem in the ring's colour, the stem wider)
## says whose feet it is at.
const RING_WIDTH: float = 1.5
const RING_OUTLINE: float = 3.0
const HOVERED_STEM_WIDTH: float = 2.5

## What a mark shows beside its bar.
enum Drop { NONE, SHOWN, PULSING, DRAINING }

## What is drawn for one fighter, in this control's coordinates (as the HUD's). Reused from frame to
## frame.
class Mark:
	var unit: Unit
	var enemy: bool = false
	## Whether the pointer's label acts on this fighter: the one with the ring at its feet.
	var hovered: bool = false
	var sergeant: bool = false
	## Where the head is on screen.
	var head: Vector2 = Vector2.ZERO
	## The bar's rect, with its frame, drawn when `bar_shown`; and everything the mark draws, which
	## nudging keeps apart.
	var bar: Rect2 = Rect2()
	var bar_shown: bool = false
	var whole: Rect2 = Rect2()
	var share: float = 1.0
	## The share of the bar's width lost to tiredness, drawn grey at its right end; 0 for none.
	var lost: float = 0.0
	var drop: Drop = Drop.NONE
	## For a draining drop, the share of it still full.
	var drop_full: float = 1.0
	var drop_rect: Rect2 = Rect2()
	var chevron: Rect2 = Rect2()
	## The bar's frame thickness.
	var frame: float = 1.0
	## The word under the bar and the name over it, translated; empty for none.
	var word: String = ""
	var word_at: Vector2 = Vector2.ZERO
	var word_bottom: float = 0.0
	var name: String = ""
	var name_at: Vector2 = Vector2.ZERO
	## The stem from under the bar (or its word) down to the head; drawn when it has length.
	var stem_start: Vector2 = Vector2.ZERO
	var drawn: bool = false

	func shift(by: float) -> void:
		bar.position.y += by
		whole.position.y += by
		drop_rect.position.y += by
		chevron.position.y += by
		word_at.y += by
		word_bottom += by
		name_at.y += by

	func shift_sideways(by: float) -> void:
		bar.position.x += by
		whole.position.x += by
		drop_rect.position.x += by
		chevron.position.x += by
		word_at.x += by
		name_at.x += by


## The screen's device pixels per CSS pixel (the browser's `devicePixelRatio`); 0 reads it from the
## display. Set by the tests to stand for another screen.
var screen_scale: float = 0.0

var _input: PlayerInput
var _party: Party
var _encounter: Encounter
var _covered: Callable = Callable()
var _taken: Callable = Callable()
var _clickable_at: Callable = Callable()

## The marks of this frame: the first `_count` of `_pool`.
## The clock fight's mark (`seal_bar_shown()`): its bar, its fill, the name over it and where.
var _seal_shown: bool = false
var _seal_bar: Rect2 = Rect2()
var _seal_share: float = 0.0
var _seal_name: String = ""
var _seal_name_at: Vector2 = Vector2.ZERO
var _pool: Array[Mark] = []
var _count: int = 0
var _fight_on: bool = false
var _showing: bool = false
## The HUD's own rects this frame, where nothing is drawn, and those of them near the marks.
var _taken_rects: Array[Rect2] = []
var _near_rects: Array[Rect2] = []
## The words, translated, kept until the language changes.
var _feeding: String = ""
var _fury: String = ""
var _stilled: String = ""
var _shooting: String = ""
## The bolts in flight this frame, as pairs of screen points, tail then head.
var _streaks: PackedVector2Array = PackedVector2Array()
var _font: Font
## The pointer's label this frame, translated (empty for none), where it is drawn, and the unit whose
## feet get the ring (null for none), with the ring's points on screen.
var _hover_text: String = ""
var _hover_box: Rect2 = Rect2()
var _ring_unit: Unit
## Where a walk that wades would end, when the ring marks that place rather than a fighter; null
## otherwise.
var _ring_ground: Variant = null
var _ring: PackedVector2Array = PackedVector2Array()
## The ring's points on a circle of radius 1: (cos, sin) of each angle.
var _circle: PackedVector2Array = PackedVector2Array()
## Time spent placing and drawing the marks, for the cost test.
var _cost_usec: int = 0
var _cost_frames: int = 0
## Whether the mouse is over the world this frame, and where.
var _pointing: bool = false
var _pointer: Vector2 = Vector2.ZERO
## This control's pixels to one pixel as seen on screen, this frame, between 1 and `MAX_PER_REAL`.
var _per_real: float = 1.0
## The font sizes of the words under the bars and the names over them this frame, with their floors.
var _word_size: int = WORD_SIZE
var _name_size: int = NAME_SIZE
## The sizes of the texts drawn, by font size and text, kept until the language changes.
var _sizes: Dictionary[int, Dictionary] = {}
## Of each unit seen, what does not change: its height (x) and its rank (y): 2 a named enemy, 1 a
## sergeant, 0 anyone else.
## Forgotten when no fight is on, or once it holds more than `FIGURES_KEPT`.
var _figures: Dictionary[Unit, Vector2] = {}
## The marks' wholes as `_nudge()` has placed them, in its order, edge by edge; and the spans of
## distance `_move_least()` finds forbidden going up, left and right.
var _placed_x0: PackedFloat32Array = PackedFloat32Array()
var _placed_y0: PackedFloat32Array = PackedFloat32Array()
var _placed_x1: PackedFloat32Array = PackedFloat32Array()
var _placed_y1: PackedFloat32Array = PackedFloat32Array()
var _up_spans: PackedVector2Array = PackedVector2Array()
var _left_spans: PackedVector2Array = PackedVector2Array()
var _right_spans: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	process_priority = PROCESS_AFTER_CAMERA
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_font = get_theme_font(&"font", &"Label")
	_ring.resize(RING_POINTS + 1)
	_circle.resize(RING_POINTS + 1)
	for i: int in RING_POINTS + 1:
		_circle[i] = Vector2.from_angle(TAU * i / RING_POINTS)
	_show_texts()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_show_texts()


func _show_texts() -> void:
	_sizes.clear()
	_feeding = tr(FEEDING_TEXT)
	_fury = tr(FURY_TEXT)
	_stilled = tr(STILLED_TEXT)
	_shooting = tr(SHOOTING_TEXT)


## Follows the fight of `encounter` and the members of `party` through `input` (its camera, its pointer
## and its picking). `covered` answers, with no arguments, whether the screen is taken and the aids
## hide; `taken`, called with an `Array[Rect2]` to fill, gives the HUD's rects nothing is drawn over;
## `clickable_at`, called with a point, the part of the HUD that takes a click there, or null
## (`Hud.clickable_at()`).
func setup(input: PlayerInput, party: Party, encounter: Encounter, covered: Callable, taken: Callable,
		clickable_at: Callable = Callable()) -> void:
	_input = input
	_party = party
	_encounter = encounter
	_covered = covered
	_taken = taken
	_clickable_at = clickable_at


func _process(_delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	_place()
	queue_redraw()
	_cost_usec += Time.get_ticks_usec() - started
	_cost_frames += 1


## Whether the clock fight's bar is drawn over the figure kept at the room's place.
func seal_bar_shown() -> bool:
	return _seal_shown


func seal_bar_rect() -> Rect2:
	return _seal_bar


## How far the bar is filled, from 0 to 1: the share of the clock run.
func seal_bar_share() -> float:
	return _seal_share


func seal_name() -> String:
	return _seal_name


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


## How full the red of `unit`'s bar is, from 0 to 1, against its red's own span: its health against
## its maximum now, a tired guard's against its tired maximum (as the feed gate reads it); 0 without a
## bar.
func bar_share(unit: Unit) -> float:
	var mark: Mark = _mark_of(unit)
	return mark.share if mark != null and mark.bar_shown else 0.0


## The share of `unit`'s bar, at its right end, drawn grey beyond a notch for the strength a tired guard
## lost to tiredness: its maximum as tuned is the bar's whole width. 0 for an untired unit or no bar.
func lost_share(unit: Unit) -> float:
	var mark: Mark = _mark_of(unit)
	return mark.lost if mark != null and mark.bar_shown else 0.0


func bar_colour(unit: Unit) -> Color:
	var mark: Mark = _mark_of(unit)
	return ENEMY_RED if mark != null and mark.enemy else PARTY_RED


func has_chevron(unit: Unit) -> bool:
	var mark: Mark = _mark_of(unit)
	return mark != null and mark.sergeant


## The rect of `unit`'s chevron; empty for none.
func chevron_rect(unit: Unit) -> Rect2:
	var mark: Mark = _mark_of(unit)
	return mark.chevron if mark != null and mark.sergeant else Rect2()


## The thickness of the frame of `unit`'s bar, in this control's pixels; 0 without a bar.
func frame_width(unit: Unit) -> float:
	var mark: Mark = _mark_of(unit)
	return mark.frame if mark != null and mark.bar_shown else 0.0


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


## How the drop beside `unit`'s bar is drawn: the feed mark's full drop (shown or pulsing), or hollow and
## draining while a party member drinks from him; NONE for none.
func drop_look(unit: Unit) -> MarkShapes.DropLook:
	match drop_of(unit):
		Drop.SHOWN, Drop.PULSING:
			return MarkShapes.DropLook.FULL
		Drop.DRAINING:
			return MarkShapes.DropLook.DRAINING
	return MarkShapes.DropLook.NONE


## Whether the drop beside `unit`'s bar pulses: only the feed drop, while a click on him would feed.
func drop_pulses(unit: Unit) -> bool:
	return drop_of(unit) == Drop.PULSING


## The rect of the drop beside `unit`'s bar; empty when none.
func drop_rect(unit: Unit) -> Rect2:
	var mark: Mark = _mark_of(unit)
	return mark.drop_rect if mark != null and mark.drop != Drop.NONE else Rect2()


## Where the stem of `unit`'s mark leaves it (under its bar, or under the word below the bar), and
## where it ends, on the head; both zero when nothing is drawn for `unit`.
func stem_start(unit: Unit) -> Vector2:
	var mark: Mark = _mark_of(unit)
	return mark.stem_start if mark != null else Vector2.ZERO


func stem_end(unit: Unit) -> Vector2:
	var mark: Mark = _mark_of(unit)
	return mark.head if mark != null else Vector2.ZERO


## Whether any mark is drawn over `point`.
func is_drawn_over(point: Vector2) -> bool:
	for i: int in _count:
		if _pool[i].drawn and _pool[i].whole.has_point(point):
			return true
	return false


## The font sizes of the words under the bars and of the names over them this frame.
func word_font_size() -> int:
	return _word_size


func name_font_size() -> int:
	return _name_size


## Starts the cost count afresh.
func reset_cost() -> void:
	_cost_usec = 0
	_cost_frames = 0


func frames_measured() -> int:
	return _cost_frames


## Milliseconds a frame spent placing and drawing the marks since `reset_cost()`.
func cost_per_frame_ms() -> float:
	return _cost_usec / 1000.0 / maxi(_cost_frames, 1)


## What the pointer's label says, translated; empty when there is none.
func hover_text() -> String:
	return _hover_text


## Where the pointer's label is drawn; empty when there is none.
func hover_rect() -> Rect2:
	return _hover_box if not _hover_text.is_empty() else Rect2()


## The unit whose mark is drawn as the hovered one (the ring's), or null.
func hovered_unit() -> Unit:
	for i: int in _count:
		if _pool[i].drawn and _pool[i].hovered and is_instance_valid(_pool[i].unit):
			return _pool[i].unit
	return null


## The unit whose feet the pointer's ring marks, or null.
func ring_unit() -> Unit:
	return _ring_unit if is_instance_valid(_ring_unit) else null


## Where the pointer's ring marks the end of a walk that wades, or null.
func ring_ground() -> Variant:
	return _ring_ground


## The drawn mark of `unit`, or null.
func _mark_of(unit: Unit) -> Mark:
	for i: int in _count:
		if _pool[i].unit == unit:
			return _pool[i] if _pool[i].drawn else null
	return null


## Places this frame's marks.
func _place() -> void:
	_count = 0
	_streaks.clear()
	_hover_text = ""
	_ring_unit = null
	_ring_ground = null
	_seal_shown = false
	_showing = _input != null and _encounter != null and not (_covered.is_valid() and _covered.call())
	_fight_on = _encounter != null and _encounter.enemies_awake() > 0
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not _showing or camera == null:
		return
	_per_real = _per_real_pixel()
	_word_size = maxi(WORD_SIZE, ceili(TEXT_MIN_REAL * _per_real))
	_name_size = maxi(NAME_SIZE, ceili(TEXT_MIN_REAL * _per_real))
	_pointing = _input.is_pointing()
	_pointer = _input.pointer_position()
	_taken_rects.clear()
	if _taken.is_valid():
		_taken.call(_taken_rects)
	_point(camera)
	if not _fight_on:
		_figures.clear()
		return
	_place_streaks(camera)
	if _figures.size() > FIGURES_KEPT:
		# Rooms left with their fight on: the freed enemies' entries go.
		_figures.clear()
	var width: float = _bar_width()
	for member: Unit in _party.members:
		# One standing out of the fight is not in it.
		if not member.standing_out:
			_add(member, false, camera, width)
	for enemy: Unit in _encounter.enemies:
		# An enemy standing as scenery until the story wakes it is not in the fight.
		if not _encounter.is_staged(enemy):
			_add(enemy, true, camera, width)
	_nudge()
	_place_seal(camera, width)
	# Only the HUD's parts near the marks need be looked at for each.
	var all: Rect2 = _pool[0].whole if _count > 0 else Rect2()
	for i: int in range(1, _count):
		all = all.merge(_pool[i].whole)
	_near_rects.clear()
	for rect: Rect2 in _taken_rects:
		if rect.intersects(all):
			_near_rects.append(rect)
	for i: int in _count:
		var mark: Mark = _pool[i]
		if _near_rects.any(mark.whole.intersects):
			mark.drawn = false
		_place_stem(mark)


## The clock fight's bar over the kept figure, while the fight with a clock is on and not won, unless
## it would fall under a part of the HUD.
func _place_seal(camera: Camera3D, width: float) -> void:
	if _encounter.room_clock() <= 0.0 or _encounter.is_won():
		return
	# Hers who goes with this party (a place of another game's room is no concern of this one's).
	var kept: Array[Unit] = InviolablePlace.keepers().filter(func(unit: Unit) -> bool:
		return _party.followers.has(unit) or _party.members.has(unit))
	if kept.is_empty():
		return
	var keeper: Unit = kept[0]
	# Kneeling at her task: her head is about two thirds of her height up.
	var top: Vector3 = keeper.global_position + Vector3.UP * _height_of(keeper) * SEAL_HEAD
	if camera.is_position_behind(top):
		return
	var head: Vector2 = camera.unproject_position(top)
	var bar_width: float = width * NAMED_WIDTH
	var bar_height: float = maxf(clampf(BAR_SIZE.y * width / BAR_SIZE.x, 4.0, 7.0), BAR_MIN_REAL * _per_real)
	_seal_bar = Rect2(head.x - bar_width / 2.0, head.y - BAR_ABOVE - bar_height, bar_width, bar_height)
	_seal_share = _encounter.clock_progress()
	_seal_name = tr(keeper.display_name) if not keeper.display_name.is_empty() else String(keeper.name)
	var name_size: Vector2 = _text_size(_seal_name, _name_size)
	_seal_name_at = Vector2(head.x - name_size.x / 2.0, _seal_bar.position.y - 3.0)
	var whole := Rect2(_seal_name_at.x, _seal_name_at.y - name_size.y, name_size.x, name_size.y).merge(_seal_bar)
	_seal_shown = not _taken_rects.any(whole.intersects)


## Adds the mark of `unit`, if it has one (alive, in front of the camera, and hurt or with a word, a
## name or a drop to show), laid out round its head.
func _add(unit: Unit, enemy: bool, camera: Camera3D, width: float) -> void:
	if not is_instance_valid(unit) or not unit.is_alive():
		return
	var known: Variant = _figures.get(unit)
	if known == null:
		var rank: float = 0.0
		if enemy and unit.named:
			rank = 2.0
		elif enemy and Encounter.is_sergeant(unit):
			rank = 1.0
		known = Vector2(_height_of(unit), rank)
		_figures[unit] = known
	var figure: Vector2 = known
	var top: Vector3 = unit.global_position + Vector3.UP * figure.x
	if camera.is_position_behind(top):
		return
	if _count == _pool.size():
		_pool.append(Mark.new())
	var mark: Mark = _pool[_count]
	mark.unit = unit
	mark.enemy = enemy
	mark.sergeant = figure.y > 0.0
	mark.head = camera.unproject_position(top)
	# The bar's width is its maximum as tuned; a tired guard's lost share is grey at its end, and its red
	# fills against what it has left, as the feed gate reads it.
	var health: int = unit.stats.health
	var full: int = unit.full_health()
	mark.share = float(health) / unit.stats.max_health
	mark.lost = 1.0 - float(unit.stats.max_health) / full
	mark.hovered = unit == _ring_unit
	# The hovered figure's bar shows even when whole, so the label's target has its own mark.
	var named: bool = figure.y > 1.0
	mark.bar_shown = health < full or mark.hovered or named
	var stilled: bool = unit.is_stunned() and not unit.has_effect(Feeder.FED_ON)
	mark.word = _word_for(unit, stilled)
	mark.drop = Drop.NONE
	if enemy:
		mark.drop = _drop_for(unit, mark)
	var bar_width: float = width * (NAMED_WIDTH if named else SERGEANT_WIDTH if mark.sergeant else 1.0)
	var bar_height: float = maxf(clampf(BAR_SIZE.y * width / BAR_SIZE.x, 4.0, 7.0), BAR_MIN_REAL * _per_real)
	mark.frame = 1.0
	if mark.sergeant:
		# The gold frame thicker, the bar taller by as much, so its fill keeps its height.
		mark.frame = maxf(1.0, SERGEANT_FRAME_REAL * _per_real)
		bar_height += 2.0 * (mark.frame - 1.0)
	mark.bar = Rect2(mark.head.x - bar_width / 2.0, mark.head.y - BAR_ABOVE - bar_height, bar_width, bar_height)
	mark.name = ""
	if mark.sergeant and (named or stilled or unit == _ring_unit or _pointer_near(mark.bar)):
		mark.name = tr(unit.display_name)
	if not mark.bar_shown and not mark.sergeant and mark.word.is_empty() and mark.name.is_empty() and mark.drop == Drop.NONE:
		return
	_count += 1
	mark.drawn = true
	_lay_out(mark)


## Places the chevron, the drop, the word and the name round the bar, and the whole they make.
func _lay_out(mark: Mark) -> void:
	var middle: float = mark.bar.get_center().y
	mark.whole = mark.bar
	mark.chevron = Rect2()
	if mark.sergeant:
		# At the bar's left end; a whole sergeant, with no bar, shows the chevron alone where it would be.
		var chevron: Vector2 = CHEVRON_SIZE * maxf(1.0, CHEVRON_MIN_REAL * _per_real / CHEVRON_SIZE.y)
		var left: float = mark.bar.position.x - SPACE - chevron.x if mark.bar_shown else mark.bar.get_center().x - chevron.x / 2.0
		mark.chevron = Rect2(left, middle - chevron.y / 2.0, chevron.x, chevron.y)
		mark.whole = mark.chevron if not mark.bar_shown else mark.whole.merge(mark.chevron)
	if mark.drop != Drop.NONE:
		var drop_height: float = maxf(DROP_HEIGHT, DROP_MIN_REAL * _per_real)
		var drop_width: float = drop_height * MarkShapes.DROP_ASPECT
		mark.drop_rect = Rect2(mark.bar.end.x + SPACE, middle - drop_height / 2.0, drop_width, drop_height)
		mark.whole = mark.whole.merge(mark.drop_rect)
	if not mark.word.is_empty():
		var size: Vector2 = _text_size(mark.word, _word_size)
		mark.word_at = Vector2(mark.bar.get_center().x - size.x / 2.0, mark.bar.end.y + 1.0 + _font.get_ascent(_word_size))
		mark.word_bottom = mark.bar.end.y + 1.0 + size.y
		mark.whole = mark.whole.merge(Rect2(mark.word_at.x, mark.bar.end.y + 1.0, size.x, size.y))
	if not mark.name.is_empty():
		var size: Vector2 = _text_size(mark.name, _name_size)
		var top: float = mark.bar.position.y - 1.0 - size.y
		mark.name_at = Vector2(mark.bar.get_center().x - size.x / 2.0, top + _font.get_ascent(_name_size))
		mark.whole = mark.whole.merge(Rect2(mark.name_at.x, top, size.x, size.y))


## Finds what a click at the pointer would do and words the label for it; rings the fighter it acts
## on. Fighters are named only in a fight, people and doors always. Over a part of the HUD that takes
## clicks, the label says what the click there does, never what lies behind it: a panel's member to
## select (or the Rite waiting, on them), a Gift button's Rite, nothing for the `?` button.
func _point(camera: Camera3D) -> void:
	if not _input.is_pointing():
		_point_on_hud()
		return
	var at: Vector2 = _input.pointer_position()
	var intent: ClickIntent = _input.intent_at(at)
	var target: Unit = null
	match intent.action:
		ClickIntent.Action.RITE:
			if intent.rite_lands:
				_hover_text = _rite_text(intent.gift_index, intent.unit)
				target = intent.unit
		ClickIntent.Action.ATTACK:
			_hover_text = tr(ATTACK_TEXT) % tr(intent.unit.display_name)
			target = intent.unit
		ClickIntent.Action.FEED:
			_hover_text = tr(FEED_TEXT) % tr(intent.unit.display_name)
			target = intent.unit
		ClickIntent.Action.SELECT:
			_hover_text = tr(SELECT_TEXT) % tr(intent.unit.display_name)
			target = intent.unit
		ClickIntent.Action.USE:
			_hover_text = _use_text(intent.thing)
		ClickIntent.Action.MOVE, ClickIntent.Action.NONE:
			# A follower is named, and nothing more: a click there walks to the ground under her.
			var figure: Follower = Picker.figure_at(camera, at)
			if figure != null:
				_hover_text = tr(figure.display_name)
			elif intent.wades:
				# The walk is slow, and says so before it is made, with a ring where it ends.
				_hover_text = tr(WADE_TEXT)
				_ring_ground = intent.ground
	if target != null and not _fight_on:
		_hover_text = ""
		return
	if _hover_text.is_empty():
		return
	_hover_box = _label_place(at, _text_size(_hover_text, LABEL_SIZE) + LABEL_PADDING * 2.0)
	if target != null or _ring_ground != null:
		_ring_unit = target
		var feet: Vector3 = (target.global_position if target != null else _ring_ground as Vector3) + Vector3.UP * FloorRing.LIFT
		for i: int in RING_POINTS + 1:
			_ring[i] = camera.unproject_position(feet + Vector3(_circle[i].x, 0.0, _circle[i].y) * RING_RADIUS)


## The label over the part of the HUD under the mouse, if it takes clicks.
func _point_on_hud() -> void:
	if not _input.is_mouse_in() or not _clickable_at.is_valid():
		return
	var at: Vector2 = _input.mouse_position()
	var part: Control = _clickable_at.call(at)
	if part is PartyMemberPanel:
		var member: Unit = (part as PartyMemberPanel).unit()
		if not is_instance_valid(member):
			return
		var intent: ClickIntent = _input.member_intent(member)
		match intent.action:
			ClickIntent.Action.RITE:
				_hover_text = _rite_text(intent.gift_index, member)
			ClickIntent.Action.SELECT:
				_hover_text = tr(SELECT_TEXT) % tr(member.display_name)
	elif part is GiftButton:
		var gift: Gift = (part as GiftButton).gift()
		if gift != null:
			_hover_text = tr(gift.display_name)
	if not _hover_text.is_empty():
		_hover_box = _label_beside(part.get_global_rect(), at, _text_size(_hover_text, LABEL_SIZE) + LABEL_PADDING * 2.0)


## Where a label of `size` goes for the pointer at `at` over the HUD's part `rect`, which would hide it
## if it were drawn by the pointer: beside the part, right, left, above or below it, level with the
## pointer, past any other part of the HUD in the way; the first that stays in the view and off the
## HUD, else the first in the view.
func _label_beside(rect: Rect2, at: Vector2, size: Vector2) -> Rect2:
	var view := Rect2(Vector2.ZERO, _view_size())
	var fallback := Rect2()
	var directions: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]
	for direction: Vector2 in directions:
		var box := Rect2(at - size / 2.0, size)
		if direction.x > 0.0:
			box.position.x = rect.end.x + SPACE
		elif direction.x < 0.0:
			box.position.x = rect.position.x - SPACE - size.x
		elif direction.y < 0.0:
			box.position.y = rect.position.y - SPACE - size.y
		else:
			box.position.y = rect.end.y + SPACE
		# Past the parts in its way, in the same direction, a few at most.
		for step: int in 4:
			var hit: Rect2 = _taken_at(box)
			if not hit.has_area():
				break
			if direction.x > 0.0:
				box.position.x = hit.end.x + SPACE
			elif direction.x < 0.0:
				box.position.x = hit.position.x - SPACE - size.x
			elif direction.y < 0.0:
				box.position.y = hit.position.y - SPACE - size.y
			else:
				box.position.y = hit.end.y + SPACE
		box.position.x = clampf(box.position.x, 0.0, maxf(view.size.x - size.x, 0.0))
		box.position.y = clampf(box.position.y, 0.0, maxf(view.size.y - size.y, 0.0))
		if not view.encloses(box):
			continue
		if not _on_taken(box):
			return box
		if not fallback.has_area():
			fallback = box
	return fallback if fallback.has_area() else Rect2(at + LABEL_OFFSET, size)


## The first of the HUD's parts on show that `box` overlaps; empty for none.
func _taken_at(box: Rect2) -> Rect2:
	for rect: Rect2 in _taken_rects:
		if rect.intersects(box):
			return rect
	return Rect2()


## "Rite — target" for the controlled unit's Gift at `index` on `target`.
func _rite_text(index: int, target: Unit) -> String:
	var gifts := _input.unit.get_node_or_null(^"Gifts") as GiftUser
	return tr(RITE_TEXT) % [tr(gifts.gift(index).display_name), tr(target.display_name)]


## Where a label of `size` goes by the pointer at `at`: below and right of it, else on another side
## of it, the first that stays in the view and off the HUD's parts on show; if none does, the first in
## the view.
func _label_place(at: Vector2, size: Vector2) -> Rect2:
	var view := Rect2(Vector2.ZERO, _view_size())
	var fallback := Rect2(at + LABEL_OFFSET, size)
	var in_view: bool = false
	for side: int in 4:
		var place: Vector2 = at + LABEL_OFFSET
		if side & 1:
			place.x = at.x - LABEL_OFFSET.x - size.x
		if side & 2:
			place.y = at.y - LABEL_OFFSET.y - size.y
		var box := Rect2(place, size)
		if not view.encloses(box):
			continue
		if not _on_taken(box):
			return box
		if not in_view:
			fallback = box
			in_view = true
	return fallback


func _on_taken(box: Rect2) -> bool:
	for rect: Rect2 in _taken_rects:
		if rect.intersects(box):
			return true
	return false


## How many of this control's pixels make one pixel as seen on screen: above 1 when the window, counted
## in pixels as seen, is smaller than the interface's base size, which then scales down as a whole;
## never under 1 nor over `MAX_PER_REAL`.
func _per_real_pixel() -> float:
	var scale: float = get_global_transform_with_canvas().get_scale().y * get_viewport().get_final_transform().get_scale().y
	if scale <= 0.0:
		return 1.0
	var screen: float = screen_scale if screen_scale > 0.0 else DisplayServer.screen_get_scale()
	return clampf(maxf(screen, 1.0) / scale, 1.0, MAX_PER_REAL)


## The size of `text` drawn at `font_size`, measured once.
func _text_size(text: String, font_size: int) -> Vector2:
	var known: Dictionary = _sizes.get(font_size, {})
	if known.is_empty():
		_sizes[font_size] = known
	var size: Variant = known.get(text)
	if size == null:
		size = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		known[text] = size
	return size


## The size of the view this control covers.
func _view_size() -> Vector2:
	return get_viewport_rect().size


## The label for using `thing`: talking to a person, using anything else.
static func _use_text(thing: Interactable) -> String:
	if thing is Npc:
		return TranslationServer.translate(TALK_TEXT) % DialogueRunner.speaker_name((thing as Npc).label)
	if thing is Wheel:
		var wheel_name: String = (thing as Wheel).display_name
		if wheel_name.is_empty():
			return TranslationServer.translate(TURN_TEXT)
		return TranslationServer.translate(TURN_NAMED_TEXT) % TranslationServer.translate(wheel_name)
	var name: String = (thing as Door).shown_name() if thing is Door else thing.label
	if name.is_empty():
		return ""
	return TranslationServer.translate(USE_TEXT) % TranslationServer.translate(name)


## The word for `unit`: the Fury, then feeding, then stilled; empty for none.
func _word_for(unit: Unit, stilled: bool) -> String:
	if unit.is_in_fury():
		return _fury
	if unit.is_feeding():
		return _feeding
	if stilled:
		return _stilled
	var weapon := unit.get_node_or_null(^"Ranged") as RangedAttack
	if weapon != null and weapon.since_shot() < SHOT_WORD_TIME:
		return _shooting
	var aimed: String = _aimed_word(unit)
	if not aimed.is_empty():
		return aimed
	return _rite_word(unit)


## The name of a Rite an enemy with Rites of her own is announcing at `unit` (her Eye, seen coming at
## the member she is about to still), for the tell's length; empty for none.
func _aimed_word(unit: Unit) -> String:
	for node: Node in get_tree().get_nodes_in_group(&"units"):
		var gifts := node.get_node_or_null(^"Gifts") as GiftUser
		if gifts != null and not gifts.pays_blood and gifts.announced() >= 0 and gifts.announced_target() == unit:
			return tr(gifts.gift(gifts.announced()).display_name)
	return ""


## For an enemy with Rites of her own: the name of the Rite she announces, else of the Rite on her
## (her Iron Sinew); empty for none, and for every party member, whose Rites are shown as they were.
func _rite_word(unit: Unit) -> String:
	var gifts := unit.get_node_or_null(^"Gifts") as GiftUser
	# A party member pays Blood for his Rites: his are shown as they always were.
	if gifts == null or gifts.pays_blood:
		return ""
	if gifts.announced() >= 0:
		return tr(gifts.gift(gifts.announced()).display_name)
	for index: int in gifts.count():
		var gift: Gift = gifts.gift(index)
		if gift.targeting == Gift.Targeting.SELF and unit.has_effect(gift.id):
			return tr(gift.display_name)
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
	if not _pointing:
		return false
	var at: Vector2 = _pointer
	var nearest := Vector2(clampf(at.x, rect.position.x, rect.end.x), clampf(at.y, rect.position.y, rect.end.y))
	return at.distance_to(nearest) <= NAME_NEAR


## Moves marks apart, the nearest the camera (lowest on screen) keeping its place: each other one that
## overlaps one already placed goes sideways or up, whichever keeps it nearer its head, by up to
## `MAX_SIDE` or `MAX_RISE`. Where neither clears it, it goes as little as lets it overlap no mark by
## more than `OVERLAP_ALLOWED` of their heights: up, sideways, or sideways from `MAX_RISE` up; failing
## all, it rises `MAX_RISE` and stops there.
func _nudge() -> void:
	# Insertion sort by head height, lowest on screen first: few marks, and no allocation.
	for i: int in range(1, _count):
		var mark: Mark = _pool[i]
		var j: int = i - 1
		while j >= 0 and _pool[j].head.y < mark.head.y:
			_pool[j + 1] = _pool[j]
			j -= 1
		_pool[j + 1] = mark
	_placed_x0.resize(_count)
	_placed_y0.resize(_count)
	_placed_x1.resize(_count)
	_placed_y1.resize(_count)
	for i: int in _count:
		var mark: Mark = _pool[i]
		if i > 0 and _hits(mark.whole, i):
			if not _move_least(mark, i, false, false) and not _move_least(mark, i, true, false):
				mark.shift(-MAX_RISE)
				_move_least(mark, i, true, true)
		_placed_x0[i] = mark.whole.position.x
		_placed_y0[i] = mark.whole.position.y
		_placed_x1[i] = mark.whole.end.x
		_placed_y1[i] = mark.whole.end.y


## Whether `rect` overlaps any of the first `placed` marks.
func _hits(rect: Rect2, placed: int) -> bool:
	var x0: float = rect.position.x
	var y0: float = rect.position.y
	var x1: float = rect.end.x
	var y1: float = rect.end.y
	for j: int in placed:
		if x0 < _placed_x1[j] and x1 > _placed_x0[j] and y0 < _placed_y1[j] and y1 > _placed_y0[j]:
			return true
	return false


## Moves `mark` the least of up, left and right that clears it of the first `placed` marks, within
## `MAX_RISE` of its natural place and `MAX_SIDE` either side; sideways where that is no further; only
## sideways once `risen` (by `MAX_RISE`). With `loose`, clear enough is overlapping none by more than
## `OVERLAP_ALLOWED` of the height of the smaller of the two. Whether one did.
## Each mark in the way forbids a span of distances in each direction, those at which the two would
## overlap; the move is the least distance in none of them.
func _move_least(mark: Mark, placed: int, loose: bool, risen: bool) -> bool:
	var x0: float = mark.whole.position.x
	var y0: float = mark.whole.position.y
	var x1: float = mark.whole.end.x
	var y1: float = mark.whole.end.y
	var height: float = y1 - y0
	_up_spans.clear()
	_left_spans.clear()
	_right_spans.clear()
	for j: int in placed:
		var ox0: float = _placed_x0[j]
		var oy0: float = _placed_y0[j]
		var ox1: float = _placed_x1[j]
		var oy1: float = _placed_y1[j]
		var allowed: float = minf(height, oy1 - oy0) * OVERLAP_ALLOWED if loose else 0.0
		if not risen and x0 < ox1 and x1 > ox0:
			_up_spans.append(Vector2(y0 - oy1 + allowed, y1 - oy0 - allowed + GAP))
		if minf(y1, oy1) - maxf(y0, oy0) > allowed:
			_left_spans.append(Vector2(x0 - ox1, x1 - ox0 + GAP))
			_right_spans.append(Vector2(ox0 - x1, ox1 - x0 + GAP))
	# Each looked for only as far as the nearer of those already found.
	var up: float = INF if risen else _least_free(_up_spans, MAX_RISE)
	var left: float = _least_free(_left_spans, minf(MAX_SIDE, up))
	var right: float = _least_free(_right_spans, minf(MAX_SIDE, minf(up, left)))
	var side: float = minf(left, right)
	if side == INF and up == INF:
		return false
	if side <= up:
		mark.shift_sideways(-left if left <= right else right)
	else:
		mark.shift(-up)
	return true


## The least distance from 0 up that lies in none of the open `spans` (each from x to y); INF once it is
## past `limit`.
static func _least_free(spans: PackedVector2Array, limit: float) -> float:
	var moved: float = 0.0
	var again: bool = true
	while again:
		again = false
		for span: Vector2 in spans:
			if span.x < moved and span.y > moved:
				moved = span.y
				again = true
		if moved > limit:
			return INF
	return moved


## Places the stem of `mark` from under its bar (or the word under it) down to its head: straight down
## where the bar is over the head, else from the end of the bar nearest the head. Drawn over every bar
## and outlined dark, a stem that crosses another's bar still reads as going past it to its own head.
static func _place_stem(mark: Mark) -> void:
	var under: float = mark.word_bottom if not mark.word.is_empty() else mark.bar.end.y
	mark.stem_start = Vector2(clampf(mark.head.x, mark.bar.position.x + 2.0, mark.bar.end.x - 2.0), under)


## The base bar width for the camera's zoom.
func _bar_width() -> float:
	var distance: float = _input.rig.distance if _input.rig != null else DEFAULT_DISTANCE
	return clampf(BAR_SIZE.x * pow(DEFAULT_DISTANCE / distance, ZOOM_FOLLOW), BAR_MIN_WIDTH, BAR_MAX_WIDTH)


## How tall `unit` stands, by its dress.
static func _height_of(unit: Unit) -> float:
	var visual := unit.get_node_or_null(^"Visual") as UnitVisual
	return visual.dress.height if visual != null and visual.dress != null else 1.8


static func _stem_colour(mark: Mark) -> Color:
	if not mark.enemy:
		return PARTY_FRAME
	return SERGEANT_FRAME if mark.sergeant else ENEMY_RED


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
	_draw_ring()
	_draw_streaks()
	# The bars first, then the stems over them, outlined dark so that one passing over another's bar
	# still reads, then what goes round the bars.
	for i: int in _count:
		var mark: Mark = _pool[i]
		if mark.drawn and mark.bar_shown:
			var inner: Rect2 = mark.bar.grow(-mark.frame)
			var span: float = inner.size.x * (1.0 - mark.lost)
			draw_rect(mark.bar, _ring_colour() if mark.hovered else _frame_colour(mark))
			draw_rect(inner, BAR_BACK)
			draw_rect(Rect2(inner.position, Vector2(span * mark.share, inner.size.y)),
					ENEMY_RED if mark.enemy else PARTY_RED)
			if mark.lost > 0.0:
				var notch: float = inner.position.x + span
				draw_rect(Rect2(notch, inner.position.y, inner.end.x - notch, inner.size.y), LOST_GREY)
				draw_line(Vector2(notch, mark.bar.position.y - 1.0), Vector2(notch, mark.bar.end.y + 1.0),
						NOTCH_COLOUR, NOTCH_WIDTH)
	for i: int in _count:
		var mark: Mark = _pool[i]
		if mark.drawn and mark.head.y - mark.stem_start.y > 1.0:
			var colour: Color = _ring_colour() if mark.hovered else _stem_colour(mark)
			var width: float = HOVERED_STEM_WIDTH if mark.hovered else STEM_WIDTH
			var dot := Rect2(mark.head - Vector2.ONE * STEM_DOT, Vector2.ONE * STEM_DOT * 2.0)
			draw_line(mark.stem_start, mark.head, TEXT_OUTLINE, width + STEM_OUTLINE - STEM_WIDTH)
			draw_rect(dot.grow(1.0), TEXT_OUTLINE)
			draw_line(mark.stem_start, mark.head, colour, width)
			draw_rect(dot, colour)
	for i: int in _count:
		var mark: Mark = _pool[i]
		if not mark.drawn:
			continue
		if mark.sergeant:
			MarkShapes.draw_chevron(self, mark.chevron)
		var drop_height: float = mark.drop_rect.size.y
		match mark.drop:
			Drop.SHOWN:
				MarkShapes.draw_drop(self, mark.drop_rect.get_center(), drop_height)
			Drop.PULSING:
				MarkShapes.draw_drop(self, mark.drop_rect.get_center(), drop_height * (1.0 + 0.12 * pulse), 1.0, pulse)
			Drop.DRAINING:
				MarkShapes.draw_draining_drop(self, mark.drop_rect.get_center(), drop_height, mark.drop_full)
		if not mark.word.is_empty():
			draw_string_outline(_font, mark.word_at, mark.word, HORIZONTAL_ALIGNMENT_LEFT, -1, _word_size, 4, TEXT_OUTLINE)
			draw_string(_font, mark.word_at, mark.word, HORIZONTAL_ALIGNMENT_LEFT, -1, _word_size, TEXT_COLOUR)
		if not mark.name.is_empty():
			draw_string_outline(_font, mark.name_at, mark.name, HORIZONTAL_ALIGNMENT_LEFT, -1, _name_size, 4, TEXT_OUTLINE)
			draw_string(_font, mark.name_at, mark.name, HORIZONTAL_ALIGNMENT_LEFT, -1, _name_size, NAME_COLOUR)
	if _seal_shown:
		var inner: Rect2 = _seal_bar.grow(-1.0)
		draw_rect(_seal_bar, SEAL_FRAME)
		draw_rect(inner, BAR_BACK)
		draw_rect(Rect2(inner.position, Vector2(inner.size.x * _seal_share, inner.size.y)), SEAL_GOLD)
		draw_string_outline(_font, _seal_name_at, _seal_name, HORIZONTAL_ALIGNMENT_LEFT, -1, _name_size, 4, TEXT_OUTLINE)
		draw_string(_font, _seal_name_at, _seal_name, HORIZONTAL_ALIGNMENT_LEFT, -1, _name_size, TEXT_COLOUR)
	_draw_pointer()
	_cost_usec += Time.get_ticks_usec() - started


## The bolts in flight (`Bolt`, the `&"bolts"` group) as streaks on screen, tail to head.
func _place_streaks(camera: Camera3D) -> void:
	for node: Node in get_tree().get_nodes_in_group(&"bolts"):
		var bolt := node as Bolt
		if bolt == null or not bolt.is_inside_tree():
			continue
		var head: Vector3 = bolt.global_position + bolt.direction * (Bolt.LENGTH * 0.5)
		var tail: Vector3 = head - bolt.direction * STREAK_LENGTH
		if camera.is_position_behind(head) or camera.is_position_behind(tail):
			continue
		_streaks.append(camera.unproject_position(tail))
		_streaks.append(camera.unproject_position(head))


## How many bolts in flight are drawn as streaks this frame.
func streaks_drawn() -> int:
	return _streaks.size() / 2


func _draw_streaks() -> void:
	for i: int in range(0, _streaks.size(), 2):
		draw_line(_streaks[i], _streaks[i + 1], TEXT_OUTLINE, STREAK_WIDTH + STEM_OUTLINE - STEM_WIDTH)
		draw_line(_streaks[i], _streaks[i + 1], STREAK_COLOUR, STREAK_WIDTH)


## The ring at the feet of the fighter a click would act on, under every mark.
func _draw_ring() -> void:
	# The unit picked this frame may have been freed since, as a room's enemies are on leaving it.
	if is_instance_valid(_ring_unit) or _ring_ground != null:
		draw_polyline(_ring, TEXT_OUTLINE, RING_OUTLINE, true)
		draw_polyline(_ring, _ring_colour(), RING_WIDTH, true)


## The ring's colour: warm for a foe of the controlled unit, bone for a friend.
func _ring_colour() -> Color:
	if _ring_ground != null:
		return RING_WATER
	var hostile: bool = (is_instance_valid(_ring_unit) and is_instance_valid(_input.unit)
			and _input.unit.is_hostile_to(_ring_unit))
	return RING_ENEMY if hostile else RING_FRIEND


func _draw_pointer() -> void:
	if _hover_text.is_empty():
		return
	draw_rect(_hover_box, LABEL_BACK)
	var baseline := Vector2(_hover_box.position.x + LABEL_PADDING.x, _hover_box.position.y + LABEL_PADDING.y + _font.get_ascent(LABEL_SIZE))
	draw_string(_font, baseline, _hover_text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, TEXT_COLOUR)
