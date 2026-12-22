extends Node2D
## Sector de prueba M1: un solo mapa local con jugador, acechador bot,
## contenedores de loot, arbustos para esconderse y zona de extracción.
## Todo lo editable (paredes, arbustos, loot, extracción) vive en data/zones.json.

const Perception = preload("res://scripts/shared/perception.gd")
const GridNav = preload("res://scripts/shared/grid_nav.gd")
const DrawProxy = preload("res://scripts/game/draw_proxy.gd")

const WALL_MASK := 2
const PLAYER_SCENE := preload("res://scenes/entities/player.tscn")
const STALKER_SCENE := preload("res://scenes/entities/stalker.tscn")
const HUD_SCRIPT := preload("res://scripts/ui/hud.gd")
const NAV_CELL_PX := 24.0
const NAV_CLEARANCE_PX := 18.0
const STALKER_RESPAWN_S := 12.0
const WALL_HEIGHT_PX := 20.0
const CRATE_HEIGHT_PX := 12.0
const SHADOW_OFFSET := Vector2(6.0, 8.0)
const MAX_LOG_LINES := 6
const RING_TTL := 0.85
const TRACER_TTL := 0.12
const MARKER_TTL := 1.6

@export var zone_id: String = "sector_test"

var zone: Dictionary = {}
var sector_size := Vector2(1600, 900)
var player = null
var stalker = null
var stalkers: Array = []          # nodos de acechadores activos en el sector
var hud = null
var nav = null
var containers: Array = []   # [{pos: Vector2, item: String, active: bool}]
var bushes: Array = []       # [{pos: Vector2, radius: float}]
var roads: Array = []        # [Rect2]
var floors: Array = []       # [Rect2]
var extraction_rect := Rect2()
var extractions: Array = []  # [{rect: Rect2, name: String}]
var extraction_progress := 0.0
var extraction_hold := 5.0
var extractions_done := 0
var deaths := 0

var _tracers: Array = []           # [{from, to, ttl}]
var _rings: Array = []             # [{pos, radius_px, ttl}]
var _estimated_markers: Array = [] # [{pos, ttl}]
var _log_lines: Array[String] = []
var _rng := RandomNumberGenerator.new()
var _player_spawn := Vector2(200, 780)
var _stalker_entries: Array = []   # [{node, spawn: Vector2, respawn_timer: float}]
var _player_hearing_bonus_px := 0.0
var _max_error_ratio := 0.35
var _show_rings := true
var _extracted_this_entry := false
var _hud_timer := 0.0
var _ysort_layer: Node2D = null
var _overlay_layer: Node2D = null
var _fog_layer: DrawProxy = null
var _marker_layer: DrawProxy = null
var _reveal_all := false
var _fog_color := Color(0.02, 0.025, 0.03, 0.96)
var _bush_nodes: Array = []
var _container_nodes: Array = []


func _ready() -> void:
	add_to_group("world")
	# La mira dibujada hace de cursor (como en Zero Sievert): se oculta el
	# puntero del sistema y se lo deja dentro de la ventana mientras jugás.
	Input.set_mouse_mode(Input.MOUSE_MODE_CONFINED_HIDDEN)
	_rng.randomize()
	zone = GameData.zones.get(zone_id, GameData.zones.get("sector_test", {}))
	_load_zone(zone)
	_build_layers()
	_build_walls()
	_build_props()
	_build_nav()
	_spawn_player()
	_spawn_stalkers()
	_build_hud()
	var zname := str(zone.get("name", zone_id))
	_log("%s: escuchá, mirá y decidí. Llegá a una zona verde y mantenete ahí %d s." % [zname, int(extraction_hold)])


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_F2:
				var next_scene := "res://scenes/world/sector_test.tscn" if zone_id == "sector_large" else "res://scenes/world/sector_large.tscn"
				get_tree().change_scene_to_file(next_scene)
			KEY_F3:
				toggle_reveal_all()


