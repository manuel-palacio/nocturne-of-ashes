class_name Hud
extends CanvasLayer
## Shows a panel per party member, the selected member's Gifts, Conscience in a story, the conversation on show (in its
## `DialogueBox`), the prompts for a pause, a cleared room and Álvar's fall, and a passing notice: a
## game notice mid-screen, or a hint (`show_hint()`) in its band in the lower third, above the Gift bar.
## Clicks on panels and Gift buttons go out through its signals. Its `?` button in the lower right
## corner opens the `ControlsCard`; whoever owns the HUD holds the world while the card is open
## (`controls_toggled`), and the dialogue box reads no keys meanwhile. Its `ClosingCard`, opened by
## `show_closing()` where the story rests, is held for the same way (`closing_toggled`), and so is its
## `StoryCard` (`show_story_card()`, `story_card_toggled`), over the dialogue box, which reads no keys
## while it is open. The cleared line waits while a conversation is open, goes once a fight is on again,
## and fades out
## `cleared_time` seconds after it shows. Every control draws with `resources/ui/theme.tres`.
##
## Texts: every control whose text is set here or in a panel or button has automatic translation off
## in its scene and gets its text from `tr()` in code, so reading `text` gives what is shown. When the
## language changes the HUD sets its prompts again and rebuilds its panels and Gift buttons. The
## dialogue box shows conversations as written; its only text of its own is its hint.

## A member's panel was clicked.
signal member_pressed(unit: Unit)
## A Gift button was pressed.
signal gift_chosen(index: int)
## The fallen prompt was clicked: the player asks to rise, as with Enter.
signal fallen_pressed
## The controls card opened (`open` true) or closed.
signal controls_toggled(open: bool)
## The closing card opened (`open` true) or closed.
signal closing_toggled(open: bool)
## The story card opened (`open` true) or closed.
signal story_card_toggled(open: bool)

## Pixels kept clear round the words of the paused line, a notice or a hint.
const TEXT_MARGIN: float = 6.0
const PANEL: PackedScene = preload("res://scenes/ui/party_member_panel.tscn")
const GIFT_BUTTON: PackedScene = preload("res://scenes/ui/gift_button.tscn")

## Seconds the cleared line takes to fade out, once its time is up.
const CLEARED_FADE: float = 1.0
## The cleared line, unless another is given.
const VAULT_QUIET: String = "The vault is quiet"
## Seconds after the fall prompt shows before a click or Enter answers it, so clicks and keys kept up
## through the fall do not answer it unread.
const FALLEN_DELAY: float = 1.5
## The fall prompt while it does not answer yet, and once it does.
const FALLEN_WAITING: String = "You have fallen"
const FALLEN_ANSWERING: String = "You have fallen — press Enter or click"

## Seconds a notice stays on show, in real time: neither the pause nor a conversation holds the HUD.
@export var notice_time: float = 2.5
## Seconds the cleared line stays fully on show before it fades, in real time.
@export var cleared_time: float = 4.0

var _panels: Array[PartyMemberPanel] = []
var _gift_buttons: Array[GiftButton] = []
## What the panels and Gift buttons show, kept to rebuild them in another language.
var _party: Array[Unit] = []
var _selected: Unit
var _targeting_index: int = -1
## The story state whose Conscience is shown; null in a skirmish.
var _state: GameState
## The notice on show, as the untranslated source text; empty when none.
var _notice: String = ""
## What fills the notice's `%s` places, as untranslated source texts (such as a member's name).
var _notice_args: Array = []
## Seconds until the notice goes.
var _notice_left: float = 0.0
## The label the notice on show is drawn in: the notices' or the hints' band.
var _notice_place: Label
## The seconds the notice on show was given, and whether it is being held back by an open conversation.
var _notice_seconds: float = 0.0
var _notice_held: bool = false
## Seconds the cleared line has been on show.
var _cleared_for: float = 0.0
## When the fall prompt showed, in milliseconds of `Time.get_ticks_msec()`: timed by the clock, as the
## closing card's delay is.
var _fallen_at: int = 0

