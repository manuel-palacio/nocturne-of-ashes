class_name ClosingCard
extends AnswerCard
## A card over the whole screen saying the story rests here for now: a title, what has been reached
## and kept (the Alma carried, given to `open()`), and how to go on. It answers as every `AnswerCard`
## does, after `ANSWER_DELAY`, so a key mashed in the fight's last moment or clicks still meant for the
## last enemy cannot close it unread. Whoever shows it holds the world while it is open, through
## `toggled`, as for the `ControlsCard`.

const HEADING: String = "Here the descent rests"
## Formatted with the Alma carried.
const BODY: String = "The last lock of Toledo's vaults is still shut, and what waits behind it is not yet written. Your game is saved: when the story goes on, it goes on from here, with the Alma you carry (%d of 10)."
## In place of `BODY` when the game is not saved (the browser keeps no saves, or the write failed).
## Formatted with the Alma carried.
const BODY_UNSAVED: String = "The last lock of Toledo's vaults is still shut, and what waits behind it is not yet written. This browser is not keeping saves: your progress, and the Alma you carry (%d of 10), last until the page is closed."
const HINT: String = "Enter or click to stay in the vault"
## Seconds after it opens before a key or a click closes it.
const ANSWER_DELAY: float = 2.5

## The Alma shown in the body.
var _alma: int = 0
## Whether the body says the game is saved.
var _saved: bool = true
## The line on how to go on, an English source text; empty for `HINT`.
var _hint_text: String = ""

@onready var _heading: Label = %Heading
@onready var _body: Label = %Body
@onready var _hint: Label = %Hint


func _init() -> void:
	answer_delay = ANSWER_DELAY


## Shows the card with `alma`, the Alma carried, in its body, which says the game is saved when `saved`
## is true and, when false, that this browser is not keeping saves; `hint`, an English source text, is
## its line on how to go on, in place of `HINT` (empty: `HINT`).
func open(alma: int, saved: bool = true, hint: String = "") -> void:
	_alma = alma
	_saved = saved
	_hint_text = hint
	_open_card()


## Everything it shows, one text per line, as shown; the hint even while it is see-through.
func text() -> String:
	return "\n".join([_heading.text, _body.text, _hint.text])


func _hint_label() -> Label:
	return _hint


func _show_texts() -> void:
	_heading.text = tr(HEADING)
	_body.text = tr(BODY if _saved else BODY_UNSAVED) % _alma
	_hint.text = tr(HINT if _hint_text.is_empty() else _hint_text)