func _build_layers() -> void:
	_ysort_layer = Node2D.new()
	_ysort_layer.name = "YSortLayer"
	_ysort_layer.y_sort_enabled = true
	_ysort_layer.z_index = 1
	add_child(_ysort_layer)

	_overlay_layer = DrawProxy.new()
	_overlay_layer.name = "OverlayLayer"
	_overlay_layer.z_index = 10
	_overlay_layer.drawer = _draw_overlay
	add_child(_overlay_layer)

	# Niebla de guerra: tapa todo el mundo (z 1 y overlay z 10) salvo el polígono
	# de visión del jugador. Queda debajo de la mira (z 12) y de los marcadores
	# de sonido percibido (z 13), y muy por debajo del HUD (CanvasLayer).
	_fog_layer = DrawProxy.new()
	_fog_layer.name = "FogOfWarLayer"
	_fog_layer.z_index = 11
	_fog_layer.drawer = _draw_fog
	_fog_layer.visible = is_fog_active()
	add_child(_fog_layer)

	_marker_layer = DrawProxy.new()
	_marker_layer.name = "SoundMarkerLayer"
	_marker_layer.z_index = 13
	_marker_layer.drawer = _draw_markers
	add_child(_marker_layer)


func _load_zone(z: Dictionary) -> void:
	var size_arr: Array = z.get("size_px", [1600, 900])
	sector_size = Vector2(float(size_arr[0]), float(size_arr[1]))

	var spawn_arr: Array = z.get("player_spawn", [200, 780])
	_player_spawn = Vector2(float(spawn_arr[0]), float(spawn_arr[1]))

	roads.clear()
	for rd in z.get("roads", []):
		roads.append(Rect2(float(rd[0]), float(rd[1]), float(rd[2]), float(rd[3])))

	floors.clear()
	for fl in z.get("floors", []):
		floors.append(Rect2(float(fl[0]), float(fl[1]), float(fl[2]), float(fl[3])))

	containers.clear()
	for c in z.get("loot_containers", []):
		var p: Array = c.get("pos", [0, 0])
		containers.append({
			"pos": Vector2(float(p[0]), float(p[1])),
			"item": str(c.get("item", "")),
			"active": true,
		})

	bushes.clear()
	for b in z.get("bushes", []):
		bushes.append({"pos": Vector2(float(b[0]), float(b[1])), "radius": float(b[2])})

	extractions.clear()
	var ext_list: Array = z.get("extractions", [])
	if not ext_list.is_empty():
		for item in ext_list:
			var r_arr: Array = item.get("rect", [0, 0, 0, 0])
			extractions.append({
				"rect": Rect2(float(r_arr[0]), float(r_arr[1]), float(r_arr[2]), float(r_arr[3])),
				"name": str(item.get("name", "Extracción")),
			})
		extraction_rect = extractions[0]["rect"]
	else:
		var ext: Dictionary = z.get("extraction", {})
		var er: Array = ext.get("rect", [0, 0, 0, 0])
		extraction_rect = Rect2(float(er[0]), float(er[1]), float(er[2]), float(er[3]))
		extractions.append({"rect": extraction_rect, "name": "Extracción"})

	extraction_hold = float(GameData.tuning.get("extraction", {}).get("hold_time_s", 5.0))
	_max_error_ratio = float(GameData.tuning.get("sound", {}).get("max_error_ratio", 0.35))
	_show_rings = bool(GameData.tuning.get("debug", {}).get("show_sound_rings", true))
	_reveal_all = bool(GameData.tuning.get("debug", {}).get("reveal_all", false))
	var fog_cfg: Dictionary = GameData.tuning.get("fog", {})
	var fcol: Array = fog_cfg.get("color", [0.02, 0.025, 0.03])
	var falpha := clampf(float(fog_cfg.get("alpha", 0.96)), 0.0, 1.0)
	if fcol.size() >= 3:
		_fog_color = Color(float(fcol[0]), float(fcol[1]), float(fcol[2]), falpha)
	else:
		_fog_color = Color(0.02, 0.025, 0.03, falpha)


