extends Node
## Prueba de la IA armada del acechador (referencia: NPCs de Zero Sievert):
## retardo de reflejos antes del primer disparo, mira con retraso, círculo de
## error que crece al disparar y se cierra al pausar, ráfagas con pausas,
## recarga (retrocediendo si el jugador está cerca) y reacción al ser herido.
## Uso:  godot --headless --fixed-fps 60 --path . res://tests/ai_zs_test.tscn --quit-after 1200

const WORLD_SCENE := preload("res://scenes/world/sector_test.tscn")

var _world = null
var _frame := 0
var _failures := 0
var _finished := false

var _phase := 0
var _acq_frame := -1
var _first_shot_frame := -1
var _shot_frames: Array[int] = []
var _seen_shots := 0
var _max_radius := 0.0
var _saw_burst := false
var _decay_start_frame := -1
var _decay_start_radius := 0.0
var _decay_checked := false

var _moved_player := false
var _move_frame := -1
var _lag_checked := false
var _converge_frame := -1
var _converge_checked := false
var _window_end := -1

var _reload_request_frame := -1
var _reload_start_frame := -1
var _reload_start_dist := 0.0
var _reload_mid_checked := false
var _reload_done_frame := -1

var _hit_setup_frame := -1
var _hit_frame := -1
var _hit_shots := 0
var _hit_no_fire_frame := -1
var _hit_fire_frame := -1


func _ready() -> void:
	_world = WORLD_SCENE.instantiate()
	add_child(_world)


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("ok: " + msg)
	else:
		_failures += 1
		printerr("FALLO: " + msg)


func _keep_player_alive() -> void:
	if _world.player.health < 50.0:
		_world.player.health = _world.player.max_health


