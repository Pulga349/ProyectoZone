extends CharacterBody2D
## Acechador bot del slice M1 (el "segundo jugador" de prueba).
## NPC armado: patrulla, investiga ruidos con posición imprecisa y, si te ve
## dentro de su cono con línea de vista libre, entra en combate y dispara.
##
## El manejo toma como referencia a los NPCs humanos de Zero Sievert
## (npc_preset.json + ai_profiles.json):
## - reflejos: retardo antes del primer disparo según distancia y ángulo, con
##   reflejo cercano (0,10–0,16 s pegado y de frente) y extra lejano (+0,30 s);
## - mira con retraso (lerp) + convergencia inicial (settle) + predicción de
##   movimiento (lead) + círculo de error que crece con cada disparo y con el
##   multiplicador de dispersión en movimiento;
## - ráfagas: sostenidas de cerca, por cantidad de balas de lejos, con pausas;
## - recarga (y retrocede si el jugador está encima);
## - reacción al ser herido: tarda un instante en reaccionar y va al lugar
##   desde donde le dispararon, con un límite de persecución desde su base;
## - strafe perpendicular con pausa y recarga de cooldown;
## - reubicación a un nuevo ángulo después de una ráfaga (relocation);
## - huida con vida baja (abandonment) disparando solo si el jugador sigue a
##   tiro;
## - giro limitado (rotating_angle) y barrido de mirada al patrullar.
## Todo se ajusta desde data/tuning.json -> "stalker".

const Perception = preload("res://scripts/shared/perception.gd")
const CurveMath = preload("res://scripts/shared/curve_math.gd")
const CharacterDraw = preload("res://scripts/game/character_draw.gd")
const DrawProxy = preload("res://scripts/game/draw_proxy.gd")

const WALL_MASK := 2
const ENTITY_MASK := 1
const RADIUS := 15.0
const RAY_COUNT := 24
const NOISE_RETARGET_COOLDOWN_S := 0.85
const NOISE_MERGE_PX := 160.0

signal noise_emitted(event: Dictionary)

var world = null
var player = null
var nav = null
var state := "patrol"  # patrol | investigate | chase
var facing := Vector2.RIGHT
var patrol_points: Array = []
var path_points := PackedVector2Array()

var health := 100.0
var max_health := 100.0
var dead := false

# Movimiento y percepción
var _walk_speed := 70.0
var _chase_speed := 115.0
var _vision_range := 300.0
var _vision_half_angle := 0.56
var _investigate_time := 4.0
var _lose_sight_time := 2.5
var _hearing_multiplier := 1.0
var _patrol_wait := 1.5
var _step_walk := 0.55
var _step_chase := 0.35
var _max_pursuit := 640.0

# Combate (referencia: Zero Sievert npc_preset / ai_profiles)
var _weapon: Dictionary = {}
var ammo_in_mag := 0
var shots_fired := 0
var reaction_delay_s := 0.0
var aim_radius_px := 16.0
var _aim_point := Vector2.ZERO

var _reaction_min := 0.33
var _reaction_far := 0.25
var _reaction_angle := 0.17
var _reaction_close_px := 80.0
var _aim_track_lerp := 0.07
var _aim_radius_min := 16.0
var _aim_radius_per_shot := 2.5
var _aim_radius_max := 32.0
var _aim_radius_decay := 20.0
var _hit_react_min := 0.25
var _hit_react_max := 0.40
var _preferred_min := 90.0
var _preferred_max := 220.0
var _strafe_enabled := true
var _strafe_cooldown := 1.25
var _strafe_distance := 40.0
var _strafe_seconds := 1.25
var _strafe_pause := 0.25
var _reload_retreat_px := 160.0
var _reload_retreat_speed := 95.0

# Perillas nuevas tomadas de ai_profiles.json (firing / strafe / relocation /
# abandonment / awareness) y npc_preset.json (rotating_angle, training).
var _training := "skilled"
var _rotating_angle := 7.0  # grados por frame a 60 Hz (skilled)
var _close_reflex_distance := 80.0
var _close_reflex_angle := deg_to_rad(60.0)
var _close_reflex_min := 0.10
var _close_reflex_max := 0.16
var _distant_reflex_start := 180.0
var _distant_reflex_span := 240.0
var _distant_reflex_extra := 0.30
var _settle_enabled := true
var _settle_min_distance := 96.0
var _settle_offset_px := 8.0
var _settle_min_s := 0.15
var _settle_max_s := 0.30
var _settle_expected_multiplier := 0.5
var _settle_expected_window := 1.5
var _lead_enabled := true
var _lead_min_fraction := 0.2
var _lead_max_fraction := 0.8
var _lead_smoothing_steps := 4
var _lead_max_px := 24.0
var _bullet_speed_px_s := 1400.0
var _lead_fraction := 0.44
var _walking_spread_multiplier := 1.5
var _relocate_enabled := true
var _relocate_chance := 0.6
var _relocate_cooldown := 2.0
var _relocate_distance_min := 96.0
var _relocate_angle_min := 65.0
var _relocate_angle_max := 135.0
var _relocate_move_min := 3.0
var _relocate_move_max := 4.0
var _relocate_stop := 24.0
var _abandon_enabled := true
var _abandon_health_ratio := 0.3
var _abandon_recovery_margin := 0.1
var _abandon_distance := 192.0
var _abandon_fight_range_ratio := 1.3
var _scan_min_s := 0.45
var _scan_max_s := 0.8
var _scan_hold_s := 0.45
var _scan_angle_deg := 110.0
var _rear_scan_every := 3
var _scan_turn_deg_s := 300.0

# Estado interno
var _home_pos := Vector2.ZERO
var _hit_flash := 0.0
var _patrol_index := 0
var _target_pos := Vector2.ZERO
var _last_position := Vector2.ZERO
var _last_seen_pos := Vector2.ZERO
var _state_timer := 0.0
var _step_timer := 0.0
var _path_index := 0
var _path_target := Vector2(INF, INF)
var _repath_timer := 0.0
var _stuck_timer := 0.0
var _sees_player := false
var _was_seeing := false
var _rng := RandomNumberGenerator.new()
var _vision_points := PackedVector2Array()
var _scan_angle := 0.0

var _seeing_time := 0.0
var _hit_react_timer := 0.0
var _fire_timer := 0.0
var _reloading := false
var _reload_timer := 0.0
var _in_burst := false
var _burst_timed := false
var _burst_time_left := 0.0
var _burst_rounds_left := 0
var _pause_timer := 0.0
var _pause_after_burst := 0.0
var _strafe_left := 0.0
var _strafe_cooldown_left := 0.0
var _strafe_pause_left := 0.0
var _strafe_dir := Vector2.ZERO
var _reload_retreating := false