func _build_walls() -> void:
	var walls_root := Node2D.new()
	walls_root.name = "Walls"
	add_child(walls_root)
	for w in zone.get("walls", []):
		var rect := Rect2(float(w[0]), float(w[1]), float(w[2]), float(w[3]))
		var body := StaticBody2D.new()
		body.position = rect.position + rect.size * 0.5
		body.collision_layer = WALL_MASK
		body.collision_mask = 0
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = rect.size
		shape.shape = box
		body.add_child(shape)
		walls_root.add_child(body)

		var vis := DrawProxy.new()
		# Ancla en el borde inferior de la huella para que el Y-sort ordene
		# correctamente al jugador detrás (arriba) o delante (abajo) del muro.
		vis.position = Vector2(rect.position.x, rect.position.y + rect.size.y)
		vis.drawer = _make_wall_drawer(rect.size)
		_ysort_layer.add_child(vis)


func _build_props() -> void:
	_bush_nodes.clear()
	for b in bushes:
		var bush_data: Dictionary = b
		var b_node := DrawProxy.new()
		b_node.position = Vector2(bush_data["pos"].x, bush_data["pos"].y + float(bush_data["radius"]) * 0.25)
		b_node.drawer = func(canvas: CanvasItem) -> void: _draw_bush_3q(canvas, bush_data)
		_ysort_layer.add_child(b_node)
		_bush_nodes.append(b_node)

	_container_nodes.clear()
	for c in containers:
		var cont_data: Dictionary = c
		var c_node := DrawProxy.new()
		c_node.position = cont_data["pos"] + Vector2(0.0, 12.0)
		c_node.drawer = func(canvas: CanvasItem) -> void: _draw_crate_3q(canvas, cont_data)
		_ysort_layer.add_child(c_node)
		_container_nodes.append(c_node)


func _make_wall_drawer(size: Vector2) -> Callable:
	return func(canvas: CanvasItem) -> void: _draw_wall_3q(canvas, size)


func _build_nav() -> void:
	nav = GridNav.new()
	nav.setup(sector_size, NAV_CELL_PX, zone.get("walls", []), NAV_CLEARANCE_PX)


func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate()
	player.world = self
	player.position = _player_spawn
	player.noise_emitted.connect(_on_noise_emitted)
	_ysort_layer.add_child(player)


func _spawn_stalkers() -> void:
	stalkers.clear()
	_stalker_entries.clear()
	stalker = null

	var specs: Array = zone.get("stalkers", [])
	if specs.is_empty():
		specs = [{
			"spawn": zone.get("stalker_spawn", [780, 170]),
			"patrol": zone.get("stalker_patrol", []),
		}]

	for spec in specs:
		var sp_arr: Array = spec.get("spawn", [780, 170])
		var sp := Vector2(float(sp_arr[0]), float(sp_arr[1]))
		var st = STALKER_SCENE.instantiate()
		st.world = self
		st.player = player
		st.nav = nav
		st.position = sp
		var pts: Array = []
		for p in spec.get("patrol", []):
			pts.append(Vector2(float(p[0]), float(p[1])))
		st.patrol_points = pts
		st.noise_emitted.connect(_on_noise_emitted)
		_ysort_layer.add_child(st)
		stalkers.append(st)
		_stalker_entries.append({"node": st, "spawn": sp, "respawn_timer": 0.0})
		if stalker == null:
			stalker = st


func _build_hud() -> void:
	hud = HUD_SCRIPT.new()
	add_child(hud)


func _process(delta: float) -> void:
	_update_tracers(delta)
	_update_rings(delta)
	_update_extraction(delta)
	_update_stalker_respawn(delta)
	_hud_timer -= delta
	if _hud_timer <= 0.0:
		_hud_timer = 0.1
		_update_hud()
	for b_node in _bush_nodes:
		b_node.queue_redraw()
	if _overlay_layer != null:
		_overlay_layer.queue_redraw()
	if _fog_layer != null and _fog_layer.visible:
		_fog_layer.queue_redraw()
	if _marker_layer != null:
		_marker_layer.queue_redraw()
	queue_redraw()


