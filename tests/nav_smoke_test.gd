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

		# Fase 2: ráfaga de ruido desde el mismo punto no cambia el objetivo en cada bala,
		# y si un destino cae dentro de la pared no queda empujándola eternamente.
		_world.stalker.reset_to_patrol()
		_world.stalker.global_position = Vector2(760, 240)
		var shot_pos := Vector2(850, 314) # justo sobre la pared horizontal
		_world.stalker.hear_noise({"profile": "pistol", "pos": shot_pos, "radius_px": 896.0, "source": _world.player})
		var first_target: Vector2 = _world.stalker._target_pos
		_check(_world.nav.is_world_point_walkable(first_target), "el objetivo de investigación queda en celda transitable")
		_world.stalker.hear_noise({"profile": "pistol", "pos": shot_pos + Vector2(8, 4), "radius_px": 896.0, "source": _world.player})
		_check(_world.stalker._target_pos.is_equal_approx(first_target), "ráfagas cercanas fusionan el ruido sin rebotar la ruta")

		# Forzar un destino dentro de la zona sólida de la pared con timer corto:
		# antes empujaba la pared eternamente con _steer_direct; ahora frena y vuelve a patrullar.
		_world.stalker.global_position = Vector2(760, 252)
		_world.stalker._target_pos = Vector2(760, 292)
		_world.stalker._path_target = Vector2(INF, INF)
		_world.stalker._repath_timer = 0.0
		_world.stalker._state_timer = 0.5
	elif _frame == 680:
		_check(_world.stalker.state == "patrol", "no queda trabado empujando la pared y vuelve a patrullar (state=%s pos=%s vel=%s timer=%.2f)" % [_world.stalker.state, _world.stalker.global_position, _world.stalker.velocity, _world.stalker._state_timer])
		_finish()


func _finish() -> void:
	_finished = true
	if _failures == 0:
		print("NAV SMOKE OK")
	else:
		printerr("NAV SMOKE FALLÓ (%d fallos)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