# Estado de las mecánicas nuevas (ZS)
var _settle_full := Vector2.ZERO
var _settle_vec := Vector2.ZERO
var _settle_time := 0.0
var _settle_remaining := 0.0
var _settle_started := false
var _sight_lost_ago := 999.0
var _lead_smooth := Vector2.ZERO
var _lead_vec := Vector2.ZERO
var _relocate_timer := 0.0
var _relocate_cooldown_left := 0.0
var _relocate_dest := Vector2.ZERO
var _abandoning := false
var _flee_side := 1.0
var _idle_scan_active := false
var _scan_base := 0.0
var _scan_target := 0.0
var _scan_timer := 0.0
var _scan_hold_left := 0.0
var _scan_glancing := false
var _scan_count := 0
var _walk_phase := 0.0
var _moving_visual := false
var _visual_last_pos := Vector2.ZERO
var _ui_overlay: Node2D = null
var _noise_cooldown := 0.0
var _last_noise_source_pos := Vector2(INF, INF)


func _ready() -> void:
	add_to_group("stalker")
	collision_layer = 1
	collision_mask = WALL_MASK

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)

	_rng.randomize()
	_load_tuning()
	health = max_health
	_home_pos = global_position
	ammo_in_mag = _mag_size()
	aim_radius_px = _aim_radius_min
	_aim_point = global_position
	_last_position = global_position
	_visual_last_pos = global_position

	_ui_overlay = DrawProxy.new()
	_ui_overlay.z_as_relative = false
	_ui_overlay.z_index = 11
	_ui_overlay.drawer = _draw_ui_overlay
	add_child(_ui_overlay)
	if not patrol_points.is_empty():
		_target_pos = patrol_points[0]
		facing = (_target_pos - global_position).normalized() if _target_pos.distance_to(global_position) > 1.0 else Vector2.RIGHT


func _load_tuning() -> void:
	var s: Dictionary = GameData.tuning.get("stalker", {})
	_walk_speed = float(s.get("walk_speed", 70.0))
	_chase_speed = float(s.get("chase_speed", 115.0))
	_vision_range = float(s.get("vision_range_px", 300.0))
	_vision_half_angle = deg_to_rad(float(s.get("vision_half_angle_deg", 32.0)))
	_investigate_time = float(s.get("investigate_time_s", 4.0))
	_lose_sight_time = float(s.get("lose_sight_time_s", 2.5))
	max_health = float(s.get("max_health", 100.0))
	_hearing_multiplier = float(s.get("hearing_multiplier", 1.0))
	_patrol_wait = float(s.get("patrol_wait_s", 1.5))
	_step_walk = float(s.get("step_interval_walk_s", 0.55))
	_step_chase = float(s.get("step_interval_chase_s", 0.35))
	_max_pursuit = float(s.get("max_pursuit_distance_px", 640.0))

	_reaction_min = float(s.get("reaction_min_s", 0.33))
	_reaction_far = float(s.get("reaction_far_s", 0.25))
	_reaction_angle = float(s.get("reaction_angle_s", 0.17))
	_reaction_close_px = float(s.get("reaction_close_px", 80.0))
	_aim_track_lerp = float(s.get("aim_track_lerp", 0.07))
	_aim_radius_min = float(s.get("aim_radius_min_px", 16.0))
	_aim_radius_per_shot = float(s.get("aim_radius_per_shot_px", 2.5))
	_aim_radius_max = float(s.get("aim_radius_max_px", 32.0))
	_aim_radius_decay = float(s.get("aim_radius_decay_px_s", 20.0))
	_hit_react_min = float(s.get("hit_react_min_s", 0.25))
	_hit_react_max = float(s.get("hit_react_max_s", 0.40))
	_preferred_min = float(s.get("preferred_min_px", 90.0))
	_preferred_max = float(s.get("preferred_max_px", 220.0))
	_strafe_enabled = bool(s.get("strafe_enabled", true))
	_strafe_cooldown = float(s.get("strafe_cooldown_s", 1.25))
	_strafe_distance = float(s.get("strafe_distance_px", 40.0))
	_strafe_seconds = float(s.get("strafe_seconds", 1.25))
	_strafe_pause = float(s.get("strafe_pause_s", 0.25))
	_reload_retreat_px = float(s.get("reload_retreat_px", 160.0))
	_reload_retreat_speed = float(s.get("reload_retreat_speed", 95.0))
	_weapon = s.get("weapon", {})

	_training = str(s.get("training", "skilled")).to_lower()
	_rotating_angle = float(s.get("rotating_angle_deg_per_frame", 7.0))
	_close_reflex_distance = float(s.get("close_reflex_distance_px", 80.0))
	_close_reflex_angle = deg_to_rad(float(s.get("close_reflex_angle_deg", 60.0)))
	_close_reflex_min = float(s.get("close_reflex_min_s", 0.10))
	_close_reflex_max = float(s.get("close_reflex_max_s", 0.16))
	_distant_reflex_start = float(s.get("distant_reflex_start_px", 180.0))
	_distant_reflex_span = float(s.get("distant_reflex_span_px", 240.0))
	_distant_reflex_extra = float(s.get("distant_reflex_extra_s", 0.30))
	_settle_enabled = bool(s.get("settle_enabled", true))
	_settle_min_distance = float(s.get("settle_min_distance_px", 96.0))
	_settle_offset_px = float(s.get("settle_offset_px", _weapon.get("settle_offset_px", 8.0)))
	_settle_min_s = float(s.get("settle_min_s", 0.15))
	_settle_max_s = float(s.get("settle_max_s", 0.30))
	_settle_expected_multiplier = float(s.get("settle_expected_multiplier", 0.5))
	_settle_expected_window = float(s.get("settle_expected_window_s", 1.5))
	_lead_enabled = bool(s.get("lead_enabled", true))
	_lead_min_fraction = float(s.get("lead_min_fraction", 0.2))
	_lead_max_fraction = float(s.get("lead_max_fraction", 0.8))
	_lead_smoothing_steps = maxi(1, int(s.get("lead_smoothing_steps", 4)))
	_lead_max_px = float(s.get("lead_max_px", 24.0))
	_bullet_speed_px_s = float(s.get("bullet_speed_px_s", 1400.0))
	# El entrenamiento del NPC (training) fija la fracción de predicción entre
	# lead_min_fraction (rookie) y lead_max_fraction (master).
	var tiers := ["rookie", "intermediate", "skilled", "expert", "veteran", "master"]
	var tier_i := tiers.find(_training)
	if tier_i < 0:
		tier_i = 2
	_lead_fraction = lerpf(_lead_min_fraction, _lead_max_fraction, float(tier_i) / float(tiers.size() - 1))
	_walking_spread_multiplier = float(s.get("walking_spread_multiplier", 1.5))
	_relocate_enabled = bool(s.get("relocate_enabled", true))
	_relocate_chance = float(s.get("relocate_chance", 0.6))
	_relocate_cooldown = float(s.get("relocate_cooldown_s", 2.0))
	_relocate_distance_min = float(s.get("relocate_distance_min_px", 96.0))
	_relocate_angle_min = float(s.get("relocate_angle_min_deg", 65.0))
	_relocate_angle_max = float(s.get("relocate_angle_max_deg", 135.0))
	_relocate_move_min = float(s.get("relocate_move_min_s", 3.0))
	_relocate_move_max = float(s.get("relocate_move_max_s", 4.0))
	_relocate_stop = float(s.get("relocate_stop_px", 24.0))
	_abandon_enabled = bool(s.get("abandon_enabled", true))
	_abandon_health_ratio = float(s.get("abandon_health_ratio", 0.3))
	_abandon_recovery_margin = float(s.get("abandon_recovery_margin", 0.1))
	_abandon_distance = float(s.get("abandon_distance_px", 192.0))
	_abandon_fight_range_ratio = float(s.get("abandon_fight_range_ratio", 1.3))
	_scan_min_s = float(s.get("scan_min_s", 0.45))
	_scan_max_s = float(s.get("scan_max_s", 0.8))
	_scan_hold_s = float(s.get("scan_hold_s", 0.45))
	_scan_angle_deg = float(s.get("scan_angle_deg", 110.0))
	_rear_scan_every = maxi(1, int(s.get("rear_scan_every", 3)))
	_scan_turn_deg_s = float(s.get("scan_turn_deg_s", 300.0))