func _update_tracers(delta: float) -> void:
	for i in range(_tracers.size() - 1, -1, -1):
		_tracers[i]["ttl"] = float(_tracers[i]["ttl"]) - delta
		if float(_tracers[i]["ttl"]) <= 0.0:
			_tracers.remove_at(i)


func _update_rings(delta: float) -> void:
	for i in range(_rings.size() - 1, -1, -1):
		_rings[i]["ttl"] = float(_rings[i]["ttl"]) - delta
		if float(_rings[i]["ttl"]) <= 0.0:
			_rings.remove_at(i)
	for i in range(_estimated_markers.size() - 1, -1, -1):
		_estimated_markers[i]["ttl"] = float(_estimated_markers[i]["ttl"]) - delta
		if float(_estimated_markers[i]["ttl"]) <= 0.0:
			_estimated_markers.remove_at(i)


func _update_stalker_respawn(delta: float) -> void:
	for entry in _stalker_entries:
		var st = entry["node"]
		if st == null or not st.dead:
			continue
		var left: float = float(entry["respawn_timer"]) - delta
		entry["respawn_timer"] = left
		if left <= 0.0:
			st.respawn(entry["spawn"])
			_log("Un acechador volvió a patrullar.")


func _player_in_extraction() -> Dictionary:
	if player == null:
		return {}
	for ex in extractions:
		var r: Rect2 = ex["rect"]
		if r.has_point(player.global_position):
			return ex
	return {}


func _update_extraction(delta: float) -> void:
	if player == null:
		return
	var inside := not _player_in_extraction().is_empty()
	if inside:
		if _extracted_this_entry:
			return
		extraction_progress += delta
		if extraction_progress >= extraction_hold:
			extraction_progress = 0.0
			_extracted_this_entry = true
			extractions_done += 1
			_log("¡Extraído! Ítems asegurados en el depósito: %d" % player.inventory.size())
	else:
		extraction_progress = 0.0
		_extracted_this_entry = false


## Punto único por donde pasa todo ruido del mundo (pasos, loot, disparos).
func _on_noise_emitted(event: Dictionary) -> void:
	var pos: Vector2 = event["pos"]
	var radius: float = float(event["radius_px"])
	var profile: String = str(event["profile"])
	var source = event.get("source")

	_rings.append({"pos": pos, "radius_px": radius, "ttl": RING_TTL})

	# Los acechadores escuchan lo que les llega.
	for st in stalkers:
		if st != null and source != st and not st.dead:
			st.hear_noise(event)

	# El jugador escucha lo ajeno que entra en su radio (sus propios pasos no se anuncian).
	if player != null and source != player:
		if Perception.hears(player.global_position, pos, radius + _player_hearing_bonus_px):
			var est := Perception.estimate_sound(player.global_position, pos, radius, _max_error_ratio, _rng)
			_estimated_markers.append({"pos": est, "ttl": MARKER_TTL})
			var dir := Perception.direction_name(player.global_position, pos)
			var dist_m: float = player.global_position.distance_to(pos) / GameData.px_per_meter
			_log("Oíste %s a ~%.0f m al %s." % [GameData.noise_text(profile), dist_m, dir])


func _emit_from(source_node, profile: String, pos: Vector2) -> void:
	_on_noise_emitted({
		"profile": profile,
		"pos": pos,
		"radius_px": GameData.noise_radius_px(profile),
		"source": source_node,
	})


func _log(line: String) -> void:
	_log_lines.append(line)
	while _log_lines.size() > MAX_LOG_LINES:
		_log_lines.pop_front()


func add_tracer(from: Vector2, to: Vector2, color = null) -> void:
	if color == null:
		color = Color(1.0, 0.95, 0.60)
	_tracers.append({"from": from, "to": to, "ttl": TRACER_TTL, "color": color})


func log_event(text: String) -> void:
	_log(text)


