extends Node2D
## Sector de prueba M1: un solo mapa local con jugador, acechador bot,
## contenedores de loot, arbustos para esconderse y zona de extracción.
## Todo lo editable (paredes, arbustos, loot, extracción) vive en data/zones.json.

const Perception = preload("res://scripts/shared/perception.gd")
const GridNav = preload("res://scripts/shared/grid_nav.gd")

const WALL_MASK := 2
const PLAYER_SCENE := preload("res://scenes/entities/player.tscn")
const STALKER_SCENE := preload("res://scenes/entities/stalker.tscn")
const HUD_SCRIPT := preload("res://scripts/ui/hud.gd")
const NAV_CELL_PX := 24.0
const NAV_CLEARANCE_PX := 18.0
const STALKER_RESPAWN_S := 12.0
const MAX_LOG_LINES := 6
const RING_TTL := 0.85
const TRACER_TTL := 0.12
const MARKER_TTL := 1.6

var zone: Dictionary = {}
var sector_size := Vector2(1600, 900)
var player = null
var stalker = null
var hud = null
var nav = null
var containers: Array = []   # [{pos: Vector2, item: String, active: bool}]
var bushes: Array = []       # [{pos: Vector2, radius: float}]
var extraction_rect := Rect2()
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
var _stalker_spawn := Vector2(780, 170)
var _stalker_respawn_timer := 0.0
var _player_hearing_bonus_px := 0.0
var _max_error_ratio := 0.35
var _show_rings := true
var _extracted_this_entry := false
var _hud_timer := 0.0


func _ready() -> void:
	add_to_group("world")
	_rng.randomize()
	zone = GameData.zones.get("sector_test", {})
	_load_zone(zone)
	_build_walls()
	_build_nav()
	_spawn_player()
	_spawn_stalker()
	_build_hud()
	_log("Sector de prueba: escuchá, mirá y decidí. Llegá a la zona verde y mantenete ahí unos segundos.")


func _load_zone(z: Dictionary) -> void:
	var size_arr: Array = z.get("size_px", [1600, 900])
	sector_size = Vector2(float(size_arr[0]), float(size_arr[1]))

	var spawn_arr: Array = z.get("player_spawn", [200, 780])
	_player_spawn = Vector2(float(spawn_arr[0]), float(spawn_arr[1]))

	var stalker_spawn_arr: Array = z.get("stalker_spawn", [780, 170])
	_stalker_spawn = Vector2(float(stalker_spawn_arr[0]), float(stalker_spawn_arr[1]))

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

	var ext: Dictionary = z.get("extraction", {})
	var er: Array = ext.get("rect", [0, 0, 0, 0])
	extraction_rect = Rect2(float(er[0]), float(er[1]), float(er[2]), float(er[3]))
	extraction_hold = float(GameData.tuning.get("extraction", {}).get("hold_time_s", 5.0))
	_max_error_ratio = float(GameData.tuning.get("sound", {}).get("max_error_ratio", 0.35))
	_show_rings = bool(GameData.tuning.get("debug", {}).get("show_sound_rings", true))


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


func _build_nav() -> void:
	nav = GridNav.new()
	nav.setup(sector_size, NAV_CELL_PX, zone.get("walls", []), NAV_CLEARANCE_PX)


func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate()
	player.world = self
	player.position = _player_spawn
	player.noise_emitted.connect(_on_noise_emitted)
	add_child(player)


func _spawn_stalker() -> void:
	stalker = STALKER_SCENE.instantiate()
	stalker.world = self
	stalker.player = player
	stalker.nav = nav
	stalker.position = _stalker_spawn
	var pts: Array = []
	for p in zone.get("stalker_patrol", []):
		pts.append(Vector2(float(p[0]), float(p[1])))
	stalker.patrol_points = pts
	stalker.noise_emitted.connect(_on_noise_emitted)
	add_child(stalker)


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
	if stalker == null or not stalker.dead:
		return
	_stalker_respawn_timer -= delta
	if _stalker_respawn_timer <= 0.0:
		stalker.respawn(_stalker_spawn)
		_log("El acechador volvió a patrullar.")


func _update_extraction(delta: float) -> void:
	if player == null:
		return
	var inside: bool = extraction_rect.has_point(player.global_position)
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

	# El acechador escucha lo que le llega.
	if stalker != null and source != stalker:
		stalker.hear_noise(event)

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
	if stalker != null and not stalker.dead:
		stalker.reset_to_patrol()


