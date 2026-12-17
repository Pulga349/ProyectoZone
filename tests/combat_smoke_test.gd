extends Node
## Prueba de humo de combate: disparo con daño, retroceso, vida, curación,
## ataque cuerpo a cuerpo del acechador y muerte provisional.
## Uso:  godot --headless --fixed-fps 60 --path . res://tests/combat_smoke_test.tscn --quit-after 600

const WORLD_SCENE := preload("res://scenes/world/sector_test.tscn")

var _world = null
var _frame := 0
var _failures := 0
var _finished := false
var _stalker_hp_before := 0.0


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
	match _frame:
		3:
			# Dejar al acechador quieto en línea recta con el jugador.
			_world.player.global_position = Vector2(200, 780)
			_world.stalker.global_position = Vector2(400, 780)
			_world.stalker.state = "patrol"
			_world.stalker.patrol_points = []
		4:
			# Disparar un frame después: la física ya registró la nueva posición.
			_world.player.aim_dir = Vector2.RIGHT
			_stalker_hp_before = _world.stalker.health
			_world.player._fire()
		5:
			_check(_world.stalker.health < _stalker_hp_before, "el disparo daña al acechador")
			_check(_world.player._recoil_vec.length() > 0.0, "el disparo genera retroceso")
			_check(_world.player._spread_deg > 0.0, "el disparo abre el cono (bloom)")
			_world.player.take_damage(30.0, "prueba")
			_check(is_equal_approx(_world.player.health, 70.0), "el daño baja la vida a 70")
		7:
			_world.player.inventory.append("vendaje")
			_world.player._try_heal()
			_check(is_equal_approx(_world.player.health, _world.player.max_health), "el vendaje cura sin pasarse del máximo")
			_check(not _world.player.inventory.has("vendaje"), "el vendaje se consume")
		9:
			_world.stalker.global_position = _world.player.global_position + Vector2(30, 0)
			_world.stalker.state = "chase"
			_world.stalker._last_seen_pos = _world.player.global_position
			_world.stalker._state_timer = 99.0
			_world.stalker._attack_timer = 0.0
		20:
			_check(_world.player.health < _world.player.max_health, "el acechador hace daño al atacar")
			_world.player.take_damage(999.0, "prueba")
			_check(is_equal_approx(_world.player.health, _world.player.max_health), "al morir se resetea la vida (M1)")
			_finish()


func _finish() -> void:
	_finished = true
	if _failures == 0:
		print("COMBAT SMOKE OK")
	else:
		printerr("COMBAT SMOKE FALLÓ (%d fallos)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
