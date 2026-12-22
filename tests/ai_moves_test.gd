extends Node
## Pruebas de las tácticas de movimiento replicadas de Zero Sievert:
## - ráfaga lejana por cantidad de balas (6–10) con pausa corta (0,08–0,15 s);
## - strafe de 40 px en 1,25 s + pausa de 0,25 s + cooldown de 1,25 s;
## - reubicación (relocation) tras la ráfaga: >=96 px, ángulo 65–135°,
##   duración 3–4 s y cooldown de 2 s entre arranques;
## - abandono por vida baja (<30 %): huye, dispara solo a <= range×1,3 y
##   vuelve a pelear recién al superar el umbral + 10 %.
## Uso:  godot --headless --fixed-fps 60 --path . res://tests/ai_moves_test.tscn --quit-after 2400

const WORLD_SCENE := preload("res://scenes/world/sector_test.tscn")

var _world = null
var _frame := 0
var _failures := 0
var _finished := false
var _phase := 0
var _phase_start := 0

# Fase A: ráfaga lejana
var _seen_shots := 0
var _a_shot_frames: Array[int] = []
var _a_burst_started := false
var _a_burst_done := false
var _a_burst_start_seen := 0
var _a_burst_shots := 0
var _a_max_rounds := 0
var _a_pause := -1.0
var _a_last_shot_frame := -1
var _a_burst_end_frame := -1

# Fase B: strafe
var _b_stage := 0
var _b_start_frame := -1
var _b_start_pos := Vector2.ZERO
var _b_end_frame := -1
var _b_end_pos := Vector2.ZERO
var _b_cd_start_frame := -1

# Fase C: relocation
var _c_active := false
var _c_start_frame := -1
var _c_start_pos := Vector2.ZERO
var _c_max_disp := 0.0
var _c_starts: Array[int] = []
var _c_count := 0

# Fase D: abandono
var _d_stage := 0
var _d_stage_frame := 0
var _d_start_x := 0.0
var _d_prev_shots := 0
var _d_fired_while_fleeing := false
var _d_cross_frame := -1
var _d_shots_at_cross := 0
var _d_recover_x := 0.0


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


func _reset(player_pos: Vector2, bot_pos: Vector2, facing: Vector2, seed_value: int, strafe_cd: float, relocate_cd: float) -> void:
	var pl = _world.player
	var st = _world.stalker
	pl.global_position = player_pos
	pl.velocity = Vector2.ZERO
	pl.health = pl.max_health
	st.global_position = bot_pos
	st._home_pos = bot_pos
	st.facing = facing
	st.state = "patrol"
	st.patrol_points = []
	st.velocity = Vector2.ZERO
	st.health = st.max_health
	st.ammo_in_mag = st._mag_size()
	st.shots_fired = 0
	st._was_seeing = false
	st._sees_player = false
	st._seeing_time = 0.0
	st.reaction_delay_s = 0.0
	st._hit_react_timer = 0.0
	st._reloading = false
	st._reload_timer = 0.0
	st._reload_retreating = false
	st._fire_timer = 0.0
	st._in_burst = false
	st._burst_timed = false
	st._burst_time_left = 0.0
	st._burst_rounds_left = 0
	st._pause_timer = 0.0
	st._pause_after_burst = 0.0
	st._strafe_left = 0.0
	st._strafe_cooldown_left = strafe_cd
	st._strafe_pause_left = 0.0
	st._strafe_dir = Vector2.ZERO
	st._relocate_timer = 0.0
	st._relocate_cooldown_left = relocate_cd
	st._relocate_dest = Vector2.ZERO
	st._settle_full = Vector2.ZERO
	st._settle_vec = Vector2.ZERO
	st._settle_time = 0.0
	st._settle_remaining = 0.0
	st._settle_started = false
	st._sight_lost_ago = 999.0
	st._lead_smooth = Vector2.ZERO
	st._lead_vec = Vector2.ZERO
	st._abandoning = false
	st._idle_scan_active = false
	st.aim_radius_px = st._aim_radius_min
	st._aim_point = player_pos
	st._last_seen_pos = player_pos
	st._rng.seed = seed_value