func try_interact(by) -> void:
	if by == null:
		return
	var best_index := -1
	var best_dist: float = float(GameData.tuning.get("player", {}).get("interact_range_px", 56.0))
	for i in containers.size():
		var c: Dictionary = containers[i]
		if not c["active"]:
			continue
		var d: float = by.global_position.distance_to(c["pos"])
		if d <= best_dist:
			best_dist = d
			best_index = i
	if best_index == -1:
		return
	var cont: Dictionary = containers[best_index]
	cont["active"] = false
	if best_index < _container_nodes.size():
		_container_nodes[best_index].queue_redraw()
	by.inventory.append(cont["item"])
	_log("Recogiste: %s." % GameData.item_name(cont["item"]))
	# Guardar hace ruido (aunque sea poco): el acechador puede investigar.
	_emit_from(by, "loot", by.global_position)


func on_player_hurt() -> void:
	if hud != null:
		hud.show_damage_flash()


func on_player_died(cause: String) -> void:
	if player == null:
		return
	deaths += 1
	_log("Moriste (%s). Volvés al inicio; en M1 no perdés nada." % cause)
	player.health = player.max_health
	player.global_position = _player_spawn
	player.velocity = Vector2.ZERO
	extraction_progress = 0.0
	_extracted_this_entry = false
	for st in stalkers:
		if st != null and not st.dead:
			st.reset_to_patrol()


func on_stalker_died(dead_stalker = null) -> void:
	_log("Abatiste a un acechador. Vuelve en %d s." % int(STALKER_RESPAWN_S))
	for entry in _stalker_entries:
		if dead_stalker == null or entry["node"] == dead_stalker:
			if entry["node"] != null and entry["node"].dead:
				entry["respawn_timer"] = STALKER_RESPAWN_S


func is_in_bush(pos: Vector2) -> bool:
	for b in bushes:
		if pos.distance_to(b["pos"]) <= float(b["radius"]):
			return true
	return false


func _interact_prompt() -> String:
	if player == null:
		return ""
	var r: float = float(GameData.tuning.get("player", {}).get("interact_range_px", 56.0))
	for c in containers:
		if c["active"] and player.global_position.distance_to(c["pos"]) <= r:
			return "E — Recoger %s" % GameData.item_name(c["item"])
	return ""


func _action_prompt() -> String:
	var parts: Array[String] = []
	var loot := _interact_prompt()
	if not loot.is_empty():
		parts.append(loot)
	if player != null and player.health < player.max_health and player.inventory.has("vendaje"):
		parts.append("H — Curar (Vendaje)")
	return "   ·   ".join(PackedStringArray(parts))


func _inventory_text() -> String:
	if player.inventory.is_empty():
		return "(vacío)"
	var names: Array[String] = []
	for item_id in player.inventory:
		names.append(GameData.item_name(str(item_id)))
	return ", ".join(PackedStringArray(names))


