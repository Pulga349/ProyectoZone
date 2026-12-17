extends CharacterBody2D
## Jugador local del slice M1.
## Movimiento, postura, vida, linterna, cono de visión, tres armas con retroceso
## (pistola / subfusil / fusil), recarga, curación y emisión de ruido.

const Perception = preload("res://scripts/shared/perception.gd")

const WALL_MASK := 2
const ENTITY_MASK := 1
const PLAYER_RADIUS := 14.0
const RAY_COUNT := 30
const AIM_REF_PX := 600.0

signal noise_emitted(event: Dictionary)

var world = null

var aim_dir := Vector2.RIGHT
var stance := "walk"
var flashlight_on := false
var is_hidden := false
var inventory: Array[String] = []

var health := 100.0
var max_health := 100.0

var weapon_ids: Array[String] = ["pistol", "smg", "rifle"]
var weapon_index := 0
var ammo_in_mag: Dictionary = {}
var reserve_ammo: Dictionary = {}

var _weapon: Dictionary = {}
var _crouch_speed := 60.0
var _walk_speed := 120.0
var _run_speed := 200.0
var _vision_range := 352.0
var _vision_half_angle := 0.66
var _step_intervals: Dictionary = {}
var _step_timer := 0.0
var _interact_range := 56.0
var _heal_amount := 35.0
var _vision_points := PackedVector2Array()
var _camera: Camera2D = null

var _fire_timer := 0.0
var _reload_timer := 0.0
var _reloading := false
var _trigger_buffer := 0.0
var _mouse_held := false
var _spread_deg := 0.0
var _recoil_vec := Vector2.ZERO
var _shake := Vector2.ZERO
var _muzzle_timer := 0.0
var _hit_timer := 0.0


func _ready() -> void:
	add_to_group("player")
	collision_layer = 1
	collision_mask = WALL_MASK

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = PLAYER_RADIUS
	shape.shape = circle
	add_child(shape)

	_camera = Camera2D.new()
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 8.0
	add_child(_camera)
	if world != null:
		_camera.limit_left = 0
		_camera.limit_top = 0
		_camera.limit_right = int(world.sector_size.x)
		_camera.limit_bottom = int(world.sector_size.y)
	_camera.make_current()

	_load_tuning()
	_init_weapons()


func _load_tuning() -> void:
	var p: Dictionary = GameData.tuning.get("player", {})
	_crouch_speed = float(p.get("crouch_speed", 60.0))
	_walk_speed = float(p.get("walk_speed", 120.0))
	_run_speed = float(p.get("run_speed", 200.0))
	_vision_range = float(p.get("vision_range_m", 11.0)) * GameData.px_per_meter
	_vision_half_angle = deg_to_rad(float(p.get("vision_half_angle_deg", 38.0)))
	_step_intervals = p.get("step_interval_s", {"crouch": 0.75, "walk": 0.5, "run": 0.32})
	_interact_range = float(p.get("interact_range_px", 56.0))
	max_health = float(p.get("max_health", 100.0))
	health = max_health
	_heal_amount = float(p.get("heal_amount", 35.0))


func _init_weapons() -> void:
	for wid in weapon_ids:
		var w: Dictionary = GameData.weapon(wid)
		ammo_in_mag[wid] = int(w.get("magazine", 10))
		reserve_ammo[wid] = int(w.get("reserve", 30))
	weapon_index = 0
	_weapon = GameData.weapon(current_weapon_id())


func _physics_process(delta: float) -> void:
	var input_vec := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		input_vec.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		input_vec.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		input_vec.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		input_vec.y += 1.0
	if input_vec.length_squared() > 0.0:
		input_vec = input_vec.normalized()

	var wants_crouch := Input.is_physical_key_pressed(KEY_CTRL)
	var wants_run := Input.is_physical_key_pressed(KEY_SHIFT)
	if wants_crouch:
		stance = "crouch"
	elif wants_run:
		stance = "run"
	else:
		stance = "walk"

	velocity = input_vec * _speed_for_stance()
	move_and_slide()

	is_hidden = stance == "crouch" and world != null and world.is_in_bush(global_position)

	_update_aim()
	_update_weapon(delta)
	_update_noise(delta, input_vec)
	_update_vision()
	queue_redraw()


func _speed_for_stance() -> float:
	match stance:
		"crouch":
			return _crouch_speed
		"run":
			return _run_speed
		_:
			return _walk_speed


func _update_aim() -> void:
	var m := get_global_mouse_position()
	if m.distance_to(global_position) > 4.0:
		aim_dir = (m - global_position).normalized()


## Dirección real de la mira: el ratón más el retroceso acumulado.
## La mira dibujada y los disparos usan esta dirección, así la subida se ve
## y se puede compensar bajando el ratón.
func aim_direction() -> Vector2:
	return (aim_dir * AIM_REF_PX + _recoil_vec).normalized()