func _physics_process(_delta: float) -> void:
	if _finished:
		return
	_frame += 1
	if _phase == 0:
		if _frame >= 3:
			_start_a()
		return
	_keep_player_alive()
	var pl = _world.player
	var st = _world.stalker
	# Munición llena siempre: estas pruebas miran tácticas, no recargas.
	st.ammo_in_mag = st._mag_size()
	match _phase:
		1:
			_tick_a(pl, st)
		2:
			_tick_b(pl, st)
		3:
			_tick_c(pl, st)
		4:
			_tick_d(pl, st)


# --- Fase A: ráfaga lejana (trigger 6–10 balas, pausa 0,08–0,15 s) ----------

func _start_a() -> void:
	_reset(Vector2(150, 800), Vector2(440, 800), Vector2.LEFT, 61001, 9999.0, 9999.0)
	_phase = 1
	_phase_start = _frame
	_seen_shots = 0
	_a_shot_frames.clear()
	_a_burst_started = false
	_a_burst_done = false
	_a_burst_start_seen = 0
	_a_burst_shots = 0
	_a_max_rounds = 0
	_a_pause = -1.0
	_a_last_shot_frame = -1
	_a_burst_end_frame = -1


func _tick_a(_pl, st) -> void:
	var new_shot := false
	while _seen_shots < st.shots_fired:
		_a_shot_frames.append(_frame)
		_seen_shots += 1
		new_shot = true
	if new_shot:
		_a_last_shot_frame = _a_shot_frames[_a_shot_frames.size() - 1]

	if not _a_burst_started:
		if st._in_burst:
			_a_burst_started = true
			_a_burst_start_seen = _seen_shots
			_a_max_rounds = maxi(_a_max_rounds, st._burst_rounds_left)
		elif _frame > _phase_start + 180:
			_check(false, "no arrancó la ráfaga lejana a 290 px")
			_finish()
		return

	if st._in_burst:
		_a_max_rounds = maxi(_a_max_rounds, st._burst_rounds_left)
		_a_burst_shots = _seen_shots - _a_burst_start_seen
		return

	if not _a_burst_done:
		_a_burst_done = true
		_a_burst_end_frame = _frame
		_a_burst_shots = _seen_shots - _a_burst_start_seen
		_a_pause = st._pause_after_burst
		_check(_a_burst_shots >= 6 and _a_burst_shots <= 10, "ráfaga lejana de 6–10 balas (%d)" % _a_burst_shots)
		_check(_a_max_rounds >= 6 and _a_max_rounds <= 10, "trigger_rounds_min/max en 6–10 (observado %d)" % _a_max_rounds)
		_check(_a_pause >= 0.08 - 0.0001 and _a_pause <= 0.15 + 0.0001, "pausa entre ráfagas lejanas en 0,08–0,15 s (%.3f s)" % _a_pause)
		_check(absf(st._pause_timer - _a_pause) < 0.03, "la pausa se aplica al terminar la ráfaga (timer %.3f s)" % st._pause_timer)
		return

	# Primera bala de la ráfaga siguiente.
	if _seen_shots > _a_burst_start_seen + _a_burst_shots:
		var next_frame: int = _a_shot_frames[_a_burst_start_seen + _a_burst_shots]
		var prev_frame: int = _a_shot_frames[_a_burst_start_seen + _a_burst_shots - 1]
		var gap := next_frame - prev_frame
		_check(gap >= 5 and gap <= 12, "entre ráfagas lejanas hay una pausa de %.2f s (%d frames)" % [float(gap) / 60.0, gap])
		_next_phase()
	elif _frame > _a_burst_end_frame + 40:
		_check(false, "no volvió a disparar después de la pausa lejana")
		_finish()


# --- Fase B: strafe 40 px / 1,25 s + pausa 0,25 s + cooldown 1,25 s --------

func _start_b() -> void:
	_reset(Vector2(200, 780), Vector2(350, 780), Vector2.LEFT, 62002, 0.0, 9999.0)
	_phase = 2
	_phase_start = _frame
	_b_stage = 0
	_b_start_frame = -1
	_b_end_frame = -1
	_b_cd_start_frame = -1