func _update_hud() -> void:
	if hud == null or player == null:
		return
	var stance_names := {"crouch": "agachado", "walk": "caminando", "run": "corriendo"}
	var state_line := "Estado: %s" % stance_names.get(player.stance, player.stance)
	if player.is_hidden:
		state_line += " · OCULTO en arbusto"
	if player.flashlight_on:
		state_line += " · linterna encendida"

	var lines: Array[String] = []
	lines.append("Vida: %d/%d" % [int(player.health), int(player.max_health)])
	var ammo_suffix := "  · recargando" if player.is_reloading() else ""
	lines.append("Arma: %s  %d/%d%s" % [player.current_weapon_name(), player.current_mag(), player.current_reserve(), ammo_suffix])
	lines.append(state_line)
	lines.append("Inventario (%d): %s" % [player.inventory.size(), _inventory_text()])
	if not _player_in_extraction().is_empty():
		if _extracted_this_entry:
			lines.append("Zona de extracción asegurada ✓ (salí y volvé a entrar para repetir)")
		else:
			var pct := int(clampf(extraction_progress / extraction_hold, 0.0, 1.0) * 100.0)
			lines.append("EXTRAYENDO... %d%% (mantenete en la zona)" % pct)
	else:
		lines.append("Llegá a una zona verde y mantenete %d s para extraer." % int(extraction_hold))
	if not stalkers.is_empty() and bool(GameData.tuning.get("debug", {}).get("show_stalker_state", true)):
		if stalkers.size() == 1:
			var st = stalkers[0]
			if st.dead:
				var rem: float = float(_stalker_entries[0]["respawn_timer"]) if not _stalker_entries.is_empty() else 0.0
				lines.append("Acechador: abatido (vuelve en %d s)" % int(maxf(0.0, rem)))
			else:
				var st_names := {"patrol": "patrullando", "investigate": "investigando un ruido", "chase": "EN COMBATE / te busca"}
				var st_text: String = st_names.get(st.state, st.state)
				if st.state == "chase":
					st_text += " · munición %d/%d" % [int(st.ammo_in_mag), int(st._mag_size())]
				lines.append("Acechador: %s" % st_text)
		else:
			var alive_n := 0
			var chase_n := 0
			var inv_n := 0
			for st in stalkers:
				if st == null or st.dead:
					continue
				alive_n += 1
				if st.state == "chase":
					chase_n += 1
				elif st.state == "investigate":
					inv_n += 1
			lines.append("Acechadores (%d/%d vivos): %d combate · %d investigando" % [alive_n, stalkers.size(), chase_n, inv_n])
	lines.append("Extracciones: %d  ·  Muertes: %d" % [extractions_done, deaths])
	if not is_fog_active():
		lines.append("Debug: niebla de guerra desactivada (F3 para volver a activarla).")

	hud.set_health(clampf(player.health / player.max_health, 0.0, 1.0))
	hud.set_status("\n".join(PackedStringArray(lines)), _action_prompt(), _log_lines)


## Modo debug "ver todo": desactiva la niebla de guerra (F3 o debug.reveal_all).
func is_fog_active() -> bool:
	return not _reveal_all


func set_reveal_all(on: bool) -> void:
	_reveal_all = on
	if _fog_layer != null:
		_fog_layer.visible = not _reveal_all


func toggle_reveal_all() -> void:
	set_reveal_all(not _reveal_all)
	_log("Modo debug: niebla de guerra %s." % ("desactivada (ves todo)" if _reveal_all else "activada"))
	_update_hud()


func _draw() -> void:
	# Piso en grilla de 1 m (32 px) para dar lectura espacial en 3/4.
	draw_rect(Rect2(Vector2.ZERO, sector_size), Color(0.11, 0.13, 0.12))
	for rd in roads:
		draw_rect(rd, Color(0.16, 0.15, 0.13))
	for fl in floors:
		draw_rect(fl, Color(0.17, 0.18, 0.20))
		draw_rect(fl, Color(0.24, 0.25, 0.27), false, 1.5)
	var step := float(GameData.px_per_meter)
	var x := step
	while x < sector_size.x:
		var major := int(round(x / step)) % 5 == 0
		draw_line(Vector2(x, 0.0), Vector2(x, sector_size.y), Color(1.0, 1.0, 1.0, 0.055 if major else 0.025), 1.0)
		x += step
	var y := step
	while y < sector_size.y:
		var major_y := int(round(y / step)) % 5 == 0
		draw_line(Vector2(0.0, y), Vector2(sector_size.x, y), Color(1.0, 1.0, 1.0, 0.055 if major_y else 0.025), 1.0)
		y += step

	# Sombras proyectadas en el suelo (siempre debajo de personajes y props).
	for w in zone.get("walls", []):
		var wr := Rect2(float(w[0]), float(w[1]), float(w[2]), float(w[3]))
		draw_rect(Rect2(wr.position + SHADOW_OFFSET, wr.size), Color(0.0, 0.0, 0.0, 0.28))
	for b in bushes:
		var bpos: Vector2 = b["pos"]
		var br: float = float(b["radius"])
		_draw_ground_ellipse(bpos + Vector2(5.0, br * 0.22), Vector2(br * 0.96, br * 0.62), Color(0.0, 0.0, 0.0, 0.26))
	for c in containers:
		var cpos: Vector2 = c["pos"]
		draw_rect(Rect2(cpos - Vector2(12, 12) + Vector2(5.0, 6.0), Vector2(24, 24)), Color(0.0, 0.0, 0.0, 0.30))

	# Zonas de extracción en el piso.
	for ex in extractions:
		var er: Rect2 = ex["rect"]
		var in_this: bool = player != null and er.has_point(player.global_position)
		var ext_col := Color(0.25, 0.85, 0.45, 0.14)
		if in_this and extraction_progress > 0.0 and not _extracted_this_entry:
			ext_col = Color(0.35, 0.95, 0.55, 0.10 + 0.22 * extraction_progress / extraction_hold)
		draw_rect(er, ext_col)
		draw_rect(er, Color(0.35, 0.90, 0.50, 0.90), false, 2.0)