func _mag_size() -> int:
	return int(_weapon.get("magazine", 20))


func _weapon_rpm() -> float:
	return maxf(float(_weapon.get("rpm", 600.0)), 1.0)


func _weapon_range() -> float:
	return float(_weapon.get("range_px", 360.0))


func _physics_process(delta: float) -> void:
	if dead:
		return
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_hit_react_timer = maxf(0.0, _hit_react_timer - delta)
	_noise_cooldown = maxf(0.0, _noise_cooldown - delta)
	_sight_lost_ago += delta
	_update_abandon_state()
	if not _in_burst:
		aim_radius_px = maxf(_aim_radius_min, aim_radius_px - _aim_radius_decay * delta)

	var space := get_world_2d().direct_space_state
	_sees_player = _can_see_player(space)
	if _sees_player:
		if not _was_seeing:
			_on_sight_acquired()
		_was_seeing = true
		_seeing_time += delta
		_last_seen_pos = player.global_position
		_state_timer = _lose_sight_time
		if state != "chase":
			state = "chase"
	elif _was_seeing:
		_was_seeing = false
		_on_sight_lost()

	match state:
		"chase":
			_update_chase(delta)
		"investigate":
			_update_investigate(delta)
		_:
			_update_patrol(delta)

	var moved_visual := global_position.distance_to(_visual_last_pos)
	_visual_last_pos = global_position
	_moving_visual = moved_visual > 0.35
	if _moving_visual:
		_walk_phase = fmod(_walk_phase + delta * (11.5 if state == "chase" else 7.5), TAU)

	_update_noise(delta)
	_update_vision(space)
	if _ui_overlay != null:
		_ui_overlay.queue_redraw()
	queue_redraw()


# --- Combate -----------------------------------------------------------------

## Al ver al jugador por primera vez (o tras perderlo): arranca el retardo de
## reflejos y la mira nace corrida al costado (settle de Zero Sievert) para que
## el primer tiro no sea infalible. El desvío se guarda aparte de `_aim_point`
## y se cierra recién terminado el retardo de reflejos.
func _on_sight_acquired() -> void:
	_seeing_time = 0.0
	reaction_delay_s = _compute_reaction_delay()
	_settle_full = Vector2.ZERO
	_settle_vec = Vector2.ZERO
	_settle_time = 0.0
	_settle_remaining = 0.0
	_settle_started = false
	_lead_smooth = Vector2.ZERO
	_lead_vec = Vector2.ZERO
	if player != null:
		var to_p: Vector2 = player.global_position - global_position
		var dist := to_p.length()
		_aim_point = player.global_position
		if _settle_enabled and dist > _settle_min_distance and dist > 0.001:
			# Si ya venía cubriendo ese ángulo (te volvió a ver enseguida), el
			# desvío inicial se reduce (settle_expected_multiplier).
			var mult := _settle_expected_multiplier if _sight_lost_ago <= _settle_expected_window else 1.0
			var side := 1.0 if _rng.randf() < 0.5 else -1.0
			_settle_full = to_p.normalized().orthogonal() * side * _settle_offset_px * mult
			_settle_vec = _settle_full
			# El peor caso (reflejos lentos) tarda settle_max_s en asentar.
			var worst := clampf(reaction_delay_s / 0.7, 0.0, 1.0)
			_settle_time = lerpf(_settle_min_s, _settle_max_s, worst)
			_settle_remaining = _settle_time
	_reset_burst()
	if state != "chase":
		aim_radius_px = _aim_radius_min
		_hit_react_timer = 0.0


func _on_sight_lost() -> void:
	_sight_lost_ago = 0.0
	_reset_burst()
	_pause_timer = 0.0
	_strafe_left = 0.0
	_strafe_pause_left = 0.0
	_cancel_relocate()
	_settle_full = Vector2.ZERO
	_settle_vec = Vector2.ZERO
	_lead_smooth = Vector2.ZERO
	_lead_vec = Vector2.ZERO


## Retardo de reflejos (s): mínimo + extra por distancia + extra por ángulo.
## Equivale a los campos `reflexes_*` de npc_preset.json (60 pasos por segundo).
## Además, de firing de ai_profiles.json: reflejo cercano (<=80 px y <=60°:
## 0,10–0,16 s) y extra lejano que crece de 180 a 420 px (+0,30 s).
func _compute_reaction_delay() -> float:
	if player == null:
		return _reaction_min
	var to_p: Vector2 = player.global_position - global_position
	var dist := to_p.length()
	if dist <= _close_reflex_distance and dist > 0.001:
		if absf(facing.angle_to(to_p)) <= _close_reflex_angle:
			return _rng.randf_range(_close_reflex_min, _close_reflex_max)
	var dist_t := clampf((dist - _reaction_close_px) / maxf(_vision_range - _reaction_close_px, 1.0), 0.0, 1.0)
	var ang_t := 0.0
	if to_p.length() > 0.001:
		ang_t = clampf(absf(facing.angle_to(to_p)) / maxf(_vision_half_angle, 0.001), 0.0, 1.0)
	var delay := _reaction_min + _reaction_far * dist_t + _reaction_angle * ang_t
	if dist > _distant_reflex_start:
		delay += _distant_reflex_extra * clampf((dist - _distant_reflex_start) / maxf(_distant_reflex_span, 1.0), 0.0, 1.0)
	return delay


