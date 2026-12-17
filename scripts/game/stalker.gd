extends CharacterBody2D
## Acechador bot del slice M1 (el "segundo jugador" de prueba).
## Patrola, investiga ruidos con posición imprecisa y persigue si te ve
## dentro de su cono de visión con línea de vista libre.

const Perception = preload("res://scripts/shared/perception.gd")

const WALL_MASK := 2
const RADIUS := 15.0
const RAY_COUNT := 24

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

var _walk_speed := 70.0
var _chase_speed := 115.0
var _vision_range := 300.0
var _vision_half_angle := 0.56
var _investigate_time := 4.0
var _lose_sight_time := 2.5
var _attack_range := 48.0
var _attack_damage := 16.0
var _attack_cooldown := 1.0
var _attack_timer := 0.0
var _hit_flash := 0.0
var _hearing_multiplier := 1.0
var _patrol_wait := 1.5
var _step_walk := 0.55
var _step_chase := 0.35

var _patrol_index := 0
var _target_pos := Vector2.ZERO
var _last_position := Vector2.ZERO
var _state_timer := 0.0
var _step_timer := 0.0
var _path_index := 0
var _path_target := Vector2(INF, INF)
var _repath_timer := 0.0
var _stuck_timer := 0.0
var _sees_player := false
var _last_seen_pos := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _vision_points := PackedVector2Array()
var _scan_angle := 0.0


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
	_last_position = global_position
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
	_attack_range = float(s.get("attack_range_px", 48.0))
	_attack_damage = float(s.get("attack_damage", 16.0))
	_attack_cooldown = float(s.get("attack_cooldown_s", 1.0))
	_hearing_multiplier = float(s.get("hearing_multiplier", 1.0))
	_patrol_wait = float(s.get("patrol_wait_s", 1.5))
	_step_walk = float(s.get("step_interval_walk_s", 0.55))
	_step_chase = float(s.get("step_interval_chase_s", 0.35))


func _physics_process(delta: float) -> void:
	if dead:
		return
	_attack_timer = maxf(0.0, _attack_timer - delta)
	_hit_flash = maxf(0.0, _hit_flash - delta)

	var space := get_world_2d().direct_space_state
	_sees_player = _can_see_player(space)
	if _sees_player:
		_last_seen_pos = player.global_position
		_state_timer = _lose_sight_time
		if state != "chase":
			state = "chase"

	match state:
		"chase":
			_state_timer -= delta
			_move_towards(_last_seen_pos, _chase_speed, delta)
			_try_attack()
			# _try_attack() no cambia el estado: solo sigue si continúa en chase.
			if state == "chase" and _state_timer <= 0.0 and not _sees_player:
				state = "investigate"
				_target_pos = _last_seen_pos
				_state_timer = _investigate_time
		"investigate":
			# Si velocity queda en cero, ya llegó (o al punto transitable más cercano).
			_move_towards(_target_pos, _walk_speed, delta)
			if velocity == Vector2.ZERO:
				_scan_angle += delta * 1.6
				facing = Vector2.from_angle(_scan_angle)
				_state_timer -= delta
				if _state_timer <= 0.0:
					reset_to_patrol()
		_:
			_update_patrol(delta)

	_update_noise(delta)
	_update_vision(space)
	queue_redraw()


func _update_patrol(delta: float) -> void:
	if patrol_points.is_empty():
		velocity = Vector2.ZERO
		return
	var target: Vector2 = patrol_points[_patrol_index]
	var to := target - global_position
	if to.length() < 10.0:
		velocity = Vector2.ZERO
		_scan_angle += delta * 1.1
		facing = Vector2.from_angle(_scan_angle)
		_state_timer += delta
		if _state_timer >= _patrol_wait:
			_state_timer = 0.0
			_patrol_index = (_patrol_index + 1) % patrol_points.size()
		return
	_move_towards(target, _walk_speed, delta)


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
		if global_position.distance_to(target) < 40.0:
			_steer_direct(target, speed)
		else:
			# Sin ruta útil (objetivo inalcanzable): esperar y reintentar más tarde.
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


func _try_attack() -> void:
	if player == null or world == null or dead:
		return
	if _attack_timer > 0.0:
		return
	if global_position.distance_to(player.global_position) > _attack_range:
		return
	_attack_timer = _attack_cooldown
	player.take_damage(_attack_damage, "el acechador")


func take_damage(amount: float) -> void:
	if dead:
		return
	health = maxf(0.0, health - amount)
	_hit_flash = 0.12
	if health <= 0.0:
		_die()


func _die() -> void:
	dead = true
	health = 0.0
	velocity = Vector2.ZERO
	path_points.clear()
	queue_redraw()
	if world != null:
		world.on_stalker_died()


func respawn(at: Vector2) -> void:
	dead = false
	health = max_health
	global_position = at
	velocity = Vector2.ZERO
	state = "patrol"
	_state_timer = 0.0
	_attack_timer = 0.0
	_hit_flash = 0.0
	_patrol_index = _nearest_patrol_index()
	path_points.clear()
	_path_index = 0
	_path_target = Vector2(INF, INF)
	_repath_timer = 0.0
	_stuck_timer = 0.0
	_last_position = global_position
	queue_redraw()


## Reacciona a un ruido: si le llega, investiga una posición estimada con error.
func hear_noise(event: Dictionary) -> void:
	if event.get("source") == self:
		return
	if state == "chase":
		return
	var radius: float = float(event.get("radius_px", 0.0)) * _hearing_multiplier
	if not Perception.hears(global_position, event["pos"], radius):
		return
	var max_error: float = float(GameData.tuning.get("sound", {}).get("max_error_ratio", 0.35))
	var est := Perception.estimate_sound(global_position, event["pos"], radius, max_error, _rng)
	_target_pos = est
	_last_seen_pos = est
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
		noise_emitted.emit({
			"profile": profile,
			"pos": global_position,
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
	if _hit_flash > 0.0:
		body_color = Color(1.0, 0.95, 0.9)
	draw_circle(Vector2.ZERO, RADIUS, body_color)
	draw_line(Vector2.ZERO, facing * 24.0, Color(0.1, 0.08, 0.08), 4.0)

	# Barra de vida sobre el cuerpo cuando está herido.
	if health < max_health:
		var w := 36.0
		var ratio := clampf(health / max_health, 0.0, 1.0)
		var bar_pos := Vector2(-w * 0.5, -RADIUS - 16.0)
		draw_rect(Rect2(bar_pos, Vector2(w, 4.0)), Color(0.08, 0.08, 0.08, 0.85))
		draw_rect(Rect2(bar_pos, Vector2(w * ratio, 4.0)), Color(0.90, 0.30, 0.25))