func _tick_b(_pl, st) -> void:
	match _b_stage:
		0:
			if st._strafe_left > 0.0:
				_b_stage = 1
				_b_start_frame = _frame
				_b_start_pos = st.global_position
			elif _frame > _phase_start + 30:
				_check(false, "el acechador no arrancó el strafe en banda")
				_finish()
		1:
			if st._strafe_left <= 0.0:
				_b_stage = 2
				_b_end_frame = _frame
				_b_end_pos = st.global_position
				var dur := _b_end_frame - _b_start_frame
				var moved := _b_end_pos.distance_to(_b_start_pos)
				_check(absf(float(dur) - 75.0) <= 2.0, "el strafe dura 1,25 s (%d frames)" % dur)
				_check(moved >= 38.0 and moved <= 42.0, "el strafe recorre 40 px (%.1f px)" % moved)
				_check(st._strafe_pause_left >= 0.24 and st._strafe_pause_left <= 0.2501, "al terminar el strafe arranca la pausa de 0,25 s (%.3f s)" % st._strafe_pause_left)
			elif _frame > _phase_start + 120:
				_check(false, "el strafe no terminó a tiempo")
				_finish()
		2:
			if st._strafe_pause_left <= 0.0:
				_b_stage = 3
				var pdur := _frame - _b_end_frame
				_check(absf(float(pdur) - 15.0) <= 2.0, "la pausa del strafe dura 0,25 s (%d frames)" % pdur)
				_check(st.global_position.distance_to(_b_end_pos) < 0.01, "durante la pausa queda quieto")
				_check(absf(st._strafe_cooldown_left - 1.25) < 0.02, "terminada la pausa arranca el cooldown de 1,25 s (%.3f s)" % st._strafe_cooldown_left)
				_b_cd_start_frame = _frame
			elif _frame > _phase_start + 160:
				_check(false, "la pausa del strafe no terminó a tiempo")
				_finish()
		3:
			if st._strafe_left > 0.0:
				_b_stage = 4
				var cdur := _frame - _b_cd_start_frame
				_check(absf(float(cdur) - 75.0) <= 3.0, "el cooldown del strafe dura 1,25 s (%d frames)" % cdur)
				_check(st.global_position.distance_to(_b_end_pos) < 0.01, "durante el cooldown queda quieto")
				_next_phase()
			elif _frame > _phase_start + 400:
				_check(false, "el strafe no volvió a arrancar tras el cooldown")
				_finish()


# --- Fase C: relocation tras la ráfaga --------------------------------------

func _start_c() -> void:
	_reset(Vector2(200, 200), Vector2(350, 200), Vector2.LEFT, 63003, 9999.0, 0.0)
	_world.stalker._relocate_chance = 1.0
	_phase = 3
	_phase_start = _frame
	_c_active = false
	_c_start_frame = -1
	_c_max_disp = 0.0
	_c_starts.clear()
	_c_count = 0


func _tick_c(pl, st) -> void:
	var timer: float = st._relocate_timer
	if not _c_active and timer > 0.0:
		_c_active = true
		_c_start_frame = _frame
		_c_start_pos = st.global_position
		_c_max_disp = 0.0
		_c_starts.append(_frame)
		_c_count += 1
		var dest: Vector2 = st._relocate_dest
		var chord := dest.distance_to(_c_start_pos)
		var to_me: Vector2 = _c_start_pos - pl.global_position
		var to_dest: Vector2 = dest - pl.global_position
		var ang := absf(rad_to_deg(to_me.angle_to(to_dest)))
		_check(chord >= 95.9, "relocation #%d: destino a >=96 px del origen (%.1f px)" % [_c_count, chord])
		_check(ang >= 64.9 and ang <= 135.1, "relocation #%d: nuevo ángulo entre 65° y 135° (%.1f°)" % [_c_count, ang])
		_check(timer >= 3.0 - 0.0001 and timer <= 4.0 + 0.0001, "relocation #%d: duración 3–4 s (%.2f s)" % [_c_count, timer])
		_check(absf(st._relocate_cooldown_left - 2.0) < 0.05, "relocation #%d: cooldown de 2 s al arrancar (%.3f s)" % [_c_count, st._relocate_cooldown_left])
		if _c_starts.size() >= 2:
			var gap: int = _c_starts[_c_starts.size() - 1] - _c_starts[_c_starts.size() - 2]
			_check(gap >= 118, "relocation respeta el cooldown de 2 s entre arranques (%d frames)" % gap)
	elif _c_active and timer <= 0.0:
		_c_active = false
		_c_max_disp = maxf(_c_max_disp, st.global_position.distance_to(_c_start_pos))
		var dur := _frame - _c_start_frame
		_check(dur <= 243, "relocation #%d termina dentro de los 4 s (%d frames)" % [_c_count, dur])
		_check(_c_max_disp >= 100.0, "relocation #%d desplaza al acechador (%.0f px)" % [_c_count, _c_max_disp])
	elif _c_active:
		_c_max_disp = maxf(_c_max_disp, st.global_position.distance_to(_c_start_pos))

	if _frame > _phase_start + 600:
		_check(_c_starts.size() >= 2, "se observaron varias reubicaciones para probar el cooldown (%d)" % _c_starts.size())
		_next_phase()