func on_stalker_died() -> void:
	_log("Abatiste al acechador. Vuelve en %d s." % int(STALKER_RESPAWN_S))
	_stalker_respawn_timer = STALKER_RESPAWN_S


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
	if extraction_rect.has_point(player.global_position):
		if _extracted_this_entry:
			lines.append("Zona de extracción asegurada ✓ (salí y volvé a entrar para repetir)")
		else:
			var pct := int(clampf(extraction_progress / extraction_hold, 0.0, 1.0) * 100.0)
			lines.append("EXTRAYENDO... %d%% (mantenete en la zona)" % pct)
	else:
		lines.append("Llegá a la zona verde y mantenete %d s para extraer." % int(extraction_hold))
	if stalker != null and bool(GameData.tuning.get("debug", {}).get("show_stalker_state", true)):
		if stalker.dead:
			lines.append("Acechador: abatido (vuelve en %d s)" % int(maxf(0.0, _stalker_respawn_timer)))
		else:
			var st_names := {"patrol": "patrullando", "investigate": "investigando un ruido", "chase": "PERSIGUIÉNDOTE"}
			lines.append("Acechador: %s" % st_names.get(stalker.state, stalker.state))
	lines.append("Extracciones: %d  ·  Muertes: %d" % [extractions_done, deaths])

	hud.set_health(clampf(player.health / player.max_health, 0.0, 1.0))
	hud.set_status("\n".join(PackedStringArray(lines)), _action_prompt(), _log_lines)


func _draw() -> void:
	# Piso
	draw_rect(Rect2(Vector2.ZERO, sector_size), Color(0.11, 0.12, 0.13))
	# Arbustos
	for b in bushes:
		draw_circle(b["pos"], float(b["radius"]), Color(0.18, 0.32, 0.18, 0.55))
	# Paredes
	for w in zone.get("walls", []):
		var r := Rect2(float(w[0]), float(w[1]), float(w[2]), float(w[3]))
		draw_rect(r, Color(0.30, 0.31, 0.33))
		draw_rect(r, Color(0.45, 0.47, 0.50), false, 1.5)
	# Zona de extracción
	var ext_col := Color(0.25, 0.85, 0.45, 0.14)
	if extraction_progress > 0.0 and not _extracted_this_entry:
		ext_col = Color(0.35, 0.95, 0.55, 0.10 + 0.22 * extraction_progress / extraction_hold)
	draw_rect(extraction_rect, ext_col)
	draw_rect(extraction_rect, Color(0.35, 0.90, 0.50, 0.90), false, 2.0)
	# Contenedores de loot
	for c in containers:
		var cpos: Vector2 = c["pos"]
		var active: bool = c["active"]
		var box := Rect2(cpos - Vector2(12, 12), Vector2(24, 24))
		draw_rect(box, Color(0.85, 0.65, 0.25) if active else Color(0.35, 0.33, 0.30))
		draw_rect(box, Color(0.15, 0.12, 0.08), false, 2.0)
	# Anillos de ruido (radio real del evento)
	if _show_rings:
		for ring in _rings:
			var t: float = clampf(float(ring["ttl"]) / RING_TTL, 0.0, 1.0)
			var col := Color(1.0, 0.55, 0.20, t * 0.6)
			draw_arc(ring["pos"], float(ring["radius_px"]), 0.0, TAU, 48, col, 2.0)
			draw_circle(ring["pos"], 4.0, col)
	# Marcador de sonido estimado (lo que el oyente "entendió")
	for m in _estimated_markers:
		var t2: float = clampf(float(m["ttl"]) / MARKER_TTL, 0.0, 1.0)
		var mp: Vector2 = m["pos"]
		var mcol := Color(1.0, 0.85, 0.40, t2)
		draw_line(mp - Vector2(8, 0), mp + Vector2(8, 0), mcol, 2.0)
		draw_line(mp - Vector2(0, 8), mp + Vector2(0, 8), mcol, 2.0)
	# Ruta actual del acechador (debug)
	if stalker != null and bool(GameData.tuning.get("debug", {}).get("show_stalker_path", true)):
		var pts: PackedVector2Array = stalker.path_points
		for i in range(pts.size() - 1):
			draw_line(pts[i], pts[i + 1], Color(0.45, 0.80, 1.0, 0.35), 1.5)
	# Trazadoras de disparo
	for tr in _tracers:
		var tt: float = clampf(float(tr["ttl"]) / TRACER_TTL, 0.0, 1.0)
		var tcol: Color = tr.get("color", Color(1.0, 0.95, 0.60))
		draw_line(tr["from"], tr["to"], Color(tcol.r, tcol.g, tcol.b, tt), 2.5)