## Giro limitado (npc_preset: `rotating_angle`, 7°/frame para skilled): el
## acechador no da media vuelta instantánea; tarda ~0,43 s en girar 180°.
func _turn_facing_towards(target_dir: Vector2, delta: float) -> void:
	if target_dir.length() < 0.001:
		return
	var max_step := deg_to_rad(_rotating_angle) * 60.0 * delta
	var diff := angle_difference(facing.angle(), target_dir.angle())
	if absf(diff) <= max_step:
		facing = target_dir.normalized()
	else:
		facing = Vector2.from_angle(facing.angle() + signf(diff) * max_step)


## Predicción de movimiento (firing.lead): apunta adelantado según la velocidad
## observada del jugador, una fracción del tiempo de vuelo de la bala. La
## velocidad se suaviza en `lead_smoothing_steps` avistamientos y arranca en
## cero en cada nuevo avistamiento; el adelanto se limita a `lead_max_px`.
func _update_lead(dist: float, _delta: float) -> void:
	if not _lead_enabled or player == null:
		_lead_vec = Vector2.ZERO
		return
	var pvel := Vector2.ZERO
	if player is CharacterBody2D:
		pvel = player.velocity
	_lead_smooth = _lead_smooth.lerp(pvel, 1.0 / float(maxi(_lead_smoothing_steps, 1)))
	var flight := dist / maxf(_bullet_speed_px_s, 1.0)
	_lead_vec = _lead_smooth * _lead_fraction * flight
	if _lead_vec.length() > _lead_max_px:
		_lead_vec = _lead_vec.normalized() * _lead_max_px


## Convergencia de la mira (firing.settle): el desvío inicial se mantiene
## mientras corren los reflejos y después se cierra linealmente en
## `_settle_time` (0,15–0,30 s según reflejos).
func _update_settle(delta: float) -> void:
	if _settle_full == Vector2.ZERO:
		return
	if _seeing_time < reaction_delay_s:
		return
	if not _settle_started:
		_settle_started = true
		_settle_remaining = _settle_time
	_settle_remaining = maxf(0.0, _settle_remaining - delta)
	var f := _settle_remaining / maxf(_settle_time, 0.001)
	_settle_vec = _settle_full * f
	if _settle_remaining <= 0.0:
		_settle_vec = Vector2.ZERO
		_settle_full = Vector2.ZERO


## Radio efectivo del círculo de error: se agranda mientras el acechador se
## mueve y dispara (firing.walking_spread_multiplier).
func _effective_aim_radius() -> float:
	if velocity.length() > 8.0:
		return aim_radius_px * _walking_spread_multiplier
	return aim_radius_px


func _reset_burst() -> void:
	_in_burst = false
	_burst_time_left = 0.0
	_burst_rounds_left = 0


func _cancel_burst() -> void:
	_reset_burst()
	_pause_timer = 0.0


func _end_burst() -> void:
	_in_burst = false
	_burst_time_left = 0.0
	_burst_rounds_left = 0
	_pause_timer = _pause_after_burst
	_maybe_start_relocate()


func _cancel_relocate() -> void:
	_relocate_timer = 0.0


## Reubicación (relocation): después de una ráfaga, con cierta probabilidad,
## busca un nuevo ángulo alrededor del jugador (65–135°, al menos 96 px de
## recorrido) y se muda caminando hasta 3–4 s. En ZS es una táctica con peso
## (hunter: weight 10, cooldown 2 s); acá se aproxima con una probabilidad.
func _maybe_start_relocate() -> void:
	if not _relocate_enabled or _abandoning or _reloading or not _sees_player:
		return
	if _relocate_cooldown_left > 0.0 or _relocate_timer > 0.0 or player == null:
		return
	if _rng.randf() > _relocate_chance:
		return
	var to_me: Vector2 = global_position - player.global_position
	var dist := to_me.length()
	if dist < 48.0:
		return
	var dest := _relocate_candidate(to_me, 1.0)
	if dest.distance_to(global_position) < maxf(_relocate_stop * 2.0, 48.0):
		dest = _relocate_candidate(to_me, -1.0)
		if dest.distance_to(global_position) < maxf(_relocate_stop * 2.0, 48.0):
			return
	_relocate_dest = dest
	_relocate_timer = _rng.randf_range(_relocate_move_min, _relocate_move_max)
	_relocate_cooldown_left = _relocate_cooldown


func _relocate_candidate(to_me: Vector2, side: float) -> Vector2:
	var angle_deg := _rng.randf_range(_relocate_angle_min, _relocate_angle_max) * side
	var dest: Vector2 = player.global_position + to_me.rotated(deg_to_rad(angle_deg))
	var chord := dest.distance_to(global_position)
	if chord < _relocate_distance_min:
		# Aléjalo un poco más del jugador para garantizar el desplazamiento mínimo.
		var out_len := to_me.length() + (_relocate_distance_min - chord)
		dest = player.global_position + to_me.normalized() * out_len
	return _clamp_to_leash(dest)


func _update_relocate(delta: float, dir_to_player: Vector2) -> void:
	_relocate_timer -= delta
	if _relocate_timer <= 0.0 or global_position.distance_to(_relocate_dest) <= _relocate_stop:
		_cancel_relocate()
		velocity = Vector2.ZERO
		facing = dir_to_player
		return
	_move_towards(_relocate_dest, _chase_speed, delta)
	facing = dir_to_player


## Vida baja (abandonment): por debajo de `abandon_health_ratio` deja de atacar
## y huye del jugador; vuelve a pelear recién si supera el umbral + margen.
func _update_abandon_state() -> void:
	if not _abandon_enabled or max_health <= 0.0:
		_abandoning = false
		return
	var ratio := health / max_health
	if not _abandoning and ratio < _abandon_health_ratio:
		_abandoning = true
		_flee_side = 1.0 if _rng.randf() < 0.5 else -1.0
		_cancel_burst()
		_cancel_relocate()
		_strafe_left = 0.0
		_strafe_pause_left = 0.0
	elif _abandoning and ratio > _abandon_health_ratio + _abandon_recovery_margin:
		_abandoning = false


