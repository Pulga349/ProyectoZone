extends CharacterBody2D
## Jugador local del slice M1.
## Movimiento, postura, vida, linterna, cono de visión, tres armas con retroceso
## (pistola / subfusil / fusil), recarga, curación y emisión de ruido.

const Perception = preload("res://scripts/shared/perception.gd")
const CurveMath = preload("res://scripts/shared/curve_math.gd")
const CharacterDraw = preload("res://scripts/game/character_draw.gd")
const DrawProxy = preload("res://scripts/game/draw_proxy.gd")

const WALL_MASK := 2
const ENTITY_MASK := 1
const PLAYER_RADIUS := 14.0
const RAY_COUNT := 30
const BACK_RAY_COUNT := 24
## Referencia en px para convertir el retroceso (en px de pantalla) en desvío
## angular: el desvío es el mismo apuntando hacia cualquier lado y a cualquier
## distancia del cursor (ver 17.3).
const AIM_REF_PX := 600.0

signal noise_emitted(event: Dictionary)

var world = null

var aim_dir := Vector2.RIGHT
## Distancia del cursor al personaje (px). La mira libre se dibuja en el cursor
## (corrida por el retroceso) y el pateo se escala con `recoil_by_distance`.
var aim_distance_px := 300.0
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
var _vision_self_radius := 56.0
var _vision_points := PackedVector2Array()
## Polígono completo de visibilidad (cono + círculo cercano) en coordenadas de mundo.
var _visibility_polygon := PackedVector2Array()
var _camera: Camera2D = null

var _fire_timer := 0.0
var _reload_timer := 0.0
var _reloading := false
var _trigger_buffer := 0.0
var _mouse_held := false
var _mouse_motion_px := 0.0
var _spread_deg := 0.0
var _recoil_vec := Vector2.ZERO
var _shake := Vector2.ZERO
var _muzzle_timer := 0.0
var _hit_timer := 0.0
var _walk_phase := 0.0
var _aim_overlay: Node2D = null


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

	_aim_overlay = DrawProxy.new()
	_aim_overlay.z_as_relative = false
	_aim_overlay.z_index = 12
	_aim_overlay.drawer = _draw_aim_overlay
	add_child(_aim_overlay)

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
	var fog: Dictionary = GameData.tuning.get("fog", {})
	_vision_self_radius = float(fog.get("self_radius_m", 1.75)) * GameData.px_per_meter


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
	if velocity.length() > 5.0:
		var phase_speed := 13.0 if stance == "run" else (6.0 if stance == "crouch" else 9.0)
		_walk_phase = fmod(_walk_phase + delta * phase_speed, TAU)
	if _aim_overlay != null:
		_aim_overlay.queue_redraw()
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
	# La mira sigue al cursor por todo el mapa (como un mouse). El cursor se
	# limita al sector para que la mira no se pierda si el ratón sale de la ventana.
	var m := get_global_mouse_position()
	if world != null:
		m.x = clampf(m.x, 0.0, world.sector_size.x)
		m.y = clampf(m.y, 0.0, world.sector_size.y)
	var d := m.distance_to(global_position)
	if d > 4.0:
		aim_dir = (m - global_position) / d
		aim_distance_px = d


## Coloca el cursor de apuntado en un punto del mundo (tests y usos locales).
func aim_at_world(pos: Vector2) -> void:
	var d := pos.distance_to(global_position)
	if d > 0.001:
		aim_dir = (pos - global_position) / d
		aim_distance_px = d


## Dirección del disparo con retroceso: cursor + `_recoil_vec`, usando la
## referencia de 600 px para que el desvío angular no dependa de la distancia.
func aim_recoil_direction() -> Vector2:
	var v := aim_dir * AIM_REF_PX + _recoil_vec
	if v.length_squared() <= 0.0001:
		return aim_dir.normalized() if aim_dir.length_squared() > 0.0001 else Vector2.RIGHT
	return v.normalized()


## Posición en el mundo de la mira: sigue al cursor por todo el mapa y el
## retroceso la corre respecto del cursor (se compensa moviendo el ratón).
func aim_point_world() -> Vector2:
	var p := global_position + aim_recoil_direction() * aim_distance_px
	if world != null:
		p.x = clampf(p.x, 0.0, world.sector_size.x)
		p.y = clampf(p.y, 0.0, world.sector_size.y)
	return p


## Dirección real de la mira: del jugador al punto de mira. La usan los disparos,
## el personaje y el cañón, así la subida se ve y se compensa bajando el ratón.
func aim_direction() -> Vector2:
	var to_point := aim_point_world() - global_position
	if to_point.length_squared() > 0.0001:
		return to_point.normalized()
	return aim_recoil_direction()


