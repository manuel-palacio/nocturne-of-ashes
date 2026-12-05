class_name SoundPanel
extends GridContainer
## The sound settings, on the controls card under its rows of keys: a level from 0 to 1 for the music,
## the ambience and the effects, and the mute (also on the M key), each applied at once and kept beside
## the save by the audio layer (`AudioLayer`, `SoundSettings`). Laid out as the card's rows, the
## heading in the keys' column. It takes no keyboard focus, so the game's keys stay the game's.
##
## Texts: its labels have automatic translation off and get their text from `tr()` in code, set again
## when the language changes.

const HEADING: String = "Sound"
const MUTE: String = "Mute (M)"
## Each slider's bus and its name, English source texts.
const LEVELS: Array[Array] = [[&"Music", "Music"], [&"Ambience", "Ambience"], [&"Effects", "Effects"]]
## The step a slider moves by.
const STEP: float = 0.05

var _heading: Label
var _names: Array[Label] = []
var _sliders: Array[HSlider] = []
var _mute: CheckBox
## Set while the panel shows the settings, so showing them sets nothing.
var _showing: bool = false


func _ready() -> void:
	columns = 2
	add_theme_constant_override(&"h_separation", 20)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_heading = Label.new()
	_heading.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_heading.theme_type_variation = &"KeyLabel"
	_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_heading)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.custom_minimum_size.x = 400.0
	add_child(lines)
	var levels := HBoxContainer.new()
	levels.add_theme_constant_override(&"separation", 10)
	lines.add_child(levels)
	for level: Array in LEVELS:
		var label := Label.new()
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		levels.add_child(label)
		_names.append(label)
		var slider := HSlider.new()
		slider.name = StringName("%sLevel" % level[0])
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = STEP
		slider.custom_minimum_size = Vector2(80.0, 24.0)
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.focus_mode = Control.FOCUS_NONE
		slider.value_changed.connect(_on_level_changed.bind(level[0]))
		levels.add_child(slider)
		_sliders.append(slider)
	_mute = CheckBox.new()
	_mute.name = &"Mute"
	_mute.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_mute.focus_mode = Control.FOCUS_NONE
	_mute.toggled.connect(_on_mute_toggled)
	lines.add_child(_mute)
	_show_texts()
	var audio: AudioLayer = _audio()
	if audio != null:
		audio.settings_changed.connect(_show_settings)
	_show_settings()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_show_texts()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and is_node_ready() and is_visible_in_tree():
		_show_settings()


## The slider for `bus` (`&"Music"`, `&"Ambience"`, `&"Effects"`); null for another.
func slider(bus: StringName) -> HSlider:
	for index: int in LEVELS.size():
		if LEVELS[index][0] == bus:
			return _sliders[index]
	return null


func mute_box() -> CheckBox:
	return _mute


## Everything it shows, one text per line, as shown.
func text() -> String:
	var lines: PackedStringArray = [_heading.text]
	for label: Label in _names:
		lines.append(label.text)
	lines.append(_mute.text)
	return "\n".join(lines)


## Sets the sliders and the box to the layer's settings.
func _show_settings() -> void:
	var audio: AudioLayer = _audio()
	if audio == null:
		return
	_showing = true
	for index: int in LEVELS.size():
		_sliders[index].value = audio.settings.level(LEVELS[index][0])
	_mute.button_pressed = audio.settings.muted
	_showing = false


func _show_texts() -> void:
	_heading.text = tr(HEADING)
	for index: int in LEVELS.size():
		_names[index].text = tr(LEVELS[index][1])
	_mute.text = tr(MUTE)


func _on_level_changed(value: float, bus: StringName) -> void:
	var audio: AudioLayer = _audio()
	if audio != null and not _showing:
		audio.set_level(bus, value)


func _on_mute_toggled(on: bool) -> void:
	var audio: AudioLayer = _audio()
	if audio != null and not _showing:
		audio.set_muted(on)


func _audio() -> AudioLayer:
	return get_node_or_null(^"/root/Audio") as AudioLayer