func _update_abandon_movement(delta: float, dir_to_player: Vector2) -> void:
	_flee_from(player.global_position, delta)
	facing = dir_to_player


## Corre en dirección opuesta a la amenaza en tramos de `abandon_distance_px`,
## siempre dentro del límite de persecución. Si el límite lo frena, rodea.
func _flee_from(threat_pos: Vector2, delta: float) -> void:
	var away := global_position - threat_pos
	if away.length() < 0.5:
		away = Vector2.from_angle(_rng.randf() * TAU)
	away = away.normalized()
	var dest := _clamp_to_leash(global_position + away * _abandon_distance)
	if dest.distance_to(global_position) < 24.0:
		var alt := _clamp_to_leash(global_position + away.orthogonal() * _flee_side * _abandon_distance)
		if alt.distance_to(global_position) > dest.distance_to(global_position):
			dest = alt
	_move_towards(dest, _chase_speed, delta)


func _update_chase(delta: float) -> void:
	_fire_timer = maxf(0.0, _fire_timer - delta)
	_strafe_cooldown_left = maxf(0.0, _strafe_cooldown_left - delta)
	_relocate_cooldown_left = maxf(0.0, _relocate_cooldown_left - delta)

	if _reloading:
		_cancel_relocate()
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()
		# Huyendo con vida baja sigue alejándose aunque esté recargando.
		if _abandoning and player != null and is_instance_valid(player):
			var to_p_rel: Vector2 = player.global_position - global_position
			if to_p_rel.length() > 0.5:
				_turn_facing_towards(to_p_rel.normalized(), delta)
			_flee_from(player.global_position, delta)
		else:
			_update_reload_movement()
		return

	if _sees_player:
		var to_player: Vector2 = player.global_position - global_position
		var dist: float = to_player.length()
		var dir_to_player: Vector2 = to_player / maxf(dist, 0.001)
		if dist > 0.5:
			_turn_facing_towards(dir_to_player, delta)
		# La mira persigue al jugador con retraso (lerp por frame a 60 Hz).
		var t := 1.0 - pow(1.0 - clampf(_aim_track_lerp, 0.001, 0.99), delta * 60.0)
		_aim_point = _aim_point.lerp(player.global_position, t)
		_update_lead(dist, delta)
		_update_settle(delta)
		if _abandoning:
			_cancel_relocate()
			_update_abandon_movement(delta, dir_to_player)
		elif _relocate_timer > 0.0:
			_update_relocate(delta, dir_to_player)
		else:
			_combat_movement(dist, delta)
		_update_combat_fire(dist, delta)
	else:
		# Sin vista: va al último lugar visto, con límite de persecución desde su base.
		_cancel_burst()
		_cancel_relocate()
		_strafe_left = 0.0
		_strafe_pause_left = 0.0
		_state_timer -= delta
		if _abandoning:
			# Huyendo con vida baja no vuelve a patrullar: sigue alejándose
			# hasta recuperarse por encima del umbral + margen.
			_state_timer = _lose_sight_time
			_flee_from(_last_seen_pos, delta)
			return
		var target := _clamped_pursuit_target()
		_move_towards(target, _chase_speed, delta)
		if _state_timer <= 0.0:
			state = "investigate"
			_target_pos = target
			_state_timer = _investigate_time


## Mantiene la distancia cómoda del arma, retrocede si te acercás demasiado y
## hace un strafe perpendicular corto (con pausa y cooldown, como ZS) cuando
## está en banda.
func _combat_movement(dist: float, delta: float) -> void:
	var keep_facing := facing
	var to_p: Vector2 = player.global_position - global_position
	var dir: Vector2 = to_p / maxf(dist, 0.001)

	if dist < _preferred_min:
		_strafe_left = 0.0
		_strafe_pause_left = 0.0
		path_points.clear()
		_path_target = Vector2(INF, INF)
		velocity = -dir * _chase_speed
		move_and_slide()
		facing = keep_facing
		return

	if dist > _preferred_max:
		_strafe_left = 0.0
		_strafe_pause_left = 0.0
		_move_towards(player.global_position, _chase_speed, delta)
		facing = keep_facing
		return

	path_points.clear()
	_path_target = Vector2(INF, INF)
	if _strafe_pause_left > 0.0:
		# Pausa en el lugar después de un strafe; recién ahí arranca el cooldown.
		_strafe_pause_left -= delta
		velocity = Vector2.ZERO
		if _strafe_pause_left <= 0.0:
			_strafe_pause_left = 0.0
			_strafe_cooldown_left = _strafe_cooldown
		facing = keep_facing
		return
	if _strafe_left > 0.0:
		_strafe_left -= delta
		velocity = _strafe_dir * (_strafe_distance / maxf(_strafe_seconds, 0.05))
		var before := global_position
		move_and_slide()
		if global_position.distance_to(before) < 0.2 or _strafe_left <= 0.0:
			_strafe_left = 0.0
			_strafe_pause_left = _strafe_pause
		facing = keep_facing
		return

	velocity = Vector2.ZERO
	if _strafe_enabled and _strafe_cooldown_left <= 0.0:
		_strafe_dir = dir.orthogonal() * (1.0 if _rng.randf() < 0.5 else -1.0)
		_strafe_left = _strafe_seconds
	facing = keep_facing


## Mientras recarga: si te tiene cerca y a la vista, se aleja en línea recta.
## La retirada arranca a `reload_retreat_px` y sigue hasta ganar un margen
## (histéresis), así no se queda temblando justo en el umbral.
func _update_reload_movement() -> void:
	velocity = Vector2.ZERO
	if player == null or not is_instance_valid(player):
		return
	if not _sees_player:
		_reload_retreating = false
		return
	var to_p: Vector2 = player.global_position - global_position
	var d := to_p.length()
	if d > 0.5:
		facing = to_p.normalized()
	if not _reload_retreating and d < _reload_retreat_px:
		_reload_retreating = true
	elif _reload_retreating and d >= _reload_retreat_px + 48.0:
		_reload_retreating = false
	if _reload_retreating:
		path_points.clear()
		_path_target = Vector2(INF, INF)
		velocity = -to_p.normalized() * _reload_retreat_speed
		move_and_slide()


