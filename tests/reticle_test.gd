extends Node
## Prueba de la mirilla libre (estilo Zero Sievert): la mira sigue al cursor
## por todo el mapa (no a una distancia fija del jugador), el retroceso la
## corre respecto del cursor, los disparos van del jugador a la mira y la mira
## cambia de color según el alcance y si está sobre un enemigo visible.
## Uso:  godot --headless --fixed-fps 60 --path . res://tests/reticle_test.tscn --quit-after 300

const WORLD_SCENE := preload("res://scenes/world/sector_test.tscn")

var _world = null
var _frame := 0
var _failures := 0
var _finished := false
var _hp_before := 0.0
var _reticle_before_mouse := Vector2.ZERO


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


func _mouse_move_to_world(world_pos: Vector2) -> void:
	var vp := get_viewport()
	# get_global_mouse_position() invierte el canvas transform sobre la posición
	# del ratón en el viewport; el evento se da en coordenadas de ventana.
	var viewport_pos: Vector2 = vp.get_canvas_transform() * world_pos
	var ev := InputEventMouseMotion.new()
	ev.position = vp.get_screen_transform() * viewport_pos
	ev.global_position = ev.position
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
			pl.velocity = Vector2.ZERO
			st.global_position = Vector2(1500, 100)
			st.state = "patrol"
			st.patrol_points = []
			st.health = st.max_health
			pl._switch_weapon(2)  # fusil (alcance 720 px)
			pl._fire_timer = 0.0
			pl._recoil_vec = Vector2.ZERO
			pl._spread_deg = 0.0
		4:
			_test_free_reticle(pl)
		5:
			# Disparo hacia la mira: el acechador está a 600 px por el pasillo (y=780).
			st.global_position = Vector2(800, 780)
			st.velocity = Vector2.ZERO
			st.state = "patrol"
			st.patrol_points = []
			st.health = st.max_health
			pl._recoil_vec = Vector2.ZERO
			pl._spread_deg = 0.0
			pl._fire_timer = 0.0
		6:
			# Un frame después de moverlo: el cuerpo ya está en el espacio físico.
			pl.aim_at_world(Vector2(800, 780))
			_hp_before = st.health
			pl._fire()
		7:
			_check(st.health < _hp_before, "el disparo va del jugador a la mira libre (impacta a 600 px)")
			_test_recoil_offsets_reticle(pl)
		8:
			# La mira sobre un enemigo visible se tiñe (sin delatar enemigos tras la niebla).
			pl.global_position = Vector2(600, 450)
			pl.velocity = Vector2.ZERO
			st.global_position = Vector2(760, 450)
			st.velocity = Vector2.ZERO
			st.state = "patrol"
			st.patrol_points = []
			st.health = st.max_health
			pl._switch_weapon(2)
			pl._recoil_vec = Vector2.ZERO
			pl._spread_deg = 0.0
			pl.aim_at_world(Vector2(760, 450))
			pl._update_vision()
			_test_reticle_colors(pl, st)
			# Ratón: mover el cursor de pantalla mueve la mira por el mapa.
			_reticle_before_mouse = pl.aim_point_world()
			_mouse_move_to_world(Vector2(960, 220))
		10:
			_check(pl.aim_point_world().distance_to(_reticle_before_mouse) > 20.0, "mover el ratón mueve la mira por el mapa (%.0f → %.0f px de distancia)" % [_reticle_before_mouse.distance_to(pl.global_position), pl.aim_point_world().distance_to(pl.global_position)])
			pl._update_aim()
			_check(pl.aim_point_world().distance_to(pl.get_global_mouse_position()) < 1.0, "sin retroceso la mira coincide con el cursor del ratón")
			_check(pl.aim_point_world().distance_to(Vector2(960, 220)) < 2.0, "la mira llega al punto del mapa apuntado por el cursor (%.0f, %.0f)" % [pl.aim_point_world().x, pl.aim_point_world().y])
			_finish()


