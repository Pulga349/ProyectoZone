extends Node
## Prueba de fuego automático: mantener el clic con el subfusil dispara en
## ráfaga, el retroceso mueve la mira real (aim_direction) y al soltar se
## detiene y la mira vuelve.
## Uso:  godot --headless --fixed-fps 60 --path . res://tests/auto_fire_test.tscn --quit-after 600

const WORLD_SCENE := preload("res://scenes/world/sector_test.tscn")

var _world = null
var _frame := 0
var _failures := 0
var _finished := false
var _mag_holding := 0
var _recoil_at_release := Vector2.ZERO
var _drifted := false


func _ready() -> void:
	_world = WORLD_SCENE.instantiate()
	add_child(_world)


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("ok: " + msg)
	else:
		_failures += 1
		printerr("FALLO: " + msg)


func _mouse(pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _physics_process(_delta: float) -> void:
	if _finished:
		return
	_frame += 1
	match _frame:
		3:
			_world.player.global_position = Vector2(200, 780)
			_world.stalker.global_position = Vector2(1500, 100)
			_world.stalker.patrol_points = []
			_world.player._switch_weapon(1)
			_world.player._fire_timer = 0.0
		4:
			_mouse(true)
		20:
			# Tras ~0.25 s sosteniendo ya deben haber salido varios tiros.
			var shots: int = 30 - int(_world.player.current_mag())
			_check(shots >= 3, "el subfusil dispara en ráfaga al mantener el clic (%d tiros en 0.25 s)" % shots)
		60:
			var dir_now: Vector2 = _world.player.aim_direction()
			var dir_mouse: Vector2 = _world.player.aim_dir
			_check(absf(dir_now.angle_to(dir_mouse)) > 0.002, "el retroceso mueve la mira real respecto del ratón")
			_check(_world.player._recoil_vec.y < 0.0, "el retroceso acumulado tira hacia arriba")
			_drifted = true
		80:
			_check(_world.player.current_mag() <= 18, "a 1.2 s de mantener el clic el cargador bajó (%d/30)" % int(_world.player.current_mag()))
			_mouse(false)
		84:
			# Input.parse_input_event se aplica al inicio del frame siguiente.
			_mag_holding = _world.player.current_mag()
			_recoil_at_release = _world.player._recoil_vec
			_check(_world.player._mouse_held == false, "soltar el clic suelta el gatillo")
		100:
			_check(_world.player.current_mag() == _mag_holding, "al soltar el clic deja de disparar")
			_check(_world.player._recoil_vec.length() < _recoil_at_release.length(), "al soltar, el retroceso empieza a recuperarse")
			_finish()


func _finish() -> void:
	if not _drifted:
		_check(false, "no se llegó a evaluar el retroceso en ráfaga")
	_finished = true
	if _failures == 0:
		print("AUTO FIRE OK")
	else:
		printerr("AUTO FIRE FALLÓ (%d fallos)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
