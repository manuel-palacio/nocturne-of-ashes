class_name MarkShapes
extends RefCounted
## Shapes the HUD draws as marks: the drop of Blood (the feed mark's, flat; emptied, for short of
## Blood) and the sergeant's chevron. Their outlines are made once and shared.

## The drop's colours: as the 3D feed mark's, pale with a dark outline; and its emptied part.
const DROP_COLOUR: Color = Color(0.98, 0.93, 0.9)
const DROP_OUTLINE: Color = Color(0.12, 0.0, 0.02)
const DROP_EMPTY: Color = Color(0.25, 0.05, 0.06, 0.9)
## The Blood left in a draining drop: dark red, not the feed drop's pale.
const DROP_BLOOD: Color = Color(0.72, 0.08, 0.06)
## The chevron's colour, the panels' gold, and its outline.
const CHEVRON_COLOUR: Color = Color(0.95, 0.76, 0.4)
const CHEVRON_OUTLINE: Color = Color(0.05, 0.03, 0.02)
## The drop's width for its height.
const DROP_ASPECT: float = 0.7
## The emptied drop's outline width, in pixels, and its dark edge's.
const EMPTIED_LINE: float = 1.6
const EMPTIED_EDGE: float = 3.6

## How a drop is drawn: the full drop says "can be drunk from" (beside a foe), the emptied one, an
## outline only, says "short of Blood" (beside a party member's name), the draining one, an outline
## with the Blood left in it in dark red, says "being drunk from" (beside a foe).
enum DropLook { NONE, FULL, EMPTIED, DRAINING }

static var _drop: PackedVector2Array


## A drop of height 1 and width `DROP_ASPECT`, its point up, centred on the origin.
static func drop_outline() -> PackedVector2Array:
	if not _drop.is_empty():
		return _drop
	var radius: float = DROP_ASPECT / 2.0
	var centre := Vector2(0.0, 0.5 - radius)
	# Round below (screen y points down), between the two points where lines from the tip touch it.
	var touch: float = acos(radius / (1.0 - radius))
	var from: float = -PI / 2.0 + touch
	var to: float = 3.0 * PI / 2.0 - touch
	_drop.append(Vector2(0.0, -0.5))
	for i: int in 17:
		var a: float = from + (to - from) * i / 16.0
		_drop.append(centre + Vector2(cos(a), sin(a)) * radius)
	return _drop


## Draws a drop `height` pixels tall centred at `centre` on `canvas`, filled up to `full` of its height
## (1 full, 0 empty), the rest dark; `glow` above 0 adds a pale halo, for a pulse.
static func draw_drop(canvas: CanvasItem, centre: Vector2, height: float, full: float = 1.0, glow: float = 0.0) -> void:
	var outline: PackedVector2Array = drop_outline()
	canvas.draw_set_transform(centre, 0.0, Vector2(height, height))
	if glow > 0.0:
		canvas.draw_set_transform(centre, 0.0, Vector2.ONE * height * (1.0 + 0.35 * glow))
		canvas.draw_colored_polygon(outline, Color(DROP_COLOUR, 0.35 * glow))
		canvas.draw_set_transform(centre, 0.0, Vector2(height, height))
	canvas.draw_colored_polygon(outline, DROP_EMPTY if full < 1.0 else DROP_COLOUR)
	if full > 0.0 and full < 1.0:
		var level: float = 0.5 - full
		for part: PackedVector2Array in Geometry2D.intersect_polygons(outline, PackedVector2Array([
				Vector2(-1.0, level), Vector2(1.0, level), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)])):
			canvas.draw_colored_polygon(part, DROP_COLOUR)
	canvas.draw_polyline(outline, DROP_OUTLINE, 1.5 / height, true)
	canvas.draw_line(outline[outline.size() - 1], outline[0], DROP_OUTLINE, 1.5 / height, true)
	canvas.draw_set_transform(Vector2.ZERO)


## Draws an emptied drop `height` pixels tall centred at `centre` on `canvas`: its pale outline only,
## edged dark so that it reads over any ground, and nothing inside.
static func draw_emptied_drop(canvas: CanvasItem, centre: Vector2, height: float) -> void:
	draw_draining_drop(canvas, centre, height, 0.0)


## Draws the emptied drop's outline, `height` pixels tall at `centre` on `canvas`, holding Blood in dark
## red up to `left` of its height (0 for none): hollow, never the feed drop's pale fill.
static func draw_draining_drop(canvas: CanvasItem, centre: Vector2, height: float, left: float) -> void:
	var outline: PackedVector2Array = drop_outline()
	canvas.draw_set_transform(centre, 0.0, Vector2(height, height))
	if left > 0.0:
		var level: float = 0.5 - minf(left, 1.0)
		for part: PackedVector2Array in Geometry2D.intersect_polygons(outline, PackedVector2Array([
				Vector2(-1.0, level), Vector2(1.0, level), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)])):
			canvas.draw_colored_polygon(part, DROP_BLOOD)
	for layer: int in 2:
		var colour: Color = DROP_OUTLINE if layer == 0 else DROP_COLOUR
		var width: float = (EMPTIED_EDGE if layer == 0 else EMPTIED_LINE) / height
		canvas.draw_polyline(outline, colour, width, true)
		canvas.draw_line(outline[outline.size() - 1], outline[0], colour, width, true)
	canvas.draw_set_transform(Vector2.ZERO)


## Draws a sergeant's two rank chevrons, broad carets one over the other, filling `rect` on `canvas`.
static func draw_chevron(canvas: CanvasItem, rect: Rect2) -> void:
	var rise: float = rect.size.y * 0.45
	for step: int in 2:
		var low: float = rect.end.y - 1.5 - step * (rect.size.y - rise - 3.0)
		var points := PackedVector2Array([
			Vector2(rect.position.x + 1.0, low),
			Vector2(rect.get_center().x, low - rise),
			Vector2(rect.end.x - 1.0, low)])
		canvas.draw_polyline(points, CHEVRON_OUTLINE, 4.5)
		canvas.draw_polyline(points, CHEVRON_COLOUR, 2.5)
