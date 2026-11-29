class_name StoryCard
extends AnswerCard
## A card of the story, full-screen text on the dark: a title and a few lines, then how to go on (as
## the opening of the night and the Turning). It answers as every `AnswerCard` does, after
## `ANSWER_DELAY`, so a key still held from the line before cannot close it unread. Whoever shows it
## holds the world while it is open, through `toggled`.
##
## Texts: the title and the body are given as English source texts and shown through `tr()`, again
## when the language changes; their Spanish is in the interface's catalogue.

const HINT: String = "Enter or click to go on"
## Seconds after it opens before a key or a click closes it.
const ANSWER_DELAY: float = 1.5

## The title and the body on show, as the source texts given.
var _title: String = ""
var _body_text: String = ""

@onready var _heading: Label = %Heading
@onready var _body: Label = %Body
@onready var _hint: Label = %Hint


func _init() -> void:
	answer_delay = ANSWER_DELAY


## Shows the card with `title` and `body`, English source texts, translated; either may be empty.
func open(title: String, body: String) -> void:
	_title = title
	_body_text = body
	_open_card()


## Everything it shows, one text per line, as shown; the hint even while it is see-through.
func text() -> String:
	return "\n".join([_heading.text, _body.text, _hint.text])


func _hint_label() -> Label:
	return _hint


func _show_texts() -> void:
	# Never `tr("")`, which gives the translation's header.
	_heading.text = tr(_title) if not _title.is_empty() else ""
	_heading.visible = not _title.is_empty()
	_body.text = tr(_body_text) if not _body_text.is_empty() else ""
	_body.visible = not _body_text.is_empty()
	_hint.text = tr(HINT)