func _update_weapon(delta: float) -> void:
	# Sin clampear a 0: el tiempo sobrante del frame se arrastra al próximo tiro
	# para que las cadencias altas (600–760 rpm a 60 fps) sean exactas.
	_fire_timer -= delta
	_muzzle_timer = maxf(0.0, _muzzle_timer - delta)
	_hit_timer = maxf(0.0, _hit_timer - delta)

	# Mover el ratón ayuda a asentar el arma (Zero Sievert:
	# `recover_from_mouse_movement` + `mouse_dis_max`). Sin mover el ratón,
	# recupera solo con `recoil_recovery_px_s`.
	var motion_px := _mouse_motion_px
	_mouse_motion_px = 0.0
	var motion_ratio := clampf(motion_px / maxf(float(_weapon.get("mouse_dis_max", 50.0)), 1.0), 0.0, 1.0)
	var recover_mult := 1.0 + motion_ratio * float(_weapon.get("recover_from_mouse_movement", 0.0))
	_recoil_vec = _recoil_vec.move_toward(Vector2.ZERO, float(_weapon.get("recoil_recovery_px_s", 80.0)) * recover_mult * delta)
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
			var overshoot := clampf(_fire_timer, -delta, 0.0)
			_fire()
			# Cadencia exacta en automático: el sobrante de tiempo del frame se
			# descuenta del próximo intervalo (si no, 600 rpm a 60 fps serían
			# 7 frames por tiro = 514 rpm).
			if str(_weapon.get("fire_mode", "semi")) == "auto":
				_fire_timer = maxf(0.0, _fire_timer + overshoot)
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

	# Feedback del arma: el pateo se escala según a qué distancia está la mira
	# (curva `recoil_by_distance`, de Zero Sievert).
	var recoil_mult := CurveMath.recoil_multiplier(_weapon, aim_distance_px)
	_recoil_vec += Vector2(
		randf_range(-1.0, 1.0) * float(_weapon.get("recoil_side_px", 3.0)),
		-float(_weapon.get("recoil_kick_px", 8.0))
	) * recoil_mult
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
			# Caída de daño por distancia (curva `falloff`, de Zero Sievert).
			collider.take_damage(damage_at_distance(from.distance_to(end_pos)), from)
			_hit_timer = 0.18
	if world != null:
		world.add_tracer(from, end_pos, color)


## Daño que hace el arma actual (o `weapon_id`) a una distancia dada.
func damage_at_distance(distance_px: float, weapon_id: String = "") -> float:
	var w: Dictionary = _weapon if weapon_id.is_empty() else GameData.weapon(weapon_id)
	return float(w.get("damage", 10.0)) * CurveMath.damage_multiplier(w, distance_px)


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
	var space := get_world_2d().direct_space_state
	var poly := Perception.visibility_polygon(
		space, global_position, aim_dir, _vision_half_angle, _vision_range,
		_vision_self_radius, RAY_COUNT, BACK_RAY_COUNT, WALL_MASK
	)
	_visibility_polygon = poly
	# Los primeros RAY_COUNT + 1 vértices son el abanico del cono (dibujo de debug).
	var cone := PackedVector2Array()
	var cone_count := mini(RAY_COUNT + 1, poly.size())
	for i in cone_count:
		cone.append(poly[i] - global_position)
	_vision_points = cone


## Polígono de visibilidad actual en coordenadas de mundo (para la niebla de guerra).
func visibility_polygon_world() -> PackedVector2Array:
	return _visibility_polygon