@onready var _party_column: VBoxContainer = %PartyColumn
@onready var _gift_bar: HBoxContainer = %GiftBar
@onready var _fallen_label: Label = %FallenLabel
@onready var _paused_label: Label = %PausedLabel
@onready var _cleared_label: Label = %ClearedLabel
## The cleared line shown last, an English source text.
var _cleared_text: String = VAULT_QUIET
## Whether the cleared line is being held back by an open conversation.
var _cleared_held: bool = false
## The conversations' runner, whose open conversation holds the cleared line back.
var _dialogue: DialogueRunner
## The room's encounter, whose enemies woken after the cleared line showed take it away, and how many
## were awake when it showed.
var _encounter: Encounter
var _awake_at_cleared: int = 0
@onready var _conscience_label: Label = %ConscienceLabel
@onready var _notice_label: Label = %NoticeLabel
@onready var _hint_label: Label = %HintLabel
@onready var _dialogue_box: DialogueBox = %DialogueBox
@onready var _controls_button: Button = %ControlsButton
@onready var _controls_card: ControlsCard = %ControlsCard
@onready var _closing_card: ClosingCard = %ClosingCard
@onready var _story_card: StoryCard = %StoryCard
@onready var _fade: ColorRect = %Fade
@onready var _fight_marks: FightMarks = %FightMarks
## Where the words of the paused line, the notice and the hint are drawn, in that order.
@onready var _words: Array[ShownWords] = [ShownWords.new(_paused_label, TEXT_MARGIN),
		ShownWords.new(_notice_label, TEXT_MARGIN), ShownWords.new(_hint_label, TEXT_MARGIN)]


func _ready() -> void:
	_fallen_label.gui_input.connect(_on_fallen_label_input)
	_controls_button.pressed.connect(_controls_card.toggle)
	_controls_card.toggled.connect(_on_controls_toggled)
	_closing_card.toggled.connect(closing_toggled.emit)
	_story_card.toggled.connect(_on_story_card_toggled)
	_show_texts()
	hide_fallen()
	hide_cleared()
	set_paused(false)
	hide_notice()


func _process(delta: float) -> void:
	for panel: PartyMemberPanel in _panels:
		panel.in_fight = _fight_marks.is_fight_on()
	if _fallen_label.visible:
		_show_fallen_text()
	if _cleared_label.visible:
		_hold_or_fade_cleared(delta)
	if _notice.is_empty():
		return
	if _hold_notice():
		return
	_notice_left -= delta
	if _notice_left <= 0.0:
		hide_notice()


## Replaces every panel with one per member of `party`, in order, and empties the Gift bar until a
## member is selected.
func bind_party(party: Array[Unit]) -> void:
	_party = party.duplicate()
	_selected = null
	_targeting_index = -1
	_clear(_panels)
	_clear(_gift_buttons)
	for member: Unit in party:
		var panel: PartyMemberPanel = PANEL.instantiate()
		_party_column.add_child(panel)
		panel.bind(member)
		panel.pressed.connect(member_pressed.emit)
		_panels.append(panel)
		if not member.mortal_changed.is_connected(_on_mortal_changed):
			member.mortal_changed.connect(_on_mortal_changed.bind(member))
	_teach_controls()


## Shows the Conscience of `state` and follows its changes, dropping the state shown before; hides it
## when `state` is null, as in a skirmish. Called at each room start, as `Main` may hold a new state then.
func bind_state(state: GameState) -> void:
	if _state != null and _state.conscience_changed.is_connected(_on_conscience_changed):
		_state.conscience_changed.disconnect(_on_conscience_changed)
	_state = state
	_conscience_label.visible = state != null
	if state != null:
		state.conscience_changed.connect(_on_conscience_changed)
	_show_conscience()


