extends Node
## Prueba de la niebla de guerra y del modo debug "ver todo".
## Verifica el polígono de visibilidad (cono + círculo cercano, ocluido por
## paredes), que la niebla esté activa por defecto, el toggle F3 y la perilla
## debug.reveal_all.
## Uso:  godot --headless --fixed-fps 60 --path . res://tests/fog_of_war_test.tscn --quit-after 300

const WORLD_SCENE := preload("res://scenes/world/sector_test.tscn")
const Perception = preload("res://scripts/shared/perception.gd")
const WALL_MASK := 2
const CONE_RAYS := 30
const BACK_RAYS := 24

var _world = null
var _extra_world = null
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


func _press_key(keycode: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = true
	Input.parse_input_event(ev)


func _physics_process(_delta: float) -> void:
	if _finished:
		return
	_frame += 1
	match _frame:
		3:
			_test_visibility_polygon_rule()
			_world.player.global_position = Vector2(600, 450)
			_world.player.velocity = Vector2.ZERO
		4:
			_test_player_polygon_and_layers()
			_press_key(KEY_F3)
		6:
			_check(not _world.is_fog_active(), "F3 desactiva la niebla (modo debug: ver todo)")
			_check(not _world._fog_layer.visible, "con la niebla desactivada la capa de niebla se oculta")
			_check(_world.hud._status.text.contains("niebla de guerra desactivada"), "el HUD avisa que el modo debug está activo")
			_press_key(KEY_F3)
		8:
			_check(_world.is_fog_active(), "F3 vuelve a activar la niebla")
			_check(_world._fog_layer.visible, "al reactivar la niebla la capa vuelve a mostrarse")
		9:
			_test_reveal_all_config()
		11:
			_finish()


func _test_visibility_polygon_rule() -> void:
	var space: PhysicsDirectSpaceState2D = _world.get_world_2d().direct_space_state
	var half := deg_to_rad(38.0)
	var range_px := 352.0
	var self_r := 56.0
	# Al oeste de la pared vertical [430,460,28,220], mirando al este.
	var origin := Vector2(400, 520)
	var poly := Perception.visibility_polygon(space, origin, Vector2.RIGHT, half, range_px, self_r, CONE_RAYS, BACK_RAYS, WALL_MASK)
	_check(poly.size() == CONE_RAYS + 1 + BACK_RAYS, "la regla pura devuelve cono + círculo cercano (%d vértices)" % poly.size())
	_check(Geometry2D.is_point_in_polygon(origin + Vector2(20, 0), poly), "se ve delante hasta la pared (20 px)")
	_check(not Geometry2D.is_point_in_polygon(origin + Vector2(60, 0), poly), "la pared bloquea la visión (60 px delante)")
	_check(Geometry2D.is_point_in_polygon(origin + Vector2(-40, 0), poly), "se percibe el círculo cercano por detrás (40 px)")
	_check(not Geometry2D.is_point_in_polygon(origin + Vector2(-100, 0), poly), "no se ve más allá del círculo cercano por detrás (100 px)")
	# Zona abierta en (600,450) mirando al este: pared en x=840 (240 px).
	var open_origin := Vector2(600, 450)
	var poly2 := Perception.visibility_polygon(space, open_origin, Vector2.RIGHT, half, range_px, self_r, CONE_RAYS, BACK_RAYS, WALL_MASK)
	_check(Geometry2D.is_point_in_polygon(open_origin + Vector2(200, 0), poly2), "se ve dentro del cono y del alcance (200 px)")
	_check(not Geometry2D.is_point_in_polygon(open_origin + Vector2(280, 0), poly2), "la pared lejana tapa el punto a 280 px")
	_check(not Geometry2D.is_point_in_polygon(open_origin + Vector2(0, -200), poly2), "fuera del cono no se ve a 200 px")


func _test_player_polygon_and_layers() -> void:
	var pl = _world.player
	var space: PhysicsDirectSpaceState2D = _world.get_world_2d().direct_space_state
	var poly: PackedVector2Array = pl.visibility_polygon_world()
	_check(poly.size() == CONE_RAYS + 1 + BACK_RAYS, "el jugador calcula el polígono completo de visibilidad (%d vértices)" % poly.size())
	var expected := Perception.visibility_polygon(space, pl.global_position, pl.aim_dir, pl._vision_half_angle, pl._vision_range, pl._vision_self_radius, CONE_RAYS, BACK_RAYS, WALL_MASK)
	_check(poly == expected, "el polígono del jugador coincide con la regla pura de percepción")
	var aim: Vector2 = pl.aim_dir.normalized()
	_check(Geometry2D.is_point_in_polygon(pl.global_position + aim * 100.0, poly), "el polígono incluye un punto delante dentro del cono")
	_check(Geometry2D.is_point_in_polygon(pl.global_position - aim * 30.0, poly), "el polígono incluye el círculo cercano por detrás")
	_check(not Geometry2D.is_point_in_polygon(pl.global_position - aim * 140.0, poly), "el polígono no incluye lo que queda lejos por detrás")
	# Capas: la niebla tapa el mundo y el overlay (z 10), pero no la mira (z 12)
	# ni los marcadores de sonido percibido (z 13).
	_check(_world._fog_layer.z_index > _world._overlay_layer.z_index, "la niebla se dibuja por encima de trazadoras y anillos")
	_check(pl._aim_overlay.z_index > _world._fog_layer.z_index, "la mira queda por encima de la niebla")
	_check(_world._marker_layer.z_index > _world._fog_layer.z_index, "los marcadores de sonido quedan por encima de la niebla")
	_check(_world.is_fog_active() and _world._fog_layer.visible, "por defecto la niebla de guerra está activa")


func _test_reveal_all_config() -> void:
	var dbg: Dictionary = GameData.tuning.get("debug", {})
	var prev = dbg.get("reveal_all", false)
	dbg["reveal_all"] = true
	_extra_world = WORLD_SCENE.instantiate()
	add_child(_extra_world)
	dbg["reveal_all"] = prev
	_check(not _extra_world.is_fog_active(), "debug.reveal_all = true arranca sin niebla (se ve todo)")
	_check(not _extra_world._fog_layer.visible, "con debug.reveal_all la capa de niebla queda oculta")
	_extra_world.queue_free()
	_extra_world = null
	if _world != null and _world.player != null and _world.player._camera != null:
		_world.player._camera.make_current()


func _finish() -> void:
	_finished = true
	if _failures == 0:
		print("FOG OF WAR OK")
	else:
		printerr("FOG OF WAR FALLÓ (%d fallos)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