## Ráfagas: de cerca (<= trigger_full_auto_px) sostiene el fuego por tiempo;
## de lejos, dispara una cantidad fija de balas y hace una pausa corta.
func _update_combat_fire(dist: float, delta: float) -> void:
	if _reloading or _hit_react_timer > 0.0:
		_cancel_burst()
		return
	# Huyendo con vida baja: solo responde si el jugador sigue a tiro
	# (weapon range × abandon_fight_range_ratio).
	if _abandoning and dist > _weapon_range() * _abandon_fight_range_ratio:
		_cancel_burst()
		return
	if _seeing_time < reaction_delay_s or dist > _weapon_range():
		_in_burst = false
		_burst_time_left = 0.0
		_burst_rounds_left = 0
		_pause_timer = 0.0
		return

	if _in_burst:
		if _burst_timed:
			_burst_time_left -= delta
		if _fire_timer <= 0.0:
			_fire_timer += 60.0 / _weapon_rpm()
			_stalker_shoot()
			if _reloading:
				return
			if _burst_timed:
				if _burst_time_left <= 0.0:
					_end_burst()
			else:
				_burst_rounds_left -= 1
				if _burst_rounds_left <= 0:
					_end_burst()
		elif _burst_timed and _burst_time_left <= 0.0:
			_end_burst()
		return

	_pause_timer = maxf(0.0, _pause_timer - delta)
	if _pause_timer > 0.0:
		return

	if dist > float(_weapon.get("trigger_full_auto_px", 200.0)):
		_in_burst = true
		_burst_timed = false
		var rmin := int(_weapon.get("trigger_rounds_min", 6))
		var rmax := int(_weapon.get("trigger_rounds_max", 10))
		_burst_rounds_left = _rng.randi_range(mini(rmin, rmax), maxi(rmin, rmax))
		_pause_after_burst = _rng.randf_range(float(_weapon.get("trigger_pause_min_s", 0.08)), float(_weapon.get("trigger_pause_max_s", 0.15)))
	else:
		_in_burst = true
		_burst_timed = true
		_burst_time_left = _rng.randf_range(float(_weapon.get("burst_min_s", 0.35)), float(_weapon.get("burst_max_s", 0.65)))
		_pause_after_burst = _rng.randf_range(float(_weapon.get("burst_pause_min_s", 0.45)), float(_weapon.get("burst_pause_max_s", 0.85)))
	_fire_timer = 0.0


func _stalker_shoot() -> void:
	if ammo_in_mag <= 0:
		_start_reload()
		return
	ammo_in_mag -= 1
	shots_fired += 1

	# Punto de impacto: hacia dónde apunta la mira (con retraso) + adelanto por
	# movimiento del jugador + desvío de convergencia + error aleatorio dentro
	# del círculo (uniforme en área), como el círculo blanco de Zero Sievert.
	var ang := _rng.randf() * TAU
	var off := Vector2.from_angle(ang) * sqrt(_rng.randf()) * _effective_aim_radius()
	var to_target := (_aim_point + _lead_vec + _settle_vec + off) - global_position
	var dir := to_target.normalized() if to_target.length() > 1.0 else facing

	var from := global_position
	var ray_end := from + dir * _weapon_range()
	var space := get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(from, ray_end, WALL_MASK | ENTITY_MASK)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	var end_pos := ray_end
	if not hit.is_empty():
		end_pos = hit.position
		var collider = hit.collider
		if collider != null and collider.has_method("take_damage"):
			var dmg := float(_weapon.get("damage", 8.0)) * CurveMath.damage_multiplier(_weapon, from.distance_to(end_pos))
			collider.take_damage(dmg, "el acechador")
	if world != null:
		world.add_tracer(from, end_pos, _tracer_color())

	# El retroceso agranda el círculo de error; se cierra solo al no disparar.
	aim_radius_px = minf(_aim_radius_max, aim_radius_px + _aim_radius_per_shot)
	_emit_noise(str(_weapon.get("noise_profile", "smg")), from)

	if ammo_in_mag <= 0:
		_start_reload()


func _tracer_color() -> Color:
	var c: Array = _weapon.get("tracer_color", [1.0, 0.45, 0.35])
	if c.size() < 3:
		return Color(1.0, 0.45, 0.35)
	return Color(float(c[0]), float(c[1]), float(c[2]))


func _start_reload() -> void:
	if _reloading:
		return
	if ammo_in_mag >= _mag_size():
		return
	_reloading = true
	_reload_timer = float(_weapon.get("reload_time_s", 1.8))
	_reload_retreating = false
	_cancel_burst()
	_cancel_relocate()


func _finish_reload() -> void:
	_reloading = false
	_reload_timer = 0.0
	_reload_retreating = false
	ammo_in_mag = _mag_size()


func _clamp_to_leash(point: Vector2) -> Vector2:
	var offset := point - _home_pos
	if offset.length() > _max_pursuit:
		return _home_pos + offset.normalized() * _max_pursuit
	return point


func _clamped_pursuit_target() -> Vector2:
	return _clamp_to_leash(_last_seen_pos)


# --- Movimiento y percepción ------------------------------------------------

func _update_patrol(delta: float) -> void:
	if patrol_points.is_empty():
		velocity = Vector2.ZERO
		_update_idle_scan(delta)
		return
	var target: Vector2 = patrol_points[_patrol_index]
	var to := target - global_position
	if to.length() < 10.0:
		velocity = Vector2.ZERO
		_update_idle_scan(delta)
		_state_timer += delta
		if _state_timer >= _patrol_wait:
			_state_timer = 0.0
			_patrol_index = (_patrol_index + 1) % patrol_points.size()
		return
	_idle_scan_active = false
	_move_towards(target, _walk_speed, delta)


func _update_investigate(delta: float) -> void:
	# Si velocity queda en cero, ya llegó (o al punto transitable más cercano).
	_move_towards(_target_pos, _walk_speed, delta)
	if velocity == Vector2.ZERO:
		_update_idle_scan(delta)
		_state_timer -= delta
		if _state_timer <= 0.0:
			reset_to_patrol()
	else:
		_idle_scan_active = false


## Barrido de mirada en reposo (awareness de ZS): cada `scan_min–scan_max` s
## mira a un costado dentro de `scan_angle_deg` durante `scan_hold_s` y cada
## `rear_scan_every` vistazos mira hacia atrás. Si te ve, salta a chase.
func _update_idle_scan(delta: float) -> void:
	if not _idle_scan_active:
		_idle_scan_active = true
		_scan_base = facing.angle()
		_scan_target = _scan_base
		_scan_timer = _rng.randf_range(_scan_min_s, maxf(_scan_max_s, _scan_min_s))
		_scan_hold_left = 0.0
		_scan_glancing = false
		_scan_count = 0
	var cur := facing.angle()
	var diff := angle_difference(cur, _scan_target)
	var max_step := deg_to_rad(_scan_turn_deg_s) * delta
	if absf(diff) > 0.002:
		facing = Vector2.from_angle(cur + clampf(diff, -max_step, max_step))
		return
	facing = Vector2.from_angle(_scan_target)
	if _scan_glancing:
		_scan_hold_left -= delta
		if _scan_hold_left <= 0.0:
			_scan_glancing = false
			_scan_target = _scan_base
			_scan_timer = _rng.randf_range(_scan_min_s, maxf(_scan_max_s, _scan_min_s))
	else:
		_scan_timer -= delta
		if _scan_timer <= 0.0:
			_scan_count += 1
			_scan_glancing = true
			_scan_hold_left = _scan_hold_s
			if _scan_count % _rear_scan_every == 0:
				_scan_target = _scan_base + PI
			else:
				var half := deg_to_rad(_scan_angle_deg) * 0.5
				var side := 1.0 if _rng.randf() < 0.5 else -1.0
				_scan_target = _scan_base + side * _rng.randf_range(half * 0.35, half)