## Draws the reading aids over the fight of `encounter` and `party`'s members, through `input`, as
## `FightMarks` describes; they hide while `covered`, called with no arguments, answers true. Tells
## `input` where the HUD takes clicks (`clickable_at()`), so that the mouse there is not over the world.
func bind_fight(input: PlayerInput, party: Party, encounter: Encounter, covered: Callable) -> void:
	input.over_hud = func(point: Vector2) -> bool: return clickable_at(point) != null
	_encounter = encounter
	_fight_marks.setup(input, party, encounter, covered, taken_rects, clickable_at)


## The part of the HUD on show that takes a left click at `point`, in the HUD's coordinates: a party
## panel, a Gift button or the `?` button; null where a click goes on to the world. The one place that
## says where the mouse is on the HUD, for the pointer's label and for `PlayerInput`.
func clickable_at(point: Vector2) -> Control:
	for panel: PartyMemberPanel in _panels:
		if panel.is_visible_in_tree() and panel.get_global_rect().has_point(point):
			return panel
	for button: GiftButton in _gift_buttons:
		if button.is_visible_in_tree() and button.get_global_rect().has_point(point):
			return button
	if _controls_button.is_visible_in_tree() and _controls_button.get_global_rect().has_point(point):
		return _controls_button
	return null


func fight_marks() -> FightMarks:
	return _fight_marks


## Fills `into` with the rects of the HUD's parts on show, in the HUD's coordinates: the party panels,
## the Rite bar's buttons, the `?` button, the Alma readout, and the words of the paused line, a notice
## or a hint. Nothing of the fight is drawn over them.
func taken_rects(into: Array[Rect2]) -> void:
	for panel: PartyMemberPanel in _panels:
		into.append(panel.get_global_rect())
	for button: GiftButton in _gift_buttons:
		into.append(button.get_global_rect())
	into.append(_controls_button.get_global_rect())
	if _conscience_label.visible:
		into.append(_conscience_label.get_global_rect())
	for words: ShownWords in _words:
		if words.label.visible:
			into.append(words.rect())


## Where the paused line's words are drawn; empty while it is hidden.
func paused_text_rect() -> Rect2:
	return _words[0].rect() if _paused_label.visible else Rect2()


## Where the hint's words are drawn; empty while no hint shows.
func hint_text_rect() -> Rect2:
	return _words[2].rect() if _hint_label.visible else Rect2()


## Shows the conversations `runner` runs in the dialogue box.
func bind_dialogue(runner: DialogueRunner) -> void:
	_dialogue_box.bind(runner)
	_dialogue = runner


## Marks `unit`'s panel and fills the Gift bar with its Gifts; a mortal has no Gift bar.
func show_selected(unit: Unit) -> void:
	_selected = unit
	_targeting_index = -1
	for panel: PartyMemberPanel in _panels:
		panel.set_selected(panel.unit() == unit)
	_clear(_gift_buttons)
	_gift_bar.visible = not unit.mortal
	if unit.mortal:
		return
	var gifts := unit.get_node_or_null(^"Gifts") as GiftUser
	if gifts == null:
		return
	for index: int in gifts.count():
		var button: GiftButton = GIFT_BUTTON.instantiate()
		_gift_bar.add_child(button)
		button.bind(gifts, index)
		button.chosen.connect(gift_chosen.emit)
		_gift_buttons.append(button)


## Marks the button of the Gift at `index` as awaiting a target; −1 marks none.
func show_targeting(index: int) -> void:
	_targeting_index = index
	for i: int in _gift_buttons.size():
		_gift_buttons[i].set_targeting(i == index)


func panels() -> Array[PartyMemberPanel]:
	return _panels


func gift_buttons() -> Array[GiftButton]:
	return _gift_buttons


## Shows the fall prompt; it answers a click or Enter only `FALLEN_DELAY` seconds on
## (`is_fallen_answerable()`).
## Until then it says only that Álvar has fallen; how to go on shows once it answers.
func show_fallen() -> void:
	if not _fallen_label.visible:
		_fallen_at = Time.get_ticks_msec()
	_fallen_label.visible = true
	_show_fallen_text()