func _update_weapon(delta: float) -> void:
	_fire_timer = maxf(0.0, _fire_timer - delta)
	_muzzle_timer = maxf(0.0, _muzzle_timer - delta)
	_hit_timer = maxf(0.0, _hit_timer - delta)

	_recoil_vec = _recoil_vec.move_toward(Vector2.ZERO, float(_weapon.get("recoil_recovery_px_s", 80.0)) * delta)
	_spread_deg = maxf(0.0, _spread_deg - float(_weapon.get("spread_recovery_deg_s", 10.0)) * delta)
	_shake = _shake.move_toward(Vector2.ZERO, 45.0 * delta)
	if _camera != null:
		_camera.offset = _shake

	if _reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()
		_trigger_buffer = 0.0
		return

	# Ventana corta de buffer: un clic apenas antes de que termine el cooldown
	# no se pierde, pero spamear no dispara más rápido que la cadencia.
	_trigger_buffer = maxf(0.0, _trigger_buffer - delta)

	var wants_fire := false
	if str(_weapon.get("fire_mode", "semi")) == "auto":
		wants_fire = _mouse_held
	else:
		wants_fire = _trigger_buffer > 0.0

	if wants_fire and _fire_timer <= 0.0:
		_trigger_buffer = 0.0
		if current_mag() > 0:
			_fire()
		else:
			_start_reload()


func _fire() -> void:
	var wid := current_weapon_id()
	_fire_timer = 60.0 / maxf(float(_weapon.get("rpm", 300.0)), 1.0)
	ammo_in_mag[wid] = current_mag() - 1

	var spread := deg_to_rad(_effective_spread_deg())
	var base_dir := aim_direction()
	var damage := float(_weapon.get("damage", 10.0))
	var max_range := float(_weapon.get("range_px", 500.0))
	var color := _tracer_color()
	for i in int(_weapon.get("pellets", 1)):
		var dir := base_dir.rotated(randf_range(-spread, spread))
		_trace_shot(dir, damage, max_range, color)

	# Feedback del arma
	_recoil_vec += Vector2(
		randf_range(-1.0, 1.0) * float(_weapon.get("recoil_side_px", 3.0)),
		-float(_weapon.get("recoil_kick_px", 8.0))
	)
	_recoil_vec = _recoil_vec.limit_length(float(_weapon.get("recoil_max_px", 40.0)))
	_spread_deg = minf(
		_spread_deg + float(_weapon.get("spread_per_shot_deg", 1.0)),
		float(_weapon.get("spread_max_deg", 6.0))
	)
	var shake := float(_weapon.get("camera_shake_px", 2.0))
	_shake += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake
	_muzzle_timer = 0.06
	_emit_noise(str(_weapon.get("noise_profile", "pistol")), global_position)

	if current_mag() == 0:
		_start_reload()


func _trace_shot(dir: Vector2, damage: float, max_range: float, color: Color) -> void:
	var from := global_position
	var to := from + dir * max_range
	var space := get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(from, to, WALL_MASK | ENTITY_MASK)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	var end_pos := to
	if not hit.is_empty():
		end_pos = hit.position
		var collider = hit.collider
		if collider != null and collider.has_method("take_damage"):
			collider.take_damage(damage)
			_hit_timer = 0.18
	if world != null:
		world.add_tracer(from, end_pos, color)


func _effective_spread_deg() -> float:
	var base := float(_weapon.get("spread_base_deg", 0.5))
	var mult := float(_weapon.get("move_spread_multiplier", 1.8))
	var moving := velocity.length() > 5.0
	return _spread_deg + base * (mult if moving else 1.0)


func _tracer_color() -> Color:
	var c: Array = _weapon.get("tracer_color", [1.0, 0.92, 0.55])
	if c.size() < 3:
		return Color(1.0, 0.92, 0.55)
	return Color(float(c[0]), float(c[1]), float(c[2]))


func current_weapon_id() -> String:
	return weapon_ids[weapon_index]


func current_weapon_name() -> String:
	return str(_weapon.get("name", current_weapon_id()))


func current_mag() -> int:
	return int(ammo_in_mag.get(current_weapon_id(), 0))


func current_reserve() -> int:
	return int(reserve_ammo.get(current_weapon_id(), 0))


func is_reloading() -> bool:
	return _reloading


func _start_reload() -> void:
	if _reloading:
		return
	var wid := current_weapon_id()
	if int(reserve_ammo.get(wid, 0)) <= 0:
		return
	if current_mag() >= int(_weapon.get("magazine", 10)):
		return
	_reloading = true
	_reload_timer = float(_weapon.get("reload_time_s", 1.5))


func _finish_reload() -> void:
	_reloading = false
	_reload_timer = 0.0
	var wid := current_weapon_id()
	var mag := int(_weapon.get("magazine", 10))
	var need := mag - current_mag()
	var take := mini(need, int(reserve_ammo.get(wid, 0)))
	ammo_in_mag[wid] = current_mag() + take
	reserve_ammo[wid] = int(reserve_ammo.get(wid, 0)) - take


