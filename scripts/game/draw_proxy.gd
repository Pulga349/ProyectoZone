extends Node2D
## Nodo auxiliar liviano para delegar `_draw()` a una función `Callable`.
## Permite separar piso, props ordenados por Y y capa superior sin duplicar escenas.

var drawer: Callable = Callable()


func _draw() -> void:
	if drawer.is_valid():
		drawer.call(self)


static func fill_ellipse(canvas: CanvasItem, center: Vector2, radii: Vector2, col: Color, segments: int = 16) -> void:
	var pts := PackedVector2Array()
	for i in segments:
		var a := TAU * float(i) / float(segments)
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	canvas.draw_colored_polygon(pts, col)