func hide_fallen() -> void:
	_fallen_label.visible = false


func is_fallen_shown() -> bool:
	return _fallen_label.visible


## Whether the fall prompt shows and a click or Enter would now answer it.
func is_fallen_answerable() -> bool:
	return _fallen_label.visible and Time.get_ticks_msec() - _fallen_at >= roundi(FALLEN_DELAY * 1000.0)


func set_paused(on: bool) -> void:
	_paused_label.visible = on


## Shows the cleared line, `text` (an English source text; the vault's by default), fully, for
## `cleared_time` seconds; then it fades out over `CLEARED_FADE`.
func show_cleared(text: String = VAULT_QUIET) -> void:
	_cleared_text = text
	_cleared_label.text = tr(_cleared_text)
	_cleared_for = 0.0
	_cleared_label.modulate.a = 1.0
	_cleared_label.visible = true
	_awake_at_cleared = _awake()


## Enemies awake in the room now.
func _awake() -> int:
	return _encounter.enemies_awake() if is_instance_valid(_encounter) else 0


func hide_cleared() -> void:
	_cleared_label.visible = false


func is_controls_open() -> bool:
	return _controls_card.is_open()


## Opens the closing card, with `alma`, the Alma carried, in its text, in place of the cleared line it
## would show through. It says the game is saved only when `saved` is true; `hint`, an English source
## text, says how to go on in place of the card's own line (empty: its own).
func show_closing(alma: int, saved: bool = true, hint: String = "") -> void:
	hide_cleared()
	_closing_card.open(alma, saved, hint)


## Whether the closing card is open and would close on a key or a click now.
func is_closing_answerable() -> bool:
	return _closing_card.accepts_answer()


func hide_closing() -> void:
	_closing_card.close()


func is_closing_open() -> bool:
	return _closing_card.is_open()


## Darkens the screen under the dialogue box and the cards to `alpha`, from 0 (none) to 1 (black).
func set_fade(alpha: float) -> void:
	_fade.color.a = clampf(alpha, 0.0, 1.0)
	_fade.visible = _fade.color.a > 0.0


func fade() -> float:
	return _fade.color.a if _fade.visible else 0.0


## Opens the story card with `title` and `body`, English source texts.
func show_story_card(title: String, body: String) -> void:
	_story_card.open(title, body)


func hide_story_card() -> void:
	_story_card.close()


func is_story_card_open() -> bool:
	return _story_card.is_open()


## Shows `text`, an English source text, in the middle of the screen for `seconds` (by default
## `notice_time`), in place of any notice on show, with its `%s` places filled by `args`, source texts
## translated in turn. An empty text hides the notice.
func show_notice(text: String, args: Array = [], seconds: float = -1.0) -> void:
	_show_in(_notice_label, text, args, seconds)


## Shows `text` as `show_notice()` does, as the notice on show, but drawn in the hints' band in the
## lower third, above the Gift bar, clear of the fighters and of the notices' place.
func show_hint(text: String, args: Array = [], seconds: float = -1.0) -> void:
	_show_in(_hint_label, text, args, seconds)


func hide_notice() -> void:
	_notice = ""
	_notice_held = false
	_notice_label.visible = false
	_hint_label.visible = false


func _show_in(place: Label, text: String, args: Array, seconds: float) -> void:
	hide_notice()
	if text.is_empty():
		return
	_notice = text
	_notice_args = args.duplicate()
	_notice_left = seconds if seconds > 0.0 else notice_time
	_notice_seconds = _notice_left
	_notice_place = place
	place.text = _notice_text()
	place.visible = true
	_hold_notice()


## A notice in the notices' band (a wheel's bite, a door's word) waits, unseen and not counting down,
## while a conversation is open, as the cleared line does, and is shown afresh for its whole time once
## it ends. Whether it is held now.
func _hold_notice() -> bool:
	if _notice_place != _notice_label:
		return false
	if _dialogue != null and _dialogue.is_running():
		_notice_label.visible = false
		_notice_held = true
		return true
	if _notice_held:
		_notice_held = false
		_notice_left = _notice_seconds
		_notice_label.visible = true
	return false


