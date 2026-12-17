extends Node
## Prueba de integración de navegación: pone al acechador de un lado de una
## pared y un objetivo del otro; debe rodearla en vez de quedarse empujando.
## Uso:  godot --headless --fixed-fps 60 --path . res://tests/nav_smoke_test.tscn --quit-after 1500

const WORLD_SCENE := preload("res://scenes/world/sector_test.tscn")

var _world = null
var _frame := 0
var _failures := 0
var _finished := false


func _ready() -> void:
	_world = WORLD_SCENE.instantiate()
	add_child(_world)


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("ok: " + msg)
	else:
		_failures += 1
		printerr("FALLO: " + msg)


func _physics_process(_delta: float) -> void:
	if _finished:
		return
	_frame += 1
	if _frame == 3:
		# Pared horizontal en x 700..1000, y 300..328. Objetivo debajo, a la izquierda del muro vertical.
		_world.player.global_position = Vector2(140, 820)
		_world.stalker.global_position = Vector2(780, 200)
		_world.stalker.state = "investigate"
		_world.stalker._target_pos = Vector2(760, 420)
		_world.stalker._state_timer = 999.0
		_world.stalker._path_target = Vector2(INF, INF)
	elif _frame == 600:
		var pos: Vector2 = _world.stalker.global_position
		_check(pos.y > 330.0, "el acechador cruzó al otro lado de la pared (y=%.0f)" % pos.y)
		_check(pos.distance_to(Vector2(760, 420)) < 80.0, "el acechador llegó cerca del objetivo rodeando la pared")
		_check(not _world.stalker.path_points.is_empty(), "el acechador tiene una ruta A* activa")
		_finish()


func _finish() -> void:
	_finished = true
	if _failures == 0:
		print("NAV SMOKE OK")
	else:
		printerr("NAV SMOKE FALLÓ (%d fallos)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