func _move_towards(target: Vector2, speed: float, delta: float) -> void:
	if nav != null and nav.is_ready():
		_follow_path(target, speed, delta)
	else:
		_steer_direct(target, speed)


func _steer_direct(target: Vector2, speed: float) -> void:
	var to := target - global_position
	if to.length() < 4.0:
		velocity = Vector2.ZERO
		return
	velocity = to.normalized() * speed
	facing = velocity.normalized()
	move_and_slide()


## Sigue una ruta A* alrededor de las paredes. Recalcula cuando el objetivo se
## movió, cuando pasó el tiempo o cuando se quedó atascado.
func _follow_path(target: Vector2, speed: float, delta: float) -> void:
	_repath_timer -= delta
	if _repath_timer <= 0.0 or _path_target.distance_to(target) > 24.0 or path_points.is_empty():
		path_points = nav.find_path(global_position, target)
		_path_index = 0
		_path_target = target
		_repath_timer = 0.6 if state == "chase" else 1.2

	# Saltar los waypoints que ya quedaron atrás.
	while _path_index < path_points.size() and global_position.distance_to(path_points[_path_index]) < 12.0:
		_path_index += 1

	if _path_index >= path_points.size():
		var target_walkable: bool = (nav == null or not nav.is_ready() or bool(nav.is_world_point_walkable(target)))
		if target_walkable and global_position.distance_to(target) < 40.0:
			_steer_direct(target, speed)
		else:
			# Sin ruta útil o destino no transitable: frenar y reintentar más tarde.
			velocity = Vector2.ZERO
			_repath_timer = 0.5
		return

	var waypoint: Vector2 = path_points[_path_index]
	var to := waypoint - global_position
	if to.length() < 1.0:
		velocity = Vector2.ZERO
		return
	velocity = to.normalized() * speed
	facing = velocity.normalized()

	var before := global_position
	move_and_slide()

	# Detección de atasco: si no avanzó, forzar recálculo y saltar el waypoint.
	if global_position.distance_to(before) < 0.5:
		_stuck_timer += delta
		if _stuck_timer > 0.4:
			_stuck_timer = 0.0
			_repath_timer = 0.0
			_path_index += 1
	else:
		_stuck_timer = 0.0


func _can_see_player(space: PhysicsDirectSpaceState2D) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	if player.is_hidden:
		return false
	if not Perception.is_in_cone(global_position, facing, player.global_position, _vision_half_angle, _vision_range):
		return false
	return Perception.has_line_of_sight(space, global_position, player.global_position, WALL_MASK)


# --- Daño, muerte y ruido ---------------------------------------------------

func take_damage(amount: float, from_pos = null) -> void:
	if dead:
		return
	health = maxf(0.0, health - amount)
	_hit_flash = 0.12
	if health <= 0.0:
		_die()
		return
	_on_hit(from_pos)


## Reacción al ser herido (Zero Sievert: `hit_reaction`): si no te estaba
## viendo, tarda un instante en reaccionar y va hacia donde estabas.
func _on_hit(from_pos) -> void:
	if _sees_player and state == "chase":
		return
	_hit_react_timer = _rng.randf_range(_hit_react_min, _hit_react_max)
	if from_pos != null:
		_last_seen_pos = from_pos
	_state_timer = maxf(_state_timer, _lose_sight_time)
	if state != "chase":
		state = "chase"
		_cancel_burst()


func _die() -> void:
	dead = true
	health = 0.0
	velocity = Vector2.ZERO
	path_points.clear()
	_path_target = Vector2(INF, INF)
	queue_redraw()
	if _ui_overlay != null:
		_ui_overlay.queue_redraw()
	if world != null:
		world.on_stalker_died(self)


func respawn(at: Vector2) -> void:
	dead = false
	health = max_health
	global_position = at
	_home_pos = at
	velocity = Vector2.ZERO
	state = "patrol"
	_state_timer = 0.0
	_hit_flash = 0.0
	_hit_react_timer = 0.0
	_patrol_index = _nearest_patrol_index()
	path_points.clear()
	_path_index = 0
	_path_target = Vector2(INF, INF)
	_repath_timer = 0.0
	_stuck_timer = 0.0
	_noise_cooldown = 0.0
	_last_noise_source_pos = Vector2(INF, INF)
	_last_position = global_position
	ammo_in_mag = _mag_size()
	_reloading = false
	_reload_timer = 0.0
	_reload_retreating = false
	_fire_timer = 0.0
	_cancel_burst()
	_was_seeing = false
	_sees_player = false
	_seeing_time = 0.0
	reaction_delay_s = 0.0
	shots_fired = 0
	aim_radius_px = _aim_radius_min
	_aim_point = at
	_strafe_left = 0.0
	_strafe_cooldown_left = 0.0
	_strafe_pause_left = 0.0
	_relocate_timer = 0.0
	_relocate_cooldown_left = 0.0
	_settle_full = Vector2.ZERO
	_settle_vec = Vector2.ZERO
	_settle_time = 0.0
	_settle_remaining = 0.0
	_settle_started = false
	_sight_lost_ago = 999.0
	_lead_smooth = Vector2.ZERO
	_lead_vec = Vector2.ZERO
	_abandoning = false
	_idle_scan_active = false
	queue_redraw()


## Reacciona a un ruido: si le llega, investiga una posición estimada con error.
## En ráfagas desde el mismo lugar refresca el tiempo sin cambiar de ruta en cada bala.
func hear_noise(event: Dictionary) -> void:
	if event.get("source") == self:
		return
	if state == "chase":
		return
	var radius: float = float(event.get("radius_px", 0.0)) * _hearing_multiplier
	if not Perception.hears(global_position, event["pos"], radius):
		return
	var src_pos: Vector2 = event["pos"]
	if state == "investigate" and _noise_cooldown > 0.0 and src_pos.distance_to(_last_noise_source_pos) <= NOISE_MERGE_PX:
		_state_timer = _investigate_time
		return
	var max_error: float = float(GameData.tuning.get("sound", {}).get("max_error_ratio", 0.35))
	var est := Perception.estimate_sound(global_position, src_pos, radius, max_error, _rng)
	if nav != null and nav.is_ready():
		est = nav.nearest_walkable_point(est)
	_target_pos = est
	_last_seen_pos = est
	_last_noise_source_pos = src_pos
	_noise_cooldown = NOISE_RETARGET_COOLDOWN_S
	_repath_timer = 0.0
	_state_timer = _investigate_time
	state = "investigate"


