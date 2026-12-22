extends Node
## Prueba de las perillas de armas tomadas de Zero Sievert:
## - caída de daño por distancia (`falloff`): el fusil a 700 px pega mucho menos que a 135 px;
## - retroceso según la distancia de la mira (`recoil_by_distance`): el subfusil patea
##   la mitad a media distancia que a quemarropa, y el fusil patea menos a media distancia;
## - recuperación asistida por movimiento del ratón (`recover_from_mouse_movement`):
##   mover el ratón asienta el arma más rápido que dejarla quieta.
## Uso:  godot --headless --fixed-fps 60 --path . res://tests/weapon_zs_test.tscn --quit-after 600

const WORLD_SCENE := preload("res://scenes/world/sector_test.tscn")

var _world = null
var _frame := 0
var _failures := 0
var _finished := false
var _hp_before := 0.0
var _recoil_smg_close := 0.0
var _recoil_smg_mid := 0.0
var _recoil_rifle_close := 0.0
var _recoil_rifle_mid := 0.0
var _plain_remaining := 0.0
var _mouse_remaining := 0.0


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


func _mouse_move(px: float) -> void:
	var ev := InputEventMouseMotion.new()
	ev.relative = Vector2(px, 0.0)
	Input.parse_input_event(ev)


func _physics_process(_delta: float) -> void:
	if _finished:
		return
	_frame += 1
	var pl = _world.player
	var st = _world.stalker
	match _frame:
		3:
			pl.global_position = Vector2(200, 780)
			# En y=780 hay pasillo despejado hasta el fondo del sector.
			st.global_position = Vector2(900, 780)
			st.state = "patrol"
			st.patrol_points = []
			st._rng.seed = 7
			pl._switch_weapon(2)  # fusil
			pl._fire_timer = 0.0
			pl._recoil_vec = Vector2.ZERO
			pl._spread_deg = 0.0
		4:
			# Tiro lejano: 700 px al centro del acechador, impacto a 700 - 15 = 685 px.
			pl.aim_dir = Vector2.RIGHT
			pl.aim_distance_px = 150.0
			_hp_before = st.health
			pl._fire()
		5:
			var lost: float = _hp_before - st.health
			# El impacto es a ~685 px: 30 × 0,4 = 12 (el margen de colisión corre décimas).
			_check(lost > 11.0 and lost < 13.0, "daño del fusil a ~685 px = %.1f (esperado ~12 = 30 × 0,4)" % lost)
			_check(lost < 20.0, "a 685 px el fusil hace mucho menos daño que a quemarropa (%.1f < 20)" % lost)
			st.global_position = Vector2(350, 780)
			pl._recoil_vec = Vector2.ZERO
			pl._spread_deg = 0.0
		6:
			# Tiro cercano: 150 px al centro, impacto a 135 px -> daño completo.
			pl.aim_dir = Vector2.RIGHT
			pl.aim_distance_px = 150.0
			_hp_before = st.health
			pl._fire()
		7:
			var lost_near: float = _hp_before - st.health
			_check(absf(lost_near - 30.0) < 0.05, "a 135 px el fusil hace daño completo (%.1f = 30)" % lost_near)

			# El acechador herido se saca de escena para probar el retroceso tranquilo.
			st.reset_to_patrol()
			st.global_position = Vector2(1500, 100)
			st.health = st.max_health
			st.patrol_points = []
			pl.global_position = Vector2(200, 780)
			pl.health = pl.max_health

			# --- Retroceso según distancia de la mira ---
			pl._switch_weapon(1)  # subfusil (6–6,7 px de pateo a multiplicador 1,0)
			pl.aim_dir = Vector2.UP
			pl._spread_deg = 0.0
			pl._recoil_vec = Vector2.ZERO
			pl.aim_distance_px = 10.0  # casi encima: multiplicador ~0,98
			pl._fire()
			_recoil_smg_close = pl._recoil_vec.length()
			pl._spread_deg = 0.0
			pl._recoil_vec = Vector2.ZERO
			pl.aim_distance_px = 300.0  # banda 260–375 px: multiplicador 0,5
			pl._fire()
			_recoil_smg_mid = pl._recoil_vec.length()
			var ratio: float = _recoil_smg_mid / maxf(_recoil_smg_close, 0.001)
			_check(_recoil_smg_close > 5.6 and _recoil_smg_close < 6.8, "subfusil apuntando casi encima patea lo esperado (%.1f px; rango 5,9–6,6)" % _recoil_smg_close)
			_check(ratio > 0.4 and ratio < 0.6, "subfusil a 300 px patea ~mitad que a quemarropa (%.0f%%)" % (ratio * 100.0))

			pl._switch_weapon(2)  # fusil (pateo 13 ± 5 lateral)
			pl.aim_dir = Vector2.UP
			pl._spread_deg = 0.0
			pl._recoil_vec = Vector2.ZERO
			pl.aim_distance_px = 150.0  # multiplicador 1,0
			pl._fire()
			_recoil_rifle_close = pl._recoil_vec.length()
			pl._spread_deg = 0.0
			pl._recoil_vec = Vector2.ZERO
			pl.aim_distance_px = 450.0  # banda 310–615 px: multiplicador 0,65
			pl._fire()
			_recoil_rifle_mid = pl._recoil_vec.length()
			var ratio_r: float = _recoil_rifle_mid / maxf(_recoil_rifle_close, 0.001)
			_check(_recoil_rifle_close > 12.5 and _recoil_rifle_close < 14.2, "fusil apuntando a 150 px patea lo esperado (%.1f px; rango 13–14)" % _recoil_rifle_close)
			_check(ratio_r > 0.58 and ratio_r < 0.72, "fusil a 450 px patea 0,65x que a 150 px (%.1f px, %.0f%%)" % [_recoil_rifle_mid, ratio_r * 100.0])
		10:
			# --- Recuperación asistida por movimiento del ratón ---
			# Sin mover el ratón: el subfusil recupera 55 px/s (0,92 px por frame).
			pl._switch_weapon(1)
			pl._spread_deg = 0.0
			pl._recoil_vec = Vector2(0, -30)
		16:
			_plain_remaining = pl._recoil_vec.length()
			_check(_plain_remaining < 27.5 and _plain_remaining > 21.0, "sin mover el ratón el retroceso baja a %.1f px en ~0,1 s" % _plain_remaining)
			pl._recoil_vec = Vector2(0, -30)
		17, 18, 19, 20, 21, 22, 23:
			# 40 px de movimiento por frame = tope de `mouse_dis_max` (1,2x de recuperación).
			_mouse_move(40.0)
		26:
			_mouse_remaining = pl._recoil_vec.length()
			_check(_mouse_remaining < _plain_remaining - 5.0, "mover el ratón asienta el subfusil más rápido (%.1f px vs %.1f px)" % [_mouse_remaining, _plain_remaining])
			_finish()


func _finish() -> void:
	_finished = true
	if _failures == 0:
		print("WEAPON ZS OK")
	else:
		printerr("WEAPON ZS FALLÓ (%d fallos)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
