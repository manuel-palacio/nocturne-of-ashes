class_name TitleScreen
extends Control
## The title: the game's name over Álvar's portrait, large and dim, then Continue (only when a save
## can be continued), New game and Controls. The `confirm` action chooses Continue when it is offered
## and otherwise does what pressing New game does; while a question is on show (erase the save, or
## the two beginnings) it does nothing. No control takes keyboard focus, so Space and Enter stay game keys; only
## the buttons stop the mouse.
##
## New game starts at once when there is no save to lose. When there is, the first press asks first:
## `Erase the saved game?` shows above the button's place, `No` takes the button's place, under the
## pointer, and `Yes, begin anew` stands to its right, away from it. Nothing else moves. Both answers
## ignore presses for `ANSWER_DELAY` seconds, so a double click on New game answers nothing. `No`, the
## `cancel` action (Escape) or the title closing puts the button back. Controls opens the `ControlsCard`; while
## it is open the title reads no keys, and Escape closes the card first. When saves will not keep, a
## line above the preparing one says so (`show_storage_warning()`).
##
## Once the prologue has been finished on this browser (`open()`'s `offers_beginnings`), New game, or
## Yes after the question, offers two beginnings in the same places: `Where to begin?` above, `The
## burning quarter` in the button's place and `The Fragua` to its right, with the same delay; Escape
## takes them back too. Before that New game begins at the first chapter, as it always did.
## The question stands centred over its two answers (shifted right in the scene by half the space the
## answer to the right of the button's place takes), not over the column.
##
## Texts: the buttons and the question have automatic translation off in the scene and get their text
## from `tr()` in code, set again when the language changes. The game's name is not translated.

signal continue_chosen
## The player chose to begin a new game, after saying yes when a save would be lost: at the first
## chapter, the only beginning offered.
signal new_game_chosen
## The player chose to begin a new game at `chapter`, one of the two beginnings offered.
signal beginning_chosen(chapter: StringName)

## Seconds after the question shows before its answers take a press.
const ANSWER_DELAY: float = 0.5

## Whether a save would be lost by a new game: Continue is offered.
var _has_save: bool = false
## Whether New game offers the two beginnings: the prologue has been finished on this browser.
var _offers_beginnings: bool = false
## Seconds until the answers take a press.
var _answer_wait: float = 0.0
## True while Continue waits for the save's room to be prepared (`hold_for_continue()`).
var _holding: bool = false
## The preparing steps done, of the total; none counted yet while the total is 0.
var _preparing_done: int = 0
var _preparing_total: int = 0

@onready var _continue_button: Button = %ContinueButton
@onready var _new_game_button: Button = %NewGameButton
@onready var _question: Label = %QuestionLabel
@onready var _yes_button: Button = %YesButton
@onready var _no_button: Button = %NoButton
@onready var _quarter_button: Button = %QuarterButton
@onready var _fragua_button: Button = %FraguaButton
@onready var _controls_button: Button = %ControlsButton
@onready var _controls_card: ControlsCard = %ControlsCard
@onready var _preparing: Label = %PreparingLabel
@onready var _storage: Label = %StorageLabel


func _ready() -> void:
	_show_texts()
	_continue_button.pressed.connect(continue_chosen.emit)
	_new_game_button.pressed.connect(_on_new_game_pressed)
	_yes_button.pressed.connect(_begin_new)
	_no_button.pressed.connect(_take_back)
	_quarter_button.pressed.connect(beginning_chosen.emit.bind(Chapters.QUARTER))
	_fragua_button.pressed.connect(beginning_chosen.emit.bind(Chapters.FRAGUA))
	_controls_button.pressed.connect(_controls_card.open)


## Shows the title, with Continue offered only when `can_continue`, and New game offering the two
## beginnings when `offers_beginnings`. Its controls card is a mortal Álvar's (`ControlsCard.mortal`),
## as a new game begins, unless `past_turning`: the save goes on after the Turning.
func open(can_continue: bool, offers_beginnings: bool = false, past_turning: bool = false) -> void:
	_controls_card.mortal = not past_turning
	_has_save = can_continue
	_offers_beginnings = offers_beginnings
	_continue_button.visible = can_continue
	_take_back()
	visible = true


## Shows or hides the line saying the rooms are being prepared (their shaders compiled, see
## `ShaderWarmup`). The buttons work all the while.
func show_preparing(on: bool) -> void:
	_preparing.visible = on


## Shows how far the preparing has come: `done` of `total` steps.
func show_preparing_step(done: int, total: int) -> void:
	_preparing_done = done
	_preparing_total = total
	_show_preparing_text()