func reset_to_patrol() -> void:
	state = "patrol"
	_state_timer = 0.0
	velocity = Vector2.ZERO
	_patrol_index = _nearest_patrol_index()
	path_points.clear()
	_path_index = 0
	_path_target = Vector2(INF, INF)
	_repath_timer = 0.0
	_stuck_timer = 0.0
	_noise_cooldown = 0.0
	_last_noise_source_pos = Vector2(INF, INF)
	_was_seeing = false
	_sees_player = false
	_seeing_time = 0.0
	_strafe_left = 0.0
	_strafe_pause_left = 0.0
	_cancel_relocate()
	_settle_full = Vector2.ZERO
	_settle_vec = Vector2.ZERO
	_settle_started = false
	_lead_smooth = Vector2.ZERO
	_lead_vec = Vector2.ZERO
	_abandoning = false
	_idle_scan_active = false
	_cancel_burst()
	if _reloading:
		_reloading = false
		_reload_timer = 0.0
		_reload_retreating = false


func _nearest_patrol_index() -> int:
	var best := 0
	var best_dist := INF
	for i in patrol_points.size():
		var d: float = global_position.distance_to(patrol_points[i])
		if d < best_dist:
			best_dist = d
			best = i
	return best


func _update_noise(delta: float) -> void:
	var moved := global_position.distance_to(_last_position)
	_last_position = global_position
	if moved < 0.5:
		_step_timer = minf(_step_timer, 0.1)
		return
	_step_timer -= delta
	if _step_timer <= 0.0:
		var profile := "run" if state == "chase" else "walk"
		_step_timer = _step_chase if state == "chase" else _step_walk
		_emit_noise(profile, global_position)


func _emit_noise(profile: String, at: Vector2) -> void:
	noise_emitted.emit({
		"profile": profile,
		"pos": at,
		"radius_px": GameData.noise_radius_px(profile),
		"source": self,
	})


func _update_vision(space: PhysicsDirectSpaceState2D) -> void:
	var pts := PackedVector2Array()
	if not bool(GameData.tuning.get("debug", {}).get("show_cones", true)):
		_vision_points = pts
		return
	var base_angle := facing.angle()
	for i in RAY_COUNT + 1:
		var t := float(i) / float(RAY_COUNT)
		var a := base_angle - _vision_half_angle + (2.0 * _vision_half_angle) * t
		var dir := Vector2.from_angle(a)
		var target := global_position + dir * _vision_range
		var query := PhysicsRayQueryParameters2D.create(global_position, target, WALL_MASK)
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			pts.append(target - global_position)
		else:
			pts.append(hit.position - global_position)
	_vision_points = pts


func _draw() -> void:
	if dead:
		return
	if _vision_points.size() >= 2:
		var cone_color := Color(0.6, 0.65, 0.75, 0.06)
		if state == "investigate":
			cone_color = Color(1.0, 0.7, 0.2, 0.10)
		elif state == "chase":
			cone_color = Color(1.0, 0.25, 0.2, 0.14)
		for i in _vision_points.size() - 1:
			draw_colored_polygon(PackedVector2Array([Vector2.ZERO, _vision_points[i], _vision_points[i + 1]]), cone_color)

	var body_color := Color(0.62, 0.36, 0.30)
	if state == "investigate":
		body_color = Color(0.85, 0.6, 0.25)
	elif state == "chase":
		body_color = Color(0.95, 0.25, 0.2)
	if _reloading:
		body_color = body_color.lerp(Color(0.45, 0.45, 0.5), 0.45)
	if _hit_flash > 0.0:
		body_color = Color(1.0, 0.95, 0.9)

	CharacterDraw.draw_character(self, {
		"facing": facing,
		"body_color": body_color,
		"vest_color": Color(0.24, 0.20, 0.20),
		"pack_color": Color(0.22, 0.19, 0.17),
		"head_color": Color(0.82, 0.70, 0.58),
		"helmet_color": body_color.darkened(0.40),
		"moving": _moving_visual,
		"walk_phase": _walk_phase,
		"weapon_length": 23.0,
		"weapon_width": 3.6,
	})


func _draw_ui_overlay(canvas: CanvasItem) -> void:
	if dead:
		return
	# Mira de debug: punto al que apunta (con retraso, adelanto y settle) y
	# círculo de error actual (con el multiplicador en movimiento).
	if state == "chase" and bool(GameData.tuning.get("debug", {}).get("show_stalker_aim", true)):
		var ap := (_aim_point + _lead_vec + _settle_vec) - global_position
		canvas.draw_arc(ap, _effective_aim_radius(), 0.0, TAU, 20, Color(1.0, 0.35, 0.30, 0.35), 1.2)
		canvas.draw_line(ap - Vector2(4, 0), ap + Vector2(4, 0), Color(1.0, 0.45, 0.35, 0.65), 1.2)
		canvas.draw_line(ap - Vector2(0, 4), ap + Vector2(0, 4), Color(1.0, 0.45, 0.35, 0.65), 1.2)

	# Barra de vida sobre la cabeza en vista 3/4 cuando está herido.
	if health < max_health:
		var w := 52.0
		var ratio := clampf(health / max_health, 0.0, 1.0)
		var bar_pos := Vector2(-w * 0.5, -RADIUS - 26.0)
		canvas.draw_rect(Rect2(bar_pos, Vector2(w, 4.0)), Color(0.08, 0.08, 0.08, 0.85))
		canvas.draw_rect(Rect2(bar_pos, Vector2(w * ratio, 4.0)), Color(0.90, 0.30, 0.25))
		# Munición restante del acechador (debug): barras finas debajo de la vida.
		var mag_n := maxi(_mag_size(), 1)
		var pip_w := (w - float(mag_n - 1) * 1.5) / float(mag_n)
		for i in mag_n:
			var px := bar_pos.x + float(i) * (pip_w + 1.5)
			var col := Color(0.95, 0.80, 0.35, 0.9) if i < ammo_in_mag else Color(0.25, 0.25, 0.25, 0.7)
			canvas.draw_rect(Rect2(Vector2(px, bar_pos.y + 6.0), Vector2(pip_w, 2.0)), col)