## Botones del ratón van por _input (antes que la UI): un clic sostenido
## siempre llega al arma, aunque el cursor esté sobre un texto del HUD.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_held = event.pressed
		if event.pressed:
			_trigger_buffer = 0.14
	elif event is InputEventMouseMotion:
		_mouse_motion_px += event.relative.length()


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
	# Cono de visión aproximado (abanico de rayos contra paredes), solo en debug.
	if _vision_points.size() >= 2 and bool(GameData.tuning.get("debug", {}).get("show_cones", true)):
		var cone_color := Color(1.0, 0.95, 0.55, 0.10)
		for i in _vision_points.size() - 1:
			draw_colored_polygon(PackedVector2Array([Vector2.ZERO, _vision_points[i], _vision_points[i + 1]]), cone_color)

	# Personaje en perspectiva 3/4 (origen en los pies para Y-sort exacto).
	var shot_dir := aim_direction()
	var w_len := 16.0
	var w_width := 3.0
	match current_weapon_id():
		"smg":
			w_len = 21.0
			w_width = 3.6
		"rifle":
			w_len = 27.0
			w_width = 4.0

	CharacterDraw.draw_character(self, {
		"facing": shot_dir,
		"body_color": Color(0.86, 0.72, 0.28),
		"vest_color": Color(0.32, 0.37, 0.28),
		"pack_color": Color(0.28, 0.33, 0.25),
		"head_color": Color(0.88, 0.76, 0.62),
		"helmet_color": Color(0.30, 0.35, 0.27),
		"alpha": 0.58 if is_hidden else 1.0,
		"crouched": stance == "crouch",
		"moving": velocity.length() > 5.0,
		"walk_phase": _walk_phase,
		"weapon_length": w_len,
		"weapon_width": w_width,
	})

	# Fogonazo alineado con el cañón en vista 3/4.
	if _muzzle_timer > 0.0:
		var mt := clampf(_muzzle_timer / 0.06, 0.0, 1.0)
		var drop := 4.5 if stance == "crouch" else 0.0
		var muzzle_origin := Vector2(0.0, -7.0 + drop) + shot_dir.orthogonal() * 3.5 + shot_dir * (4.0 + w_len)
		draw_circle(muzzle_origin, 5.0, Color(1.0, 0.85, 0.45, mt))


func _draw_aim_overlay(canvas: CanvasItem) -> void:
	var shot_dir := aim_direction()
	# La mira vive en el cursor (coordenadas del mundo, relativas al jugador):
	# puede estar en cualquier punto del mapa, no a una distancia fija.
	var reticle_local := aim_point_world() - global_position
	var reticle_dist := reticle_local.length()
	# Línea tenue del jugador a la mira real: con retroceso se despega del cursor.
	canvas.draw_line(shot_dir * minf(28.0, reticle_dist), reticle_local, Color(1.0, 0.95, 0.75, 0.16), 1.0)

	if flashlight_on:
		canvas.draw_line(shot_dir * 16.0, shot_dir * 150.0, Color(1.0, 1.0, 0.9, 0.35), 2.0)
	var gap := 5.0 + _effective_spread_deg() * 3.0
	var cross_col := _reticle_color(reticle_dist)
	canvas.draw_line(reticle_local + Vector2(gap, 0), reticle_local + Vector2(gap + 7, 0), cross_col, 1.5)
	canvas.draw_line(reticle_local - Vector2(gap, 0), reticle_local - Vector2(gap + 7, 0), cross_col, 1.5)
	canvas.draw_line(reticle_local + Vector2(0, gap), reticle_local + Vector2(0, gap + 7), cross_col, 1.5)
	canvas.draw_line(reticle_local - Vector2(0, gap), reticle_local - Vector2(0, gap + 7), cross_col, 1.5)

	# Marcador de impacto
	if _hit_timer > 0.0:
		var ht := clampf(_hit_timer / 0.18, 0.0, 1.0)
		var hcol := Color(1, 1, 1, ht)
		canvas.draw_line(reticle_local + Vector2(-5, -5), reticle_local + Vector2(5, 5), hcol, 2.0)
		canvas.draw_line(reticle_local + Vector2(-5, 5), reticle_local + Vector2(5, -5), hcol, 2.0)


## Color de la mira (como el "Crosshair color" de Zero Sievert): blanca dentro
## del alcance útil, ámbar en la caída de daño, roja pasada la caída máxima y
## roja sobre un enemigo vivo.
func _reticle_color(reticle_dist: float) -> Color:
	if _reticle_over_hostile():
		return Color(1.0, 0.34, 0.30, 0.95)
	var range_px := float(_weapon.get("range_px", 0.0))
	if range_px > 0.0 and reticle_dist >= range_px:
		return Color(1.0, 0.34, 0.30, 0.95)
	if CurveMath.damage_multiplier(_weapon, reticle_dist) < 0.99:
		return Color(1.0, 0.72, 0.32, 0.95)
	return Color(0.95, 0.95, 0.90, 0.9)


func _reticle_over_hostile() -> bool:
	if world == null:
		return false
	var p := aim_point_world()
	var fog_active: bool = world.is_fog_active()
	var visible_poly := _visibility_polygon.size() >= 3
	for st in world.stalkers:
		if st == null or st.dead:
			continue
		if st.global_position.distance_to(p) > 18.0:
			continue
		# Con la niebla activa solo se tiñe si el enemigo está dentro de la visión
		# (si no, la mira delataría enemigos ocultos).
		if not fog_active or (visible_poly and Geometry2D.is_point_in_polygon(st.global_position, _visibility_polygon)):
			return true
	return false