func is_preparing_shown() -> bool:
	return _preparing.visible


## Holds the title after Continue while the save's room is still being prepared (`Main`): the line
## saying so shows, and no button or key does anything until it is let go.
func hold_for_continue(on: bool) -> void:
	_holding = on
	if on:
		show_preparing(true)
		# A question on show (erase the save? where to begin?) is taken back: nothing answers it now.
		_take_back()
	for button: Button in [_continue_button, _new_game_button, _controls_button]:
		button.disabled = on


## Shows or hides the line saying this browser is not keeping saves.
func show_storage_warning(on: bool) -> void:
	_storage.visible = on


func is_storage_warning_shown() -> bool:
	return _storage.visible


## Whether it asks if the save may be erased.
func is_asking() -> bool:
	return _yes_button.visible


## Offers the two beginnings at once, in New game's place, as after the question (Begin again on the
## closing screen); Escape takes them back to the title.
func offer_beginnings() -> void:
	_offers_beginnings = true
	_show_answers([_quarter_button, _fragua_button], tr("Where to begin?"))


## Whether it offers the two beginnings.
func is_offering_beginnings() -> bool:
	return _quarter_button.visible


## The middle of New game's place, where `No` stands while it asks, in the viewport's coordinates.
func new_game_point() -> Vector2:
	return _new_game_button.get_global_rect().get_center()


func close() -> void:
	hold_for_continue(false)
	_take_back()
	_controls_card.close()
	visible = false


func is_open() -> bool:
	return visible


func _process(delta: float) -> void:
	if _answer_wait > 0.0 and not _holding:
		_answer_wait -= delta
		if _answer_wait <= 0.0:
			for button: Button in _answers():
				button.disabled = false
	# The card, a child, reads Escape itself after this.
	if not visible or _controls_card.is_open() or _holding:
		return
	# Polled rather than read from events, so presses made with Input.action_press count too.
	if Input.is_action_just_pressed(&"cancel"):
		_take_back()
	# While a question is on show (erase the save? where to begin?) Enter answers nothing.
	if not Input.is_action_just_pressed(&"confirm") or _question.visible:
		return
	if _continue_button.visible:
		continue_chosen.emit()
	else:
		_on_new_game_pressed()


func _notification(what: int) -> void:
	# Also sent on entering the tree, before the nodes are ready.
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_show_texts()


func _show_texts() -> void:
	_continue_button.text = tr("Continue")
	_new_game_button.text = tr("New game")
	_controls_button.text = tr("Controls")
	_question.text = tr("Erase the saved game?")
	_yes_button.text = tr("Yes, begin anew")
	_no_button.text = tr("No")
	_question.text = tr("Where to begin?") if is_offering_beginnings() else tr("Erase the saved game?")
	_quarter_button.text = tr("The burning quarter")
	_fragua_button.text = tr("The Fragua")
	_show_preparing_text()
	_storage.text = tr("This browser is not keeping saves: progress lasts until the page is closed.")


func _show_preparing_text() -> void:
	if _preparing_total <= 0:
		_preparing.text = tr("Preparing Toledo…")
	else:
		_preparing.text = tr("Preparing Toledo… %d of %d") % [_preparing_done, _preparing_total]


func _on_new_game_pressed() -> void:
	if not _has_save:
		_begin_new()
		return
	_show_answers([_yes_button, _no_button], tr("Erase the saved game?"))


## Begins a new game at the first chapter, or offers the two beginnings once the prologue is finished.
func _begin_new() -> void:
	if not _offers_beginnings:
		new_game_chosen.emit()
		return
	_show_answers([_quarter_button, _fragua_button], tr("Where to begin?"))


## Shows `answers` in place of New game, under `question`, taking no press for `ANSWER_DELAY`.
func _show_answers(answers: Array[Button], question: String) -> void:
	_set_answers(answers)
	_question.text = question
	_answer_wait = ANSWER_DELAY
	for button: Button in answers:
		button.disabled = true


## Puts New game back in place of the question.
func _take_back() -> void:
	_set_answers([])
	_answer_wait = 0.0


## Shows exactly `answers` of the answer buttons, with the question, or New game when none.
func _set_answers(answers: Array[Button]) -> void:
	var asking: bool = not answers.is_empty()
	_new_game_button.visible = not asking
	_question.visible = asking
	for button: Button in _answers():
		button.visible = answers.has(button)


func _answers() -> Array[Button]:
	return [_yes_button, _no_button, _quarter_button, _fragua_button]