func _physics_process(_delta: float) -> void:
	if _finished:
		return
	_frame += 1
	var pl = _world.player
	var st = _world.stalker

	if _frame == 3:
		# Escenario base: pasillo inferior despejado, jugador a la izquierda,
		# acechador a 150 px mirándolo de frente y sin strafe (posición fija).
		pl.global_position = Vector2(200, 780)
		pl.health = pl.max_health
		st.health = st.max_health
		st.global_position = Vector2(350, 780)
		st.facing = Vector2.LEFT
		st.state = "patrol"
		st.patrol_points = []
		st.velocity = Vector2.ZERO
		st.ammo_in_mag = 20
		st.shots_fired = 0
		st._was_seeing = false
		st._sees_player = false
		st._seeing_time = 0.0
		st.reaction_delay_s = 0.0
		st._hit_react_timer = 0.0
		st._reloading = false
		st._reload_timer = 0.0
		st._fire_timer = 0.0
		st._in_burst = false
		st._pause_timer = 0.0
		st._strafe_left = 0.0
		st._strafe_cooldown_left = 9999.0
		st._strafe_pause_left = 0.0
		st._relocate_timer = 0.0
		st._relocate_cooldown_left = 9999.0
		st._settle_full = Vector2.ZERO
		st._settle_vec = Vector2.ZERO
		st._lead_vec = Vector2.ZERO
		st._lead_smooth = Vector2.ZERO
		st._abandoning = false
		st.aim_radius_px = 16.0
		st._aim_point = pl.global_position
		st._last_seen_pos = pl.global_position
		st._rng.seed = 424242
		_phase = 1
		return

	if _phase == 0:
		return

	_keep_player_alive()

	# Registro de disparos (para analizar ráfagas y pausas).
	while _seen_shots < st.shots_fired:
		_shot_frames.append(_frame)
		_seen_shots += 1

	# --- Fase 1: reflejos, mira con retraso, círculo de error, ráfagas ------
	if _phase == 1:
		if _acq_frame < 0 and st.reaction_delay_s > 0.0:
			_acq_frame = _frame
			_check(absf(st.reaction_delay_s - 0.4095) < 0.01, "retardo de reflejos a 150 px de frente = %.3f s (0,33 + 0,25 × 70/220)" % st.reaction_delay_s)
		if _first_shot_frame < 0 and st.shots_fired >= 1:
			_first_shot_frame = _frame
			var diff := _first_shot_frame - _acq_frame
			var expect := int(round(st.reaction_delay_s * 60.0))
			_check(diff >= expect - 1 and diff <= expect + 3, "primer disparo tras el retardo de reflejos (frame %d, esperado ~%d)" % [diff, expect])
		if _acq_frame >= 0:
			_max_radius = maxf(_max_radius, st.aim_radius_px)
		if st._in_burst:
			_saw_burst = true
		elif _saw_burst and not _decay_checked and st.aim_radius_px > st._aim_radius_min + 1.0:
			# Recién terminada una ráfaga: el círculo de error se cierra en la pausa.
			if _decay_start_frame < 0:
				_decay_start_frame = _frame
				_decay_start_radius = st.aim_radius_px
			elif _frame >= _decay_start_frame + 6:
				_check(st.aim_radius_px < _decay_start_radius - 1.0, "el círculo de error se cierra en la pausa (%.1f → %.1f px en 0,1 s)" % [_decay_start_radius, st.aim_radius_px])
				_decay_checked = true

		if _first_shot_frame >= 0 and not _moved_player and _frame >= _first_shot_frame + 5:
			pl.global_position = Vector2(200, 820)  # 40 px abajo, a mitad de ráfaga
			_moved_player = true
			_move_frame = _frame
		if _moved_player and not _lag_checked and _frame >= _move_frame + 2:
			var lag: float = st._aim_point.distance_to(pl.global_position)
			_check(lag > 4.0, "la mira del acechador persigue con retraso (%.1f px detrás)" % lag)
			_lag_checked = true
			_converge_frame = _frame + 45
		if _lag_checked and not _converge_checked and _frame >= _converge_frame:
			var rest: float = st._aim_point.distance_to(pl.global_position)
			_check(rest < 3.0, "la mira alcanza al jugador quieto (%.1f px)" % rest)
			_converge_checked = true
		if _first_shot_frame >= 0 and _window_end < 0 and _frame >= _first_shot_frame + 130:
			_window_end = _frame

		if _window_end > 0:
			_analyze_bursts()
			# Pasar a la prueba de recarga: dejar el cargador casi vacío.
			st.ammo_in_mag = 1
			_reload_request_frame = _frame
			_phase = 2
		return

	# --- Fase 2: recarga (retrocede si el jugador está a menos de 160 px) ---
	if _phase == 2:
		if _reload_start_frame < 0 and st._reloading:
			_reload_start_frame = _frame
			_reload_start_dist = st.global_position.distance_to(pl.global_position)
			_check(st.ammo_in_mag == 0, "el acechador recarga al vaciar el cargador")
		if _reload_start_frame < 0 and _frame > _reload_request_frame + 90:
			_check(false, "el acechador no llegó a recargar a tiempo")
			_reload_start_frame = _frame
			_reload_done_frame = _frame + 2
			_reload_mid_checked = true
		if _reload_start_frame >= 0 and not _reload_mid_checked and _frame >= _reload_start_frame + 60:
			_check(st._reloading and st.ammo_in_mag == 0, "a 1,0 s sigue recargando (dura 1,8 s)")
			var d_now: float = st.global_position.distance_to(pl.global_position)
			_check(d_now > _reload_start_dist + 20.0, "recarga retrocediendo con el jugador cerca (%.0f → %.0f px)" % [_reload_start_dist, d_now])
			_reload_mid_checked = true
		# La recarga dura 1,8 s; justo al terminar el cargador vuelve a 20 y
		# recién después retoma el fuego. Se detecta la transición.
		if _reload_start_frame >= 0 and _reload_done_frame < 0 and not st._reloading:
			_reload_done_frame = _frame
			var elapsed := _frame - _reload_start_frame
			_check(absf(elapsed - 108.0) <= 3.0, "la recarga dura 1,8 s (%d frames)" % elapsed)
			_check(st.ammo_in_mag == 20, "al terminar la recarga el cargador vuelve a 20 balas (%d)" % st.ammo_in_mag)
		if _reload_done_frame >= 0:
			# Preparar la prueba de reacción al ser herido por la espalda.
			st.health = st.max_health
			st.global_position = Vector2(350, 780)
			st._home_pos = Vector2(350, 780)
			st.facing = Vector2.RIGHT  # de espaldas al jugador
			st.state = "patrol"
			st.patrol_points = []
			st.velocity = Vector2.ZERO
			st.ammo_in_mag = 20
			st.shots_fired = 0
			_seen_shots = 0
			_shot_frames.clear()
			st._was_seeing = false
			st._sees_player = false
			st._seeing_time = 0.0
			st.reaction_delay_s = 0.0
			st._hit_react_timer = 0.0
			st._reloading = false
			st._reload_timer = 0.0
			st._fire_timer = 0.0
			st._in_burst = false
			st._pause_timer = 0.0
			st._strafe_left = 0.0
			st._strafe_cooldown_left = 9999.0
			st._strafe_pause_left = 0.0
			st._relocate_timer = 0.0
			st._relocate_cooldown_left = 9999.0
			st._settle_full = Vector2.ZERO
			st._settle_vec = Vector2.ZERO
			st._settle_started = false
			st._lead_vec = Vector2.ZERO
			st._lead_smooth = Vector2.ZERO
			st._abandoning = false
			st._idle_scan_active = false
			st.aim_radius_px = 16.0
			st._aim_point = Vector2(230, 780)
			st._last_seen_pos = Vector2(230, 780)
			st._rng.seed = 515151
			pl.global_position = Vector2(230, 780)
			pl.health = pl.max_health
			pl._switch_weapon(1)  # subfusil: 15 de daño a 105 px
			pl._fire_timer = 0.0
			pl._recoil_vec = Vector2.ZERO
			pl._spread_deg = 0.0
			_hit_setup_frame = _frame
			_phase = 3
		return

	# --- Fase 3: reacción al ser herido -------------------------------------
	if _phase == 3:
		if _frame == _hit_setup_frame + 1:
			# Dispararle por la espalda (fuera de su cono de visión).
			pl.aim_dir = Vector2.RIGHT
			pl.aim_distance_px = 100.0
			pl._fire()
			_check(absf(st.health - 85.0) < 0.05, "disparo por la espalda: 15 de daño (vida %.1f)" % st.health)
			_check(st.state == "chase", "al ser herido pasa a perseguir al tirador")
			_check(st._hit_react_timer > 0.2, "reacción al ser herido: tarda en reaccionar (%.2f s)" % st._hit_react_timer)
			_check(st._last_seen_pos.is_equal_approx(pl.global_position), "al ser herido va hacia la posición del tirador")
			_hit_frame = _frame
			_hit_shots = st.shots_fired
			_hit_no_fire_frame = _frame + 13
			_hit_fire_frame = _frame + 80
		if _hit_frame > 0 and _frame == _hit_no_fire_frame:
			_check(st.shots_fired == _hit_shots, "no dispara mientras se recupera del golpe (0,2 s)")
		if _hit_frame > 0 and _frame >= _hit_fire_frame:
			_check(st.shots_fired > _hit_shots, "se da vuelta y responde al fuego (%d tiros)" % (st.shots_fired - _hit_shots))
			_finish()


