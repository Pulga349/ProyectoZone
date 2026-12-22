extends Node
## Pruebas unitarias de las mecánicas de tiro replicadas de Zero Sievert:
## reflejo cercano/lejano, settle (convergencia inicial), lead (predicción),
## dispersión en movimiento, giro limitado y barrido de mirada en reposo.
## Uso:  godot --headless --fixed-fps 60 --path . res://tests/ai_tactics_test.tscn --quit-after 600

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


func _reset_stalker(player_pos: Vector2, bot_pos: Vector2, facing: Vector2, seed_value: int) -> void:
	var pl = _world.player
	var st = _world.stalker
	st.set_physics_process(false)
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
	st._rng.seed = seed_value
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
	st._settle_time = 0.0
	st._settle_remaining = 0.0
	st._settle_started = false
	st._sight_lost_ago = 999.0
	st._lead_smooth = Vector2.ZERO
	st._lead_vec = Vector2.ZERO
	st._abandoning = false
	st._idle_scan_active = false
	st._hit_react_min = 0.25
	st._hit_react_max = 0.40
	st.aim_radius_px = st._aim_radius_min
	st._aim_point = player_pos
	st._last_seen_pos = player_pos


func _physics_process(_delta: float) -> void:
	if _finished:
		return
	_frame += 1
	if _frame < 3:
		return
	_run_tests()
	_finish()


