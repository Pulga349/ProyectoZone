extends Node
## Prueba del fusil (automático, 600 rpm, 30 de daño, 20 balas):
## - cada disparo patea la mira para arriba y la despega del cursor;
## - mantener el clic dispara en ráfaga a cadencia completa;
## - la subida se acumula de forma notoria y persistente, con tope;
## - al soltar deja de disparar y la mira vuelve sola (lento: 42 px/s).
## Uso:  godot --headless --fixed-fps 60 --path . res://tests/rifle_recoil_test.tscn --quit-after 600

const WORLD_SCENE := preload("res://scenes/world/sector_test.tscn")

var _world = null
var _frame := 0
var _failures := 0
var _finished := false
var _recoil_one := 0.0
var _mag_after_one := 0
var _mag_before_hold := 0
var _mag_at_release := 0
var _recoil_at_release := 0.0
var _recoil_mid_hold := 0.0


func _ready() -> void:
	seed(20261217)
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


func _shoot_right() -> void:
	_world.player.aim_dir = Vector2.RIGHT
	# Cursor cerca (banda 0–240 px): multiplicador de retroceso 1.0.
	_world.player.aim_distance_px = 150.0
	_world.player._fire()


func _physics_process(_delta: float) -> void:
	if _finished:
		return
	_frame += 1
	var pl = _world.player
	match _frame:
		3:
			pl.global_position = Vector2(200, 780)
			_world.stalker.global_position = Vector2(1500, 100)
			_world.stalker.patrol_points = []
			pl._switch_weapon(2)
			pl._fire_timer = 0.0
			pl._recoil_vec = Vector2.ZERO
			pl._spread_deg = 0.0
			_check(str(pl._weapon.get("fire_mode", "")) == "auto", "el fusil es automático")
			_check(int(pl._weapon.get("magazine", 0)) == 20, "el fusil tiene cargador de 20")
		4:
			_shoot_right()
			_recoil_one = pl._recoil_vec.length()
			_mag_after_one = pl.current_mag()
			var drift: float = absf(pl.aim_direction().angle_to(Vector2.RIGHT))
			_check(_recoil_one > 12.5 and _recoil_one < 14.5, "cada disparo de fusil patea la mira (%.1f px; pateo 13 ± 5 lateral)" % _recoil_one)
			_check(drift > 0.015, "la mira real del fusil se despega del cursor (%.3f rad)" % drift)
			_check(pl._spread_deg >= 1.7 and pl._spread_deg <= 1.9, "el disparo de fusil abre el cono (%.1f°)" % float(pl._spread_deg))
			_check(not pl.is_reloading() and _mag_after_one == 19, "el fusil gasta una bala por disparo (19/20)")
			_check(is_equal_approx(pl.damage_at_distance(135.0), 30.0), "el fusil hace 30 de daño a quemarropa y %.0f a 685 px" % pl.damage_at_distance(685.0))
		5:
			# Preparar ráfaga sostenida con clic mantenido.
			pl._recoil_vec = Vector2.ZERO
			pl._spread_deg = 0.0
			pl._fire_timer = 0.0
			_mag_before_hold = pl.current_mag()
			_mouse(true)
		66:
			# 1,0 s sosteniendo: a 600 rpm deberían salir 10 tiros.
			var shots: int = _mag_before_hold - pl.current_mag()
			_check(shots >= 9 and shots <= 11, "mantener el clic dispara en ráfaga a 600 rpm (%d tiros en 1,0 s)" % shots)
			_recoil_mid_hold = pl._recoil_vec.length()
			_check(_recoil_mid_hold > 60.0, "la subida se acumula de forma notoria (%.1f px tras 1 s)" % _recoil_mid_hold)
			_check(_recoil_mid_hold <= 92.0 + 0.01, "la subida respeta el tope de recoil_max_px (%.1f)" % _recoil_mid_hold)
			_check(pl._spread_deg > 5.0, "el bloom crece durante la ráfaga (%.1f°)" % float(pl._spread_deg))
			_mouse(false)
		68:
			# Input.parse_input_event se aplica al inicio del frame siguiente.
			_mag_at_release = pl.current_mag()
			_recoil_at_release = pl._recoil_vec.length()
		90:
			_check(pl.current_mag() == _mag_at_release, "al soltar el clic deja de disparar (%d/%d)" % [pl.current_mag(), _mag_at_release])
			_check(pl._recoil_vec.length() < _recoil_at_release - 8.0, "al soltar, la subida empieza a recuperarse (%.1f → %.1f px)" % [_recoil_at_release, pl._recoil_vec.length()])
			_check(pl._recoil_vec.length() > _recoil_at_release * 0.5, "la recuperación del fusil es lenta y persistente (%.1f px a los 0,35 s)" % pl._recoil_vec.length())
		240:
			_check(pl._recoil_vec.length() < 1.0, "sin disparar, la mira del fusil vuelve sola (%.2f px)" % float(pl._recoil_vec.length()))
			_finish()


func _finish() -> void:
	_finished = true
	if _failures == 0:
		print("RIFLE RECOIL OK")
	else:
		printerr("RIFLE RECOIL FALLÓ (%d fallos)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
