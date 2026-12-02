class_name AnswerCard
extends Control
## What the cards that wait to be read share (the `ClosingCard`, the `StoryCard`): a card over the whole
## screen, closed by `confirm` (Enter), by `pause` (Space), by `cancel` (Escape), by a left click
## anywhere, or by `close()`. While open it takes every mouse button and the wheel, so nothing reaches
## the world or the controls behind it. It takes no keyboard focus. Whoever shows it holds the world
## while it is open, through `toggled`. For `answer_delay` seconds after it opens no key or click
## closes it (they are still taken), so a key mashed or a click meant for something else cannot close
## it unread; its hint, saying how to close it, shows only once it answers (made see-through, so the
## card keeps its size).
##
## Texts: a card's labels have automatic translation off in its scene and get their text from `tr()`
## in `_show_texts()`, called again when the language changes.

## The card opened (`open` true) or closed.
signal toggled(open: bool)

## Seconds after it opens before a key or a click closes it.
var answer_delay: float = 2.5

## When it opened, in milliseconds of `Time.get_ticks_msec()`: the delay is timed by the clock, as a
## frame's delta also counts time from before the card opened.
var _opened_at: int = 0
## Whether it answers a key or a click: `answer_delay` is over.
var _answering: bool = false


func _ready() -> void:
	visible = false
	focus_mode = Control.FOCUS_NONE
	_show_texts()


func _process(_delta: float) -> void:
	if not visible:
		return
	if not _answering:
		_answering = Time.get_ticks_msec() - _opened_at >= roundi(answer_delay * 1000.0)
		_show_hint(_answering)
		# The frame that finds the delay over reads the keys too: a key pressed in it is not lost.
		if not _answering:
			return
	# Polled rather than read from events, so presses made with Input.action_press count too.
	if (Input.is_action_just_pressed(&"confirm") or Input.is_action_just_pressed(&"pause")
			or Input.is_action_just_pressed(&"cancel")):
		close()


func close() -> void:
	if not visible:
		return
	visible = false
	toggled.emit(false)


func is_open() -> bool:
	return visible


## Whether it is open and a key or a click would now close it.
func accepts_answer() -> bool:
	return visible and _answering


## Whether the hint saying how to close it shows: only once it answers.
func is_hint_shown() -> bool:
	return _hint_label().modulate.a > 0.0


## Shows the card, its texts set again, with its delay starting now; already open, only the texts.
func _open_card() -> void:
	_show_texts()
	if visible:
		return
	_opened_at = Time.get_ticks_msec()
	_answering = false
	_show_hint(false)
	visible = true
	toggled.emit(true)


func _notification(what: int) -> void:
	# Also sent on entering the tree, before the nodes are ready.
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_show_texts()


## Any left press closes it once `answer_delay` is over; it stops every mouse button itself.
func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null:
		return
	accept_event()
	if button.pressed and button.button_index == MOUSE_BUTTON_LEFT and _answering:
		close()


func _show_hint(shown: bool) -> void:
	_hint_label().modulate.a = 1.0 if shown else 0.0


## Sets every text the card shows, translated. Each card has its own.
func _show_texts() -> void:
	pass


## The label of the hint saying how to close it. Each card has its own.
func _hint_label() -> Label:
	return null
