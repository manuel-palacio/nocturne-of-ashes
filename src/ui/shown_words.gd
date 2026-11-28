class_name ShownWords
extends RefCounted
## Where a `Label`'s words are drawn on screen, with a margin round them: its lines' width, centred, at
## the label's own vertical alignment; not the whole band the label spans. Worked out again only when
## the text or the label's place changes, so it costs nothing to ask every frame.

var label: Label
var _margin: float = 0.0
var _text: String = ""
var _box: Rect2 = Rect2()
var _rect: Rect2 = Rect2()


func _init(of: Label, margin: float) -> void:
	label = of
	_margin = margin


## The rect of the words, in the label's global coordinates.
func rect() -> Rect2:
	var box: Rect2 = label.get_global_rect()
	if label.text == _text and box == _box:
		return _rect
	_text = label.text
	_box = box
	var settings: LabelSettings = label.label_settings
	var font: Font = settings.font if settings != null and settings.font != null else label.get_theme_font(&"font")
	var font_size: int = settings.font_size if settings != null else label.get_theme_font_size(&"font_size")
	var size: Vector2 = font.get_multiline_string_size(_text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, font_size)
	if settings != null:
		size += Vector2.ONE * settings.outline_size
	var top: float = box.position.y + (box.size.y - size.y) / 2.0
	if label.vertical_alignment == VERTICAL_ALIGNMENT_TOP:
		top = box.position.y
	elif label.vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM:
		top = box.end.y - size.y
	_rect = Rect2(box.position.x + (box.size.x - size.x) / 2.0, top, size.x, size.y).grow(_margin)
	return _rect