# --- Fase D: abandono por vida baja -----------------------------------------

func _start_d() -> void:
	_reset(Vector2(200, 800), Vector2(350, 800), Vector2.LEFT, 64004, 9999.0, 9999.0)
	_world.stalker.health = 25.0
	_phase = 4
	_phase_start = _frame
	_d_stage = 0
	_d_start_x = 350.0
	_d_prev_shots = 0
	_d_fired_while_fleeing = false
	_d_cross_frame = -1
	_d_shots_at_cross = 0
	_d_recover_x = 0.0


func _tick_d(pl, st) -> void:
	var new_shot: bool = st.shots_fired > _d_prev_shots
	_d_prev_shots = st.shots_fired
	var dist: float = st.global_position.distance_to(pl.global_position)
	match _d_stage:
		0:
			if st._abandoning:
				_d_stage = 1
				_d_stage_frame = _frame
			elif _frame > _phase_start + 10:
				_check(false, "con 25 % de vida no entró en abandono")
				_finish()
		1:
			if new_shot and dist <= 468.0 + 0.01:
				_d_fired_while_fleeing = true
			if _frame >= _d_stage_frame + 60:
				var moved: float = st.global_position.x - _d_start_x
				_check(moved > 80.0, "con vida <30 %% huye del jugador (%.0f px en 1 s)" % moved)
				_check(st.global_position.x > _d_start_x, "huye en dirección opuesta al jugador")
				_check(st._abandoning, "sigue en modo abandono mientras la vida es baja")
				_d_stage = 2
		2:
			if new_shot and dist <= 468.0 + 0.01:
				_d_fired_while_fleeing = true
			if dist > 480.0:
				_d_stage = 3
				_d_cross_frame = _frame
				_d_shots_at_cross = st.shots_fired
				_check(_d_fired_while_fleeing, "huyendo dispara mientras el jugador sigue a tiro (<=468 px)")
			elif _frame > _phase_start + 500:
				_check(false, "huyendo no llegó a alejarse más de 480 px")
				_finish()
		3:
			if _frame >= _d_cross_frame + 60:
				_check(st.shots_fired == _d_shots_at_cross, "fuera de range×1,3 (468 px) deja de disparar (dist %.0f px)" % dist)
				_check(dist > 468.0, "el jugador quedó fuera del alcance de respuesta (%.0f px)" % dist)
				st.health = 35.0
				_d_stage = 4
				_d_stage_frame = _frame
		4:
			if _frame >= _d_stage_frame + 3:
				_check(st._abandoning, "con 35 % de vida sigue huyendo (umbral 30 % + margen 10 %)")
				st.health = 45.0
				_d_stage = 5
				_d_stage_frame = _frame
		5:
			if _frame >= _d_stage_frame + 3:
				_check(not st._abandoning, "al superar 40 % de vida vuelve a pelear")
				_d_recover_x = st.global_position.x
				_d_stage = 6
				_d_stage_frame = _frame
		6:
			if _frame >= _d_stage_frame + 30:
				_check(st.global_position.x < _d_recover_x - 25.0, "recuperado vuelve a acercarse al jugador (%.0f px en 0,5 s)" % (_d_recover_x - st.global_position.x))
				_next_phase()


func _next_phase() -> void:
	match _phase:
		1:
			_start_b()
		2:
			_start_c()
		3:
			_start_d()
		4:
			_finish()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	if _failures == 0:
		print("AI MOVES OK")
	else:
		printerr("AI MOVES FALLÓ (%d fallos)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