func _switch_weapon(index: int) -> void:
	if index < 0 or index >= weapon_ids.size() or index == weapon_index:
		return
	weapon_index = index
	_weapon = GameData.weapon(current_weapon_id())
	_reloading = false
	_reload_timer = 0.0
	_fire_timer = 0.15
	_spread_deg = 0.0
	_recoil_vec = Vector2.ZERO


func take_damage(amount: float, cause: String = "daño") -> void:
	if health <= 0.0:
		return
	health = maxf(0.0, health - amount)
	_shake += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 3.5
	if world != null:
		world.on_player_hurt()
	if health <= 0.0 and world != null:
		world.on_player_died(cause)


func _try_heal() -> void:
	if health >= max_health:
		if world != null:
			world.log_event("Ya tenés la vida completa.")
		return
	var idx := inventory.find("vendaje")
	if idx == -1:
		if world != null:
			world.log_event("No tenés vendajes.")
		return
	inventory.remove_at(idx)
	health = minf(max_health, health + _heal_amount)
	if world != null:
		world.log_event("Usaste un vendaje (+%d de vida)." % int(_heal_amount))


func _update_noise(delta: float, input_vec: Vector2) -> void:
	if input_vec == Vector2.ZERO:
		return
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = float(_step_intervals.get(stance, 0.5))
		_emit_noise(stance, global_position)


func _emit_noise(profile: String, at: Vector2) -> void:
	noise_emitted.emit({
		"profile": profile,
		"pos": at,
		"radius_px": GameData.noise_radius_px(profile),
		"source": self,
	})


func _update_vision() -> void:
	var pts := PackedVector2Array()
	if not bool(GameData.tuning.get("debug", {}).get("show_cones", true)):
		_vision_points = pts
		return
	var space := get_world_2d().direct_space_state
	var base_angle := aim_dir.angle()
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


## Botones del ratón van por _input (antes que la UI): un clic sostenido
## siempre llega al arma, aunque el cursor esté sobre un texto del HUD.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_held = event.pressed
		if event.pressed:
			_trigger_buffer = 0.14


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_F:
				flashlight_on = not flashlight_on
			KEY_E:
				_try_interact()
			KEY_H:
				_try_heal()
			KEY_R:
				_start_reload()
			KEY_1:
				_switch_weapon(0)
			KEY_2:
				_switch_weapon(1)
			KEY_3:
				_switch_weapon(2)


func _try_interact() -> void:
	if world != null:
		world.try_interact(self)


func _draw() -> void:
	# Cono de visión aproximado (abanico de rayos contra paredes).
	if _vision_points.size() >= 2:
		var cone_color := Color(1.0, 0.95, 0.55, 0.10)
		for i in _vision_points.size() - 1:
			draw_colored_polygon(PackedVector2Array([Vector2.ZERO, _vision_points[i], _vision_points[i + 1]]), cone_color)

	# Cuerpo
	var body_color := Color(0.95, 0.80, 0.25)
	if is_hidden:
		body_color = Color(0.55, 0.62, 0.45, 0.6)
	var shot_dir := aim_direction()
	# Mira dinámica: sigue la dirección real del arma (ratón + retroceso) y la
	# apertura sigue al bloom (más dispersión = más abierta).
	var aim_local := shot_dir * 180.0
	draw_circle(Vector2.ZERO, PLAYER_RADIUS, body_color)
	draw_line(Vector2.ZERO, shot_dir * 26.0, Color(0.1, 0.1, 0.1), 4.0)
	# Línea tenue de dirección real: con retroceso se despega del cursor.
	draw_line(shot_dir * 28.0, aim_local, Color(1.0, 0.95, 0.75, 0.16), 1.0)

	if flashlight_on:
		draw_line(shot_dir * 16.0, shot_dir * 150.0, Color(1.0, 1.0, 0.9, 0.35), 2.0)
	var gap := 5.0 + _effective_spread_deg() * 3.0
	var cross_col := Color(0.95, 0.95, 0.90, 0.9)
	draw_line(aim_local + Vector2(gap, 0), aim_local + Vector2(gap + 7, 0), cross_col, 1.5)
	draw_line(aim_local - Vector2(gap, 0), aim_local - Vector2(gap + 7, 0), cross_col, 1.5)
	draw_line(aim_local + Vector2(0, gap), aim_local + Vector2(0, gap + 7), cross_col, 1.5)
	draw_line(aim_local - Vector2(0, gap), aim_local - Vector2(0, gap + 7), cross_col, 1.5)

	# Marcador de impacto
	if _hit_timer > 0.0:
		var ht := clampf(_hit_timer / 0.18, 0.0, 1.0)
		var hcol := Color(1, 1, 1, ht)
		draw_line(aim_local + Vector2(-5, -5), aim_local + Vector2(5, 5), hcol, 2.0)
		draw_line(aim_local + Vector2(-5, 5), aim_local + Vector2(5, -5), hcol, 2.0)

	# Fogonazo
	if _muzzle_timer > 0.0:
		var mt := clampf(_muzzle_timer / 0.06, 0.0, 1.0)
		draw_circle(shot_dir * 24.0, 5.0, Color(1.0, 0.85, 0.45, mt))
