extends RefCounted
## Navegación en grilla para la IA (AStarGrid2D), construida desde los
## rectángulos de pared de data/zones.json. Sin nodos ni NavigationServer:
## la misma lógica se puede reutilizar en el servidor headless.

var _astar: AStarGrid2D = null
var _cell := 24.0
var _cols := 0
var _rows := 0
var _initialized := false


## size_px: tamaño del sector. walls: array de [x, y, w, h].
## clearance_px: margen alrededor de cada pared (radio del agente + holgura).
func setup(size_px: Vector2, cell_px: float, walls: Array, clearance_px: float) -> void:
	_cell = maxf(8.0, cell_px)
	_cols = int(ceil(size_px.x / _cell))
	_rows = int(ceil(size_px.y / _cell))

	_astar = AStarGrid2D.new()
	_astar.region = Rect2i(0, 0, _cols, _rows)
	_astar.cell_size = Vector2(_cell, _cell)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()

	for w in walls:
		var rect := Rect2(
			float(w[0]) - clearance_px,
			float(w[1]) - clearance_px,
			float(w[2]) + clearance_px * 2.0,
			float(w[3]) + clearance_px * 2.0
		)
		_mark_rect_solid(rect)

	_initialized = true


func is_ready() -> bool:
	return _initialized


func world_to_id(pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos.x / _cell)), int(floor(pos.y / _cell)))


func id_to_world(id: Vector2i) -> Vector2:
	return Vector2(id) * _cell + Vector2(_cell, _cell) * 0.5


func is_world_point_walkable(pos: Vector2) -> bool:
	return _is_open(world_to_id(pos))


## Devuelve la posición transitable más cercana a `pos` (o `pos` si ya es transitable).
func nearest_walkable_point(pos: Vector2) -> Vector2:
	if not _initialized:
		return pos
	var id := world_to_id(pos)
	if _is_open(id):
		return pos
	var open_id := _nearest_open(id)
	if open_id.x < 0:
		return pos
	return id_to_world(open_id)


## Ruta desde/hacia posiciones del mundo. Si el destino cae dentro de una pared
## (por ejemplo, una estimación imprecisa de sonido), se aproxima al punto
## transitable más cercano y se devuelve la mejor ruta parcial.
func find_path(from_pos: Vector2, to_pos: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	if not _initialized:
		return out

	var from_id := _nearest_open(world_to_id(from_pos))
	var to_id := _nearest_open(world_to_id(to_pos))
	if from_id.x < 0 or to_id.x < 0:
		return out
	if from_id == to_id:
		out.append(to_pos if _is_open(world_to_id(to_pos)) else id_to_world(to_id))
		return out

	var ids := _astar.get_id_path(from_id, to_id, true)
	for id in ids:
		out.append(id_to_world(id))
	# Si el destino exacto es transitable, terminar ahí (más natural que el centro de la celda).
	if not out.is_empty() and _is_open(world_to_id(to_pos)):
		out[out.size() - 1] = to_pos
	return out


func _mark_rect_solid(rect: Rect2) -> void:
	var x0 := maxi(0, int(floor(rect.position.x / _cell)))
	var y0 := maxi(0, int(floor(rect.position.y / _cell)))
	var x1 := mini(_cols - 1, int(floor((rect.position.x + rect.size.x) / _cell)))
	var y1 := mini(_rows - 1, int(floor((rect.position.y + rect.size.y) / _cell)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			_astar.set_point_solid(Vector2i(x, y), true)


func _is_open(id: Vector2i) -> bool:
	if not _astar.region.has_point(id):
		return false
	return not _astar.is_point_solid(id)


func _nearest_open(id: Vector2i) -> Vector2i:
	if _is_open(id):
		return id
	for radius in range(1, 16):
		for dx in range(-radius, radius + 1):
			for dy in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				var candidate := id + Vector2i(dx, dy)
				if _is_open(candidate):
					return candidate
	return Vector2i(-1, -1)