func _test_free_reticle(pl) -> void:
	pl._recoil_vec = Vector2.ZERO
	# Cualquier punto del mapa, no solo un círculo de 180 px alrededor del jugador.
	var far_point := Vector2(1500, 120)
	pl.aim_at_world(far_point)
	_check(pl.aim_point_world().is_equal_approx(far_point), "la mira puede estar en cualquier punto del mapa (a %.0f px del jugador)" % far_point.distance_to(pl.global_position))
	_check(pl.aim_direction().is_equal_approx((far_point - pl.global_position).normalized()), "la dirección de disparo apunta del jugador a la mira")
	var near_point: Vector2 = pl.global_position + Vector2(0, -120)
	pl.aim_at_world(near_point)
	_check(pl.aim_point_world().is_equal_approx(near_point), "la mira también puede quedar cerca (120 px)")
	# Fuera del mapa: se limita al borde del sector.
	pl.aim_at_world(Vector2(-500, -500))
	var clamped: Vector2 = pl.aim_point_world()
	_check(clamped.x >= 0.0 and clamped.y >= 0.0 and clamped.x <= _world.sector_size.x and clamped.y <= _world.sector_size.y, "la mira se limita al borde del mapa (%.0f, %.0f)" % [clamped.x, clamped.y])
	# Sin retroceso, la mira coincide con el cursor (posición relativa al jugador).
	pl.aim_at_world(pl.global_position + Vector2(250, 40))
	_check(pl.aim_point_world().is_equal_approx(pl.global_position + pl.aim_dir * pl.aim_distance_px), "sin retroceso la mira coincide con el cursor")


func _test_recoil_offsets_reticle(pl) -> void:
	pl._recoil_vec = Vector2.ZERO
	pl._spread_deg = 0.0
	pl._fire_timer = 0.0
	pl.aim_at_world(pl.global_position + Vector2(300, 0))
	var cursor: Vector2 = pl.global_position + pl.aim_dir * pl.aim_distance_px
	pl._fire()
	var reticle: Vector2 = pl.aim_point_world()
	_check(reticle.y < cursor.y - 1.0, "el retroceso corre la mira hacia arriba respecto del cursor (%.1f px)" % (cursor.y - reticle.y))
	_check(absf(reticle.x - cursor.x) <= 6.0, "el desvío lateral de la mira es acotado (%.1f px)" % absf(reticle.x - cursor.x))
	_check(reticle.distance_to(cursor) > 1.0, "la mira se despega del cursor con el retroceso (%.1f px)" % reticle.distance_to(cursor))
	_check(pl.aim_direction().is_equal_approx((reticle - pl.global_position).normalized()), "el disparo sigue la dirección del jugador a la mira")


func _test_reticle_colors(pl, st) -> void:
	# Con la mira lejos del enemigo: colores por alcance (fusil: 720 px, caída
	# de daño desde 617 px).
	pl.aim_at_world(pl.global_position + Vector2(0, -300))
	pl._update_vision()
	_check(not pl._reticle_over_hostile(), "sin enemigo bajo la mira no se tiñe")
	_check(pl._reticle_color(300.0).is_equal_approx(Color(0.95, 0.95, 0.90, 0.9)), "mira blanca dentro del alcance útil")
	_check(pl._reticle_color(680.0).r > 0.95 and pl._reticle_color(680.0).g < 0.85, "mira ámbar en la caída de daño")
	_check(pl._reticle_color(720.0).r > 0.95 and pl._reticle_color(720.0).g < 0.5, "mira roja más allá del alcance máximo")
	# Mira sobre el enemigo visible: se tiñe de rojo.
	pl.aim_at_world(Vector2(760, 450))
	pl._update_vision()
	_check(pl._reticle_over_hostile(), "la mira detecta al enemigo visible bajo ella")
	_check(pl._reticle_color(160.0).g < 0.5, "mira roja sobre un enemigo hostil visible")
	# Enemigo detrás de la pared (fuera de la visión): la mira no lo delata.
	st.global_position = Vector2(950, 450)
	pl.aim_at_world(Vector2(950, 450))
	pl._update_vision()
	_check(not pl._reticle_over_hostile(), "un enemigo fuera de la visión (tras la niebla) no tiñe la mira")
	_check(pl._reticle_color(350.0).is_equal_approx(Color(0.95, 0.95, 0.90, 0.9)), "sin enemigo visible la mira vuelve a su color de alcance")


func _finish() -> void:
	_finished = true
	if _failures == 0:
		print("RETICLE OK")
	else:
		printerr("RETICLE FALLÓ (%d fallos)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