func _analyze_bursts() -> void:
	_check(_lag_checked and _converge_checked, "se probaron el retraso y la convergencia de la mira")
	_check(_max_radius > 24.0 and _max_radius <= 32.0 + 0.01, "el círculo de error crece al disparar (máximo %.1f px, tope 32)" % _max_radius)
	_check(_decay_checked, "se probó el cierre del círculo de error en una pausa")
	_check(_shot_frames.size() >= 6, "ráfagas: dispara varios tiros en la ventana (%d)" % _shot_frames.size())
	var min_gap := 9999
	var max_gap := 0
	for i in range(1, _shot_frames.size()):
		var gap: int = _shot_frames[i] - _shot_frames[i - 1]
		min_gap = mini(min_gap, gap)
		max_gap = maxi(max_gap, gap)
	_check(min_gap >= 5 and min_gap <= 7, "dentro de la ráfaga dispara a 600 rpm (~6 frames entre tiros; mínimo %d)" % min_gap)
	_check(max_gap >= 25, "entre ráfagas hay una pausa (%d frames = %.2f s)" % [max_gap, float(max_gap) / 60.0])


func _finish() -> void:
	_finished = true
	if _failures == 0:
		print("AI ZS OK")
	else:
		printerr("AI ZS FALLÓ (%d fallos)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