## The notice on show, as the source text it was given; empty when none.
func notice() -> String:
	return _notice


func _notification(what: int) -> void:
	# Also sent on entering the tree, before the nodes are ready.
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_show_texts()
		_rebuild()


func _show_texts() -> void:
	_show_fallen_text()
	_paused_label.text = tr("Paused — give your orders")
	_cleared_label.text = tr(_cleared_text)
	# Never `tr("")`, which gives the translation's header.
	if not _notice.is_empty() and _notice_place != null:
		_notice_place.text = _notice_text()
	_show_conscience()


func _show_fallen_text() -> void:
	var text: String = tr(FALLEN_ANSWERING if is_fallen_answerable() else FALLEN_WAITING)
	if _fallen_label.text != text:
		_fallen_label.text = text


## The notice on show, translated, its places filled.
func _notice_text() -> String:
	if _notice_args.is_empty():
		return tr(_notice)
	return tr(_notice) % _notice_args.map(func(arg: Variant) -> String: return tr(str(arg)))


func _show_conscience() -> void:
	if _state != null:
		_conscience_label.text = "%s %d/%d" % [tr("Alma"), _state.conscience, GameState.CONSCIENCE_MAX]


## The prompt covers the screen while it shows and takes every mouse button; a left press once it
## answers is a click.
func _on_fallen_label_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if (button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT
			and is_fallen_answerable()):
		fallen_pressed.emit()


## The cleared line waits, unseen, while a conversation is open, and is shown afresh once it ends.
func _hold_or_fade_cleared(delta: float) -> void:
	# A fight on again (the hall's wardens woken just after its doorway was won): the room is not quiet.
	if _awake() > _awake_at_cleared:
		hide_cleared()
		return
	if _dialogue != null and _dialogue.is_running():
		_cleared_label.modulate.a = 0.0
		_cleared_held = true
		return
	if _cleared_held:
		_cleared_held = false
		_cleared_for = 0.0
		_cleared_label.modulate.a = 1.0
	_fade_cleared(delta)


func _fade_cleared(delta: float) -> void:
	_cleared_for += delta
	var fading: float = _cleared_for - cleared_time
	if fading >= CLEARED_FADE:
		hide_cleared()
	elif fading > 0.0:
		_cleared_label.modulate.a = 1.0 - fading / CLEARED_FADE


## While the card is open the conversation on show waits: its keys are not read, and the card stops
## clicks on it.
func _on_controls_toggled(open: bool) -> void:
	_dialogue_box.set_process(not open)
	controls_toggled.emit(open)


## A member turned (or was made mortal): the Gift bar shows what it now has.
func _on_mortal_changed(member: Unit) -> void:
	if member == _selected and is_instance_valid(member):
		show_selected(member)
	_teach_controls()


## The controls card teaches a mortal leader (the party's first) nothing of feeding, Rites or a party.
func _teach_controls() -> void:
	_controls_card.mortal = not _party.is_empty() and is_instance_valid(_party[0]) and _party[0].mortal


## While the story card is open the conversation under it waits: its keys are not read.
func _on_story_card_toggled(open: bool) -> void:
	_dialogue_box.set_process(not open and not _controls_card.is_open())
	story_card_toggled.emit(open)


func _on_conscience_changed(_value: int) -> void:
	_show_conscience()


## Makes the panels and Gift buttons again, in the current language, in the state they were in.
func _rebuild() -> void:
	var selected: Unit = _selected
	var targeting_index: int = _targeting_index
	bind_party(_party)
	if is_instance_valid(selected):
		show_selected(selected)
		show_targeting(targeting_index)


## Takes the controls out of the tree at once, so none is found or drawn again, and frees them.
func _clear(controls: Array) -> void:
	for control: Control in controls:
		control.get_parent().remove_child(control)
		control.queue_free()
	controls.clear()
