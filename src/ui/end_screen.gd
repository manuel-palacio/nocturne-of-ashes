class_name EndScreen
extends Control
## The closing screen, shown once the story's last card has been read and on Continuing a save that rests
## after the end (`GameState.after_the_end`): in the title's manner, the game's name over Álvar's
## portrait, dimmer, saying that the story's first part is complete and whether the ending reached is kept
## (as the save is, or not, when the browser keeps no saves), and one button, Begin again, which
## gives way to the title's beginnings (`Main`). Nothing else: no key answers it, and the button takes
## no press for `ANSWER_DELAY` after it shows, so a click carried over from the card cannot begin a new
## game by accident. It takes every click while it is open. No control takes keyboard focus.
##
## Texts: the labels and the button have automatic translation off in the scene and get their text from
## `tr()` in code, set again when the language changes. The game's name is not translated.

## Begin again was pressed.
signal begin_again_chosen

## Seconds after it shows before Begin again takes a press.
const ANSWER_DELAY: float = 1.0
const COMPLETE_TEXT: String = "The first part of the story is complete."
const THANKS_TEXT: String = "Thank you for playing."
const BEGIN_AGAIN_TEXT: String = "Begin again"
## Whether the ending is kept, said under the thanks.
const KEPT_TEXT: String = "Your game is saved: the ending you reached is kept."
const NOT_KEPT_TEXT: String = "This browser is not keeping saves: this ending lasts until the page is closed."

## Seconds until Begin again takes a press.
var _wait: float = 0.0
## Whether the ending is kept (`open()`).
var _kept: bool = true

@onready var _complete: Label = %CompleteLabel
@onready var _thanks: Label = %ThanksLabel
@onready var _kept_label: Label = %KeptLabel
@onready var _begin_again: Button = %BeginAgainButton


func _ready() -> void:
	_show_texts()
	_begin_again.pressed.connect(begin_again_chosen.emit)


## Shows the screen, saying the ending is kept when `kept`, else that this browser keeps no saves.
func open(kept: bool = true) -> void:
	_kept = kept
	_show_texts()
	visible = true
	_wait = ANSWER_DELAY
	_begin_again.disabled = true


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


## Whether Begin again takes a press.
func is_answerable() -> bool:
	return visible and not _begin_again.disabled


func _process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_begin_again.disabled = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_show_texts()


func _show_texts() -> void:
	_complete.text = tr(COMPLETE_TEXT)
	_thanks.text = tr(THANKS_TEXT)
	_kept_label.text = tr(KEPT_TEXT if _kept else NOT_KEPT_TEXT)
	_begin_again.text = tr(BEGIN_AGAIN_TEXT)


## The texts on show, in order, as read.
func texts() -> Array[String]:
	return [_complete.text, _thanks.text, _kept_label.text, _begin_again.text]
