class_name PartyMemberPanel
extends PanelContainer
## One party member in the HUD: the member's portrait, the name, health and Blood bars (health the
## taller, Blood the deeper, colder red), and whether the member is fallen, in the Fury or feeding. A
## left click asks to select the member. The left button is consumed; the right button and the wheel
## pass through to the world. Text and bars are written only when what they show changes.
## A member in trouble shows it on the panel: its frame pulses red while the member is under a third
## of health in a fight (`in_fight`, set by the HUD), and a small emptied drop (an outline only) shows
## by the name while the member is short of Blood (under a third): not the full drop beside a foe,
## which says he can be drunk from. A mortal member (`Unit.mortal`) shows no Blood bar and no drop.
## A member standing out of the fight (`Unit.standing_out`) is dimmed and says so; a click on his panel
## is still sent, and refused (`PlayerInput.press_member()`).

## The panel's alpha while its member stands out of the fight.
const ASIDE_ALPHA: float = 0.55

## The panel was clicked; the click is consumed, so it gives no order in the world.
signal pressed(unit: Unit)

## The theme's look for a selected member's panel.
const SELECTED_LOOK: StringName = &"SelectedPanel"
## Under this share of health in a fight, or of Blood, the member is in trouble.
const TROUBLE_SHARE: float = 1.0 / 3.0
## The pulsing frame's colour, width and the seconds one pulse takes; the drop's height.
const ALARM_COLOUR: Color = Color(0.95, 0.2, 0.12)
const ALARM_WIDTH: float = 4.0
const ALARM_PULSE: float = 0.9
const DROP_HEIGHT: float = 14.0

## Whether the room has a fight on; set by the HUD.
var in_fight: bool = false

var _unit: Unit
var _selected: bool = false
## How many times a text or a bar has been written, for the tests.
var _writes: int = 0

@onready var _portrait: TextureRect = %Portrait
@onready var _name_label: Label = %NameLabel
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _blood_bar: ProgressBar = %BloodBar
@onready var _state_label: Label = %StateLabel


func _ready() -> void:
	set_selected(false)


## Whether the alarm was drawn at the last redraw, so a redraw clears it once it ends.
var _alarm_drawn: bool = false


func _process(_delta: float) -> void:
	# Polled as well, since a feed's drinking starts with no signal.
	_show_state()
	if is_in_trouble() or is_short_of_blood() or _alarm_drawn:
		queue_redraw()


## Whether the member is in a fight and under `TROUBLE_SHARE` of health: the frame pulses.
func is_in_trouble() -> bool:
	return (in_fight and is_instance_valid(_unit) and _unit.is_alive()
			and _unit.stats.health < _unit.stats.max_health * TROUBLE_SHARE)


## The drop shown by the name: emptied while the member is short of Blood, else none.
func blood_drop() -> MarkShapes.DropLook:
	return MarkShapes.DropLook.EMPTIED if is_short_of_blood() else MarkShapes.DropLook.NONE


## Whether the member is under `TROUBLE_SHARE` of Blood: a drop shows by the name.
func is_short_of_blood() -> bool:
	return (is_instance_valid(_unit) and _unit.is_alive() and not _unit.mortal
			and _unit.stats.blood < _unit.stats.max_blood * TROUBLE_SHARE)


func _draw() -> void:
	_alarm_drawn = is_in_trouble() or is_short_of_blood()
	if is_in_trouble():
		var t: float = fmod(Time.get_ticks_msec() / 1000.0, ALARM_PULSE) / ALARM_PULSE
		var glow: float = 0.7 + 0.3 * cos(TAU * t)
		draw_rect(Rect2(Vector2.ONE * ALARM_WIDTH / 2.0, size - Vector2.ONE * ALARM_WIDTH), Color(ALARM_COLOUR, glow), false, ALARM_WIDTH)
	if is_short_of_blood():
		MarkShapes.draw_emptied_drop(self, Vector2(size.x - 14.0, 18.0), DROP_HEIGHT)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if button.pressed and is_instance_valid(_unit):
		pressed.emit(_unit)


## Follows `unit` from now on. A panel is bound once; the HUD makes new panels for a new party.
func bind(unit: Unit) -> void:
	_unit = unit
	_write(_name_label, tr(unit.display_name))
	_portrait.texture = Portraits.of_dress(_dress(unit))
	unit.stats.health_changed.connect(_on_health_changed)
	unit.stats.blood_changed.connect(_on_blood_changed)
	for changed: Signal in [unit.died, unit.revived]:
		changed.connect(_show_state.unbind(1))
	for changed: Signal in [unit.fury_started, unit.fury_ended, unit.feed_broken]:
		changed.connect(_show_state)
	unit.fed.connect(_show_state.unbind(1))
	unit.mortal_changed.connect(_show_blood_bar)
	_show_blood_bar()
	_on_health_changed(unit.stats.health, unit.stats.max_health)
	_on_blood_changed(unit.stats.blood, unit.stats.max_blood)
	_show_state()


func _show_blood_bar() -> void:
	_blood_bar.visible = not _unit.mortal
	queue_redraw()


func unit() -> Unit:
	return _unit


func set_selected(on: bool) -> void:
	_selected = on
	theme_type_variation = SELECTED_LOOK if on else &""


func is_selected() -> bool:
	return _selected


## How many times the panel has written a text or a bar since it was made.
func text_writes() -> int:
	return _writes


## Fallen, then standing aside, then The Fury, then Feeding, else empty.
func _show_state() -> void:
	var state: String = ""
	var aside: bool = is_instance_valid(_unit) and _unit.standing_out
	var alpha: float = ASIDE_ALPHA if aside else 1.0
	if modulate.a != alpha:
		modulate.a = alpha
	if not is_instance_valid(_unit):
		pass
	elif not _unit.is_alive():
		state = tr("Fallen")
	elif aside:
		state = tr("Stands aside")
	elif _unit.is_in_fury():
		state = tr("The Fury")
	elif _unit.is_feeding():
		state = tr("Feeding")
	_write(_state_label, state)


func _on_health_changed(current: int, maximum: int) -> void:
	_fill(_health_bar, current, maximum)


func _on_blood_changed(current: int, maximum: int) -> void:
	_fill(_blood_bar, current, maximum)


func _write(label: Label, text: String) -> void:
	if label.text != text:
		label.text = text
		_writes += 1


func _fill(bar: ProgressBar, current: int, maximum: int) -> void:
	if bar.max_value != maximum or bar.value != current:
		bar.max_value = maximum
		bar.value = current
		_writes += 1


func _dress(unit: Unit) -> Dress:
	var visual := unit.get_node_or_null(^"Visual") as UnitVisual
	return visual.dress if visual != null else null