func _draw_wall_3q(canvas: CanvasItem, size: Vector2) -> void:
	# Cara frontal (fachada sur) y cara superior (techo) extruida hacia arriba.
	var front := Rect2(0.0, -WALL_HEIGHT_PX, size.x, WALL_HEIGHT_PX)
	var roof := Rect2(0.0, -size.y - WALL_HEIGHT_PX, size.x, size.y)
	canvas.draw_rect(front, Color(0.22, 0.24, 0.27))
	# Juntas verticales sutiles en la fachada cada 32 px.
	var seam := 32.0
	while seam < size.x - 4.0:
		canvas.draw_line(Vector2(seam, -WALL_HEIGHT_PX + 2.0), Vector2(seam, -1.0), Color(0.16, 0.17, 0.20), 1.0)
		seam += 32.0
	canvas.draw_line(Vector2(0.0, -1.0), Vector2(size.x, -1.0), Color(0.10, 0.11, 0.13), 2.0)

	canvas.draw_rect(roof, Color(0.35, 0.37, 0.40))
	canvas.draw_rect(roof, Color(0.49, 0.52, 0.56), false, 1.5)
	# Bisel luminoso en el borde sur del techo para marcar el volumen 3/4.
	canvas.draw_line(Vector2(0.0, -WALL_HEIGHT_PX), Vector2(size.x, -WALL_HEIGHT_PX), Color(0.58, 0.61, 0.65), 1.5)


func _draw_bush_3q(canvas: CanvasItem, bush_data: Dictionary) -> void:
	var r: float = float(bush_data["radius"])
	var center := Vector2(0.0, -r * 0.25)
	var alpha := 0.88
	if player != null and player.global_position.distance_to(bush_data["pos"]) <= r:
		alpha = 0.46
	# Base oscura + copa frondosa 3/4 con lóbulos de hojas.
	DrawProxy.fill_ellipse(canvas, center + Vector2(0.0, 4.0), Vector2(r * 0.96, r * 0.72), Color(0.11, 0.22, 0.12, alpha), 20)
	DrawProxy.fill_ellipse(canvas, center + Vector2(-r * 0.24, -4.0), Vector2(r * 0.58, r * 0.46), Color(0.17, 0.33, 0.17, alpha), 20)
	DrawProxy.fill_ellipse(canvas, center + Vector2(r * 0.24, -2.0), Vector2(r * 0.56, r * 0.44), Color(0.15, 0.30, 0.16, alpha), 20)
	DrawProxy.fill_ellipse(canvas, center + Vector2(0.0, -10.0), Vector2(r * 0.64, r * 0.48), Color(0.22, 0.41, 0.21, alpha), 20)


