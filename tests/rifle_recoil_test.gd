extends Node
## Prueba del retroceso del fusil: cada disparo patea la mira para arriba con
## fuerza, dos disparos seguidos acumulan subida, y al dejar de disparar la
## mira vuelve a su lugar.
## Uso:  godot --headless --fixed-fps 60 --path . res://tests/rifle_recoil_test.tscn --quit-after 600

const WORLD_SCENE := preload("res://scenes/world/sector_test.tscn")

var _world = null
var _frame := 0
var _failures := 0
var _finished := false
var _recoil_one := 0.0
var _recoil_two := 0.0


func _ready() -> void:
	_world = WORLD_SCENE.instantiate()
	add_child(_world)


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("ok: " + msg)
	else:
		_failures += 1
		printerr("FALLO: " + msg)


func _shoot_right() -> void:
	_world.player.aim_dir = Vector2.RIGHT
	_world.player._fire()


func _physics_process(_delta: float) -> void:
	if _finished:
		return
	_frame += 1
	match _frame:
		3:
			_world.player.global_position = Vector2(200, 780)
			_world.stalker.global_position = Vector2(1500, 100)
			_world.stalker.patrol_points = []
			_world.player._switch_weapon(2)
			_world.player._fire_timer = 0.0
			_world.player._recoil_vec = Vector2.ZERO
		4:
			_shoot_right()
			_recoil_one = _world.player._recoil_vec.length()
			var drift: float = absf(_world.player.aim_direction().angle_to(Vector2.RIGHT))
			_check(_recoil_one > 35.0, "el fusil patea fuerte la mira (%.1f px)" % _recoil_one)
			_check(drift > 0.05, "la mira real del fusil se despega del cursor (%.3f rad)" % drift)
			_check(_world.player._spread_deg >= 3.0, "el disparo de fusil abre el cono (%.1f°)" % float(_world.player._spread_deg))
			_check(_world.player.is_reloading() == false and _world.player.current_mag() == 9, "el fusil gasta una bala por disparo (9/10)")
		34:
			# ~0.5 s después (cooldown de 120 rpm): segundo disparo.
			_shoot_right()
			_recoil_two = _world.player._recoil_vec.length()
			_check(_recoil_two > _recoil_one + 10.0, "dos disparos seguidos acumulan subida (%.1f → %.1f px)" % [_recoil_one, _recoil_two])
			_check(_recoil_two <= 92.0 + 0.01, "la subida respeta el tope de recoil_max_px (%.1f)" % _recoil_two)
		200:
			_check(_world.player._recoil_vec.length() < 2.0, "sin disparar, la mira del fusil vuelve sola (%.2f px)" % float(_world.player._recoil_vec.length()))
			_finish()


func _finish() -> void:
	_finished = true
	if _failures == 0:
		print("RIFLE RECOIL OK")
	else:
		printerr("RIFLE RECOIL FALLÓ (%d fallos)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