func _run_tests() -> void:
	var pl = _world.player
	var st = _world.stalker

	# --- Reflejo cercano (<= 80 px y <= 60°): 0,10–0,16 s -------------------
	_reset_stalker(Vector2(300, 780), Vector2(350, 780), Vector2.LEFT, 100)
	var close_delay: float = st._compute_reaction_delay()
	_check(close_delay >= 0.10 - 0.0001 and close_delay <= 0.16 + 0.0001, "reflejo cercano de frente (50 px) = %.3f s en [0,10; 0,16]" % close_delay)
	# De espaldas a 50 px no aplica el reflejo cercano: vuelve a la fórmula base.
	_reset_stalker(Vector2(400, 780), Vector2(350, 780), Vector2.LEFT, 100)
	var back_delay: float = st._compute_reaction_delay()
	_check(back_delay > 0.45, "de espaldas a 50 px no aplica reflejo cercano (%.3f s)" % back_delay)

	# --- Reflejo lejano: +0,30 s entre 180 y 420 px -------------------------
	_reset_stalker(Vector2(50, 780), Vector2(350, 780), Vector2.LEFT, 100)
	var far_delay: float = st._compute_reaction_delay()
	_check(absf(far_delay - 0.73) < 0.01, "reflejo lejano a 300 px = %.3f s (0,33 + 0,25 + 0,30 × 120/240)" % far_delay)

	# --- Settle: desvío de 8 px perpendicular que no decae durante los ------
	# reflejos y se cierra linealmente en 0,15–0,30 s.
	_reset_stalker(Vector2(200, 200), Vector2(350, 200), Vector2.LEFT, 200)
	st._on_sight_acquired()
	var full: Vector2 = st._settle_full
	var to_p: Vector2 = (pl.global_position - st.global_position).normalized()
	_check(absf(full.length() - 8.0) < 0.01, "settle nace con desvío de 8 px (%.2f)" % full.length())
	_check(absf(full.dot(to_p)) < 0.01, "el desvío del settle es perpendicular a la línea de tiro")
	_check(st._settle_vec.is_equal_approx(full), "el desvío del settle se aplica desde el primer momento")
	var rdelay: float = st.reaction_delay_s
	st._seeing_time = rdelay - 0.02
	st._update_settle(1.0 / 60.0)
	_check(st._settle_vec.is_equal_approx(full), "el settle no decae mientras corren los reflejos")
	st._seeing_time = rdelay
	st._update_settle(1.0 / 60.0)
	_check(st._settle_vec.length() < full.length() - 0.1 and st._settle_vec.length() > 0.0, "al terminar los reflejos el settle empieza a cerrarse (%.2f px)" % st._settle_vec.length())
	var settle_time: float = st._settle_time
	var elapsed := 1.0 / 60.0
	while st._settle_full != Vector2.ZERO and elapsed < 1.0:
		st._update_settle(1.0 / 60.0)
		elapsed += 1.0 / 60.0
	_check(settle_time >= 0.15 - 0.0001 and settle_time <= 0.30 + 0.0001, "duración del settle en [0,15; 0,30] s (%.3f s)" % settle_time)
	_check(st._settle_vec == Vector2.ZERO and st._settle_full == Vector2.ZERO, "el settle cierra la mira por completo")
	_check(absf(elapsed - settle_time) < 0.04, "el settle tarda lo calculado (%.3f s medido vs %.3f s)" % [elapsed, settle_time])

	# A <= 96 px no hay settle.
	_reset_stalker(Vector2(300, 200), Vector2(350, 200), Vector2.LEFT, 201)
	st._on_sight_acquired()
	_check(st._settle_full == Vector2.ZERO and st._settle_vec == Vector2.ZERO, "a 50 px no hay desvío inicial de settle")

	# --- Lead: predicción suavizada y acotada -------------------------------
	_reset_stalker(Vector2(200, 200), Vector2(350, 200), Vector2.LEFT, 300)
	st._on_sight_acquired()
	_check(absf(st._lead_fraction - 0.44) < 0.001, "training skilled fija lead_fraction = 0,44 (%.3f)" % st._lead_fraction)
	pl.velocity = Vector2(100, 0)
	st._update_lead(150.0, 1.0 / 60.0)
	var first_lead: float = st._lead_vec.x
	var steady_lead: float = 100.0 * 0.44 * (150.0 / 1400.0)
	_check(absf(st._lead_smooth.x - 25.0) < 0.01, "el lead suaviza la velocidad en 4 pasos (primero: 25 px/s)")
	_check(first_lead > 0.5 and first_lead < steady_lead * 0.5, "el lead arranca suave desde cero (%.2f px)" % first_lead)
	for i in 40:
		st._update_lead(150.0, 1.0 / 60.0)
	_check(absf(st._lead_vec.x - steady_lead) < 0.05 and absf(st._lead_vec.y) < 0.001, "lead = velocidad × 0,44 × distancia/1400 (%.2f px)" % st._lead_vec.x)
	pl.velocity = Vector2(0, 500)
	for i in 60:
		st._update_lead(350.0, 1.0 / 60.0)
	_check(absf(st._lead_vec.length() - 24.0) < 0.1, "el lead se limita a 24 px (%.2f)" % st._lead_vec.length())
	_check(st._lead_vec.y > 23.9, "el lead apunta en la dirección del movimiento del jugador")
	st._lead_enabled = false
	st._update_lead(150.0, 1.0 / 60.0)
	_check(st._lead_vec == Vector2.ZERO, "con lead desactivado no hay predicción")
	st._lead_enabled = true
	pl.velocity = Vector2.ZERO

	# --- Dispersión en movimiento (walking_spread_multiplier) ---------------
	st.velocity = Vector2.ZERO
	st.aim_radius_px = 16.0
	_check(absf(st._effective_aim_radius() - 16.0) < 0.001, "quieto el radio efectivo es el normal (16 px)")
	st.velocity = Vector2(32, 0)
	_check(absf(st._effective_aim_radius() - 24.0) < 0.001, "en movimiento el radio efectivo se multiplica ×1,5 (24 px)")
	st.velocity = Vector2.ZERO
	st.aim_radius_px = 24.0
	st.velocity = Vector2(0, 100)
	_check(absf(st._effective_aim_radius() - 36.0) < 0.001, "walking spread escala cualquier radio (24 → 36 px)")
	st.velocity = Vector2.ZERO

	# --- Giro limitado (rotating_angle = 7°/frame a 60 Hz) ------------------
	_reset_stalker(Vector2(200, 200), Vector2(350, 200), Vector2.RIGHT, 400)
	st._turn_facing_towards(Vector2.LEFT, 1.0 / 60.0)
	_check(absf(absf(rad_to_deg(st.facing.angle())) - 7.0) < 0.01, "el acechador gira como máximo 7° por frame (%.2f°)" % absf(rad_to_deg(st.facing.angle())))
	st._turn_facing_towards(Vector2.LEFT, 1.0 / 30.0)
	_check(absf(absf(rad_to_deg(st.facing.angle())) - 21.0) < 0.01, "el giro escala con delta (14° a 30 Hz; total %.2f°)" % absf(rad_to_deg(st.facing.angle())))
	for i in 30:
		st._turn_facing_towards(Vector2.LEFT, 1.0 / 60.0)
	_check(st.facing.dot(Vector2.LEFT) > 0.999, "tras ~0,43 s completa el giro de 180°")

	# --- Barrido de mirada en reposo (awareness) ----------------------------
	_reset_stalker(Vector2(200, 200), Vector2(350, 200), Vector2.RIGHT, 500)
	st._idle_scan_active = true
	st._scan_base = 0.0
	st._scan_target = deg_to_rad(55.0)
	st._scan_glancing = false
	st._scan_timer = 0.5
	st._scan_hold_left = 0.0
	st.facing = Vector2.RIGHT
	st._update_idle_scan(1.0 / 60.0)
	_check(absf(rad_to_deg(st.facing.angle()) - 5.0) < 0.01, "el barrido gira a 300°/s (5° por frame)")
	st.facing = Vector2.from_angle(st._scan_target)
	st._scan_glancing = true
	st._scan_hold_left = 0.45
	st._scan_timer = 0.0
	for i in 26:
		st._update_idle_scan(1.0 / 60.0)
	_check(st._scan_glancing, "el vistazo se sostiene 0,45 s (a 0,43 s sigue mirando)")
	for i in 2:
		st._update_idle_scan(1.0 / 60.0)
	_check(not st._scan_glancing and absf(angle_difference(st._scan_target, st._scan_base)) < 0.001, "terminado el hold vuelve a la mirada base")
	# El tercer vistazo mira hacia atrás (rear_scan_every = 3).
	st._scan_count = 2
	st._scan_glancing = false
	st._scan_timer = 0.001
	st._scan_target = st._scan_base
	st.facing = Vector2.from_angle(st._scan_base)
	st._update_idle_scan(0.01)
	_check(st._scan_count == 3 and absf(angle_difference(st._scan_target, st._scan_base + PI)) < 0.01, "cada 3 vistazos mira hacia atrás (180°)")


func _finish() -> void:
	_finished = true
	if _failures == 0:
		print("AI TACTICS OK")
	else:
		printerr("AI TACTICS FALLÓ (%d fallos)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