func _draw_crate_3q(canvas: CanvasItem, cont_data: Dictionary) -> void:
	var active: bool = cont_data["active"]
	var front_col := Color(0.58, 0.42, 0.16) if active else Color(0.24, 0.23, 0.21)
	var top_col := Color(0.84, 0.63, 0.24) if active else Color(0.32, 0.30, 0.28)
	var edge_col := Color(0.15, 0.12, 0.08)

	var front := Rect2(-12.0, -CRATE_HEIGHT_PX, 24.0, CRATE_HEIGHT_PX)
	var roof := Rect2(-12.0, -24.0 - CRATE_HEIGHT_PX, 24.0, 24.0)
	canvas.draw_rect(front, front_col)
	canvas.draw_rect(front, edge_col, false, 1.5)
	canvas.draw_rect(roof, top_col)
	canvas.draw_rect(roof, edge_col, false, 1.5)
	# Tapa y broche metálico en la cara frontal.
	canvas.draw_line(Vector2(-10.0, -CRATE_HEIGHT_PX), Vector2(10.0, -CRATE_HEIGHT_PX), Color(0.95, 0.80, 0.45, 0.65 if active else 0.25), 1.5)
	canvas.draw_rect(Rect2(-3.0, -CRATE_HEIGHT_PX + 2.0, 6.0, 4.0), Color(0.75, 0.78, 0.80) if active else Color(0.35, 0.35, 0.35))


func _draw_ground_ellipse(center: Vector2, radii: Vector2, col: Color) -> void:
	DrawProxy.fill_ellipse(self, center, radii, col, 20)


func _draw_overlay(canvas: CanvasItem) -> void:
	# Anillos de ruido (radio real del evento)
	if _show_rings:
		for ring in _rings:
			var t: float = clampf(float(ring["ttl"]) / RING_TTL, 0.0, 1.0)
			var col := Color(1.0, 0.55, 0.20, t * 0.6)
			canvas.draw_arc(ring["pos"], float(ring["radius_px"]), 0.0, TAU, 48, col, 2.0)
			canvas.draw_circle(ring["pos"], 4.0, col)
	# Ruta actual de los acechadores (debug)
	if bool(GameData.tuning.get("debug", {}).get("show_stalker_path", true)):
		for st in stalkers:
			if st == null or st.dead:
				continue
			var pts: PackedVector2Array = st.path_points
			for i in range(pts.size() - 1):
				canvas.draw_line(pts[i], pts[i + 1], Color(0.45, 0.80, 1.0, 0.35), 1.5)
	# Trazadoras de disparo
	for tr in _tracers:
		var tt: float = clampf(float(tr["ttl"]) / TRACER_TTL, 0.0, 1.0)
		var tcol: Color = tr.get("color", Color(1.0, 0.95, 0.60))
		canvas.draw_line(tr["from"], tr["to"], Color(tcol.r, tcol.g, tcol.b, tt), 2.5)


## Marcadores de sonido percibido: van por encima de la niebla porque son
## información que el jugador ya obtuvo al oír.
func _draw_markers(canvas: CanvasItem) -> void:
	for m in _estimated_markers:
		var t2: float = clampf(float(m["ttl"]) / MARKER_TTL, 0.0, 1.0)
		var mp: Vector2 = m["pos"]
		var mcol := Color(1.0, 0.85, 0.40, t2)
		canvas.draw_line(mp - Vector2(8, 0), mp + Vector2(8, 0), mcol, 2.0)
		canvas.draw_line(mp - Vector2(0, 8), mp + Vector2(0, 8), mcol, 2.0)


## Niebla de guerra: pinta el complemento del polígono de visión del jugador.
## El polígono es en estrella alrededor del jugador, así que cada par de rayos
## consecutivos define una cuña; se tapa lo que queda entre el borde visible y
## un radio exterior que cubre toda la pantalla.
func _draw_fog(canvas: CanvasItem) -> void:
	if player == null or not is_fog_active():
		return
	var poly: PackedVector2Array = player.visibility_polygon_world()
	var n := poly.size()
	if n < 3:
		return
	var origin: Vector2 = player.global_position
	var outer_r: float = sector_size.length() + 512.0
	for i in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		var da := a - origin
		var db := b - origin
		var la := da.length()
		var lb := db.length()
		if la < 0.001 or lb < 0.001:
			continue
		var oa: Vector2 = origin + (da / la) * outer_r
		var ob: Vector2 = origin + (db / lb) * outer_r
		canvas.draw_colored_polygon(PackedVector2Array([a, oa, ob]), _fog_color)
		canvas.draw_colored_polygon(PackedVector2Array([a, ob, b]), _fog_color)
