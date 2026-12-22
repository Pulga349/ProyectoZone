extends SceneTree
## Pruebas headless de las reglas puras y de los datos.
## Uso:  godot --headless --path . --script res://tests/run_tests.gd
## Código de salida 0 = todo OK, 1 = hubo fallos.

const Perception = preload("res://scripts/shared/perception.gd")
const GridNav = preload("res://scripts/shared/grid_nav.gd")
const CurveMath = preload("res://scripts/shared/curve_math.gd")

var _failures := 0


func _initialize() -> void:
	_test_cone()
	_test_hearing()
	_test_sound_estimation()
	_test_direction()
	_test_grid_nav()
	_test_curve_math()
	_test_weapons()
	_test_stalker_weapon()
	_test_fog_config()
	_test_data_files()
	if _failures == 0:
		print("OK — todas las pruebas pasaron")
	else:
		printerr("FALLARON %d pruebas" % _failures)
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FALLO: " + msg)


func _test_cone() -> void:
	var origin := Vector2.ZERO
	var facing := Vector2.RIGHT
	var half := deg_to_rad(45.0)
	_check(Perception.is_in_cone(origin, facing, Vector2(100, 0), half, 200.0), "objetivo al frente, dentro del cono y del alcance")
	_check(not Perception.is_in_cone(origin, facing, Vector2(300, 0), half, 200.0), "objetivo fuera de alcance")
	_check(not Perception.is_in_cone(origin, facing, Vector2(-100, 0), half, 200.0), "objetivo detrás")
	_check(not Perception.is_in_cone(origin, facing, Vector2(0, 100), half, 200.0), "objetivo a 90°, fuera de un cono de 45°")
	_check(Perception.is_in_cone(origin, facing, Vector2(100, 99), half, 200.0), "objetivo justo dentro del borde del cono")
	_check(Perception.is_in_cone(origin, facing, origin, half, 200.0), "objetivo en el mismo punto")


func _test_hearing() -> void:
	_check(Perception.hears(Vector2.ZERO, Vector2(30, 40), 50.0), "sonido dentro del radio (50 px exactos)")
	_check(not Perception.hears(Vector2.ZERO, Vector2(30, 41), 50.0), "sonido fuera del radio")


func _test_sound_estimation() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var listener := Vector2.ZERO
	# Fuente muy cerca del oyente (10% del radio): error chico.
	for i in 20:
		var est := Perception.estimate_sound(listener, Vector2(100, 0), 1000.0, 0.35, rng)
		_check(est.distance_to(listener) < 115.0, "sonido cercano con poco error")
	# Fuente en el borde del radio: el error puede ser grande, pero acotado.
	var max_err := 0.0
	for i in 200:
		var est2 := Perception.estimate_sound(listener, Vector2(1000, 0), 1000.0, 0.35, rng)
		max_err = maxf(max_err, absf(est2.distance_to(listener) - 1000.0))
	_check(max_err <= 350.0 * 1.05, "error acotado por max_error_ratio")
	_check(max_err > 100.0, "en el borde del radio el error es significativo")
	# Sin RNG devuelve la posición exacta.
	var exact := Perception.estimate_sound(listener, Vector2(500, 0), 1000.0, 0.35, null)
	_check(exact.is_equal_approx(Vector2(500, 0)), "sin RNG la estimación es exacta")


func _test_direction() -> void:
	_check(Perception.direction_name(Vector2.ZERO, Vector2(10, 0)) == "este", "dirección este")
	_check(Perception.direction_name(Vector2.ZERO, Vector2(0, -10)) == "norte", "dirección norte")
	_check(Perception.direction_name(Vector2.ZERO, Vector2(0, 10)) == "sur", "dirección sur")
	_check(Perception.direction_name(Vector2.ZERO, Vector2(-10, 0)) == "oeste", "dirección oeste")


func _test_grid_nav() -> void:
	# Pared vertical con un hueco abajo: la ruta debe rodearla.
	var nav = GridNav.new()
	var walls := [[280, 0, 40, 220]]
	nav.setup(Vector2(600, 300), 20.0, walls, 16.0)
	_check(nav.is_ready(), "la grilla de navegación se inicializa")
	_check(not nav.is_world_point_walkable(Vector2(300, 100)), "una celda dentro de la pared es sólida")
	_check(nav.is_world_point_walkable(Vector2(100, 100)), "una celda libre es transitable")

	var path := nav.find_path(Vector2(100, 100), Vector2(500, 100))
	_check(path.size() > 2, "hay ruta entre dos puntos separados por una pared")
	var detour := false
	for p in path:
		if p.y > 220.0:
			detour = true
	_check(detour, "la ruta rodea la pared por el hueco inferior")

	# Destino dentro de la pared: se aproxima al punto transitable más cercano.
	var snapped := nav.find_path(Vector2(100, 250), Vector2(300, 100))
	_check(not snapped.is_empty(), "un destino dentro de la pared devuelve una ruta parcial")
	var walkable_pt := nav.nearest_walkable_point(Vector2(300, 100))
	_check(nav.is_world_point_walkable(walkable_pt), "nearest_walkable_point ajusta destinos en pared a celda libre")
	_check(nav.nearest_walkable_point(Vector2(100, 100)).is_equal_approx(Vector2(100, 100)), "nearest_walkable_point conserva puntos ya transitables")


func _test_curve_math() -> void:
	var curve := [[0, 1.0], [100, 1.0], [200, 0.2]]
	_check(is_equal_approx(CurveMath.sample(curve, -50.0), 1.0), "curva: antes del primer punto usa el primer valor")
	_check(is_equal_approx(CurveMath.sample(curve, 50.0), 1.0), "curva: tramo plano")
	_check(is_equal_approx(CurveMath.sample(curve, 150.0), 0.6), "curva: interpola linealmente (150 → 0,6)")
	_check(is_equal_approx(CurveMath.sample(curve, 200.0), 0.2), "curva: valor exacto en un nodo")
	_check(is_equal_approx(CurveMath.sample(curve, 900.0), 0.2), "curva: después del último punto usa el último valor")
	_check(is_equal_approx(CurveMath.sample([], 10.0), 1.0), "curva vacía = multiplicador 1")
	var w := {"falloff": [[0, 1.0], [100, 1.0], [140, 0.0]], "recoil_by_distance": [[0, 1.0], [200, 0.5], [400, 0.9]]}
	_check(is_equal_approx(CurveMath.damage_multiplier(w, 120.0), 0.5), "damage_multiplier muestrea falloff")
	_check(is_equal_approx(CurveMath.damage_multiplier(w, 140.0), 0.0), "damage_multiplier llega a 0 al final del alcance")
	_check(is_equal_approx(CurveMath.recoil_multiplier(w, 200.0), 0.5), "recoil_multiplier muestrea recoil_by_distance")
	_check(is_equal_approx(CurveMath.recoil_multiplier({}, 200.0), 1.0), "sin recoil_by_distance el retroceso no se escala")


func _test_weapons() -> void:
	var text := FileAccess.get_file_as_string("res://data/weapons.json")
	var parsed = JSON.parse_string(text)
	_check(typeof(parsed) == TYPE_DICTIONARY, "weapons.json es un objeto JSON válido")
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var np_text := FileAccess.get_file_as_string("res://data/noise_profiles.json")
	var np = JSON.parse_string(np_text)
	for wid in ["pistol", "smg", "rifle"]:
		_check(parsed.has(wid), "existe el arma %s" % wid)
		if not parsed.has(wid):
			continue
		var w: Dictionary = parsed[wid]
		for key in ["damage", "rpm", "magazine", "reserve", "reload_time_s", "range_px", "fire_mode", "spread_base_deg", "recoil_kick_px", "noise_profile", "falloff", "recoil_by_distance", "recover_from_mouse_movement", "mouse_dis_max"]:
			_check(w.has(key), "%s tiene %s" % [wid, key])
		_check(str(w.get("fire_mode", "")) in ["semi", "auto"], "%s tiene un modo de disparo válido" % wid)
		_check(np.has(str(w.get("noise_profile", ""))), "%s tiene perfil de ruido definido" % wid)
		# Curvas de Zero Sievert: ordenadas por distancia, con el alcance del arma.
		var falloff = w.get("falloff", [])
		var rdist = w.get("recoil_by_distance", [])
		_check(falloff is Array and falloff.size() >= 2, "%s tiene curva falloff" % wid)
		_check(rdist is Array and rdist.size() >= 2, "%s tiene curva recoil_by_distance" % wid)
		var ok_falloff := true
		var last_x := -1.0
		for p in falloff:
			if not (p is Array) or p.size() != 2 or float(p[0]) < last_x or float(p[1]) < 0.0:
				ok_falloff = false
			if p is Array and p.size() == 2:
				last_x = float(p[0])
		_check(ok_falloff, "%s: falloff ordenada y con multiplicadores no negativos" % wid)
		if ok_falloff and falloff.size() >= 2:
			_check(is_equal_approx(float(falloff[falloff.size() - 1][0]), float(w.get("range_px", 0.0))), "%s: falloff termina en range_px" % wid)
			_check(is_equal_approx(float(falloff[0][1]), 1.0), "%s: falloff arranca en 1,0 (daño completo de cerca)" % wid)
			_check(float(falloff[falloff.size() - 1][1]) <= 0.001, "%s: falloff cae a 0 al final del alcance" % wid)
		var ok_dist := true
		last_x = -1.0
		for p in rdist:
			if not (p is Array) or p.size() != 2 or float(p[0]) < last_x or float(p[1]) < 0.0:
				ok_dist = false
			if p is Array and p.size() == 2:
				last_x = float(p[0])
		_check(ok_dist, "%s: recoil_by_distance ordenada y positiva" % wid)
		_check(float(w.get("recover_from_mouse_movement", 0.0)) > 0.0, "%s: recover_from_mouse_movement > 0" % wid)
		_check(float(w.get("mouse_dis_max", 0.0)) > 0.0, "%s: mouse_dis_max > 0" % wid)
	# Decisión de diseño: fusil y subfusil automáticos; pistola (y a futuro DMR y
	# sniper) solo semiautomáticas.
	_check(str(parsed.get("rifle", {}).get("fire_mode", "")) == "auto", "el fusil es automático")
	_check(str(parsed.get("smg", {}).get("fire_mode", "")) == "auto", "el subfusil es automático")
	_check(str(parsed.get("pistol", {}).get("fire_mode", "")) == "semi", "la pistola es semiautomática")


func _test_stalker_weapon() -> void:
	var text := FileAccess.get_file_as_string("res://data/tuning.json")
	var parsed = JSON.parse_string(text)
	_check(typeof(parsed) == TYPE_DICTIONARY, "tuning.json es un objeto JSON válido")
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var s: Dictionary = parsed.get("stalker", {})
	for key in ["training", "rotating_angle_deg_per_frame", "reaction_min_s", "reaction_far_s", "reaction_angle_s", "reaction_close_px", "close_reflex_distance_px", "close_reflex_angle_deg", "close_reflex_min_s", "close_reflex_max_s", "distant_reflex_start_px", "distant_reflex_span_px", "distant_reflex_extra_s", "aim_track_lerp", "aim_radius_min_px", "aim_radius_per_shot_px", "aim_radius_max_px", "aim_radius_decay_px_s", "walking_spread_multiplier", "settle_enabled", "settle_min_distance_px", "settle_offset_px", "settle_min_s", "settle_max_s", "settle_expected_multiplier", "settle_expected_window_s", "lead_enabled", "lead_min_fraction", "lead_max_fraction", "lead_smoothing_steps", "lead_max_px", "bullet_speed_px_s", "hit_react_min_s", "hit_react_max_s", "preferred_min_px", "preferred_max_px", "strafe_enabled", "strafe_cooldown_s", "strafe_distance_px", "strafe_seconds", "strafe_pause_s", "relocate_enabled", "relocate_chance", "relocate_cooldown_s", "relocate_distance_min_px", "relocate_angle_min_deg", "relocate_angle_max_deg", "relocate_move_min_s", "relocate_move_max_s", "relocate_stop_px", "abandon_enabled", "abandon_health_ratio", "abandon_recovery_margin", "abandon_distance_px", "abandon_fight_range_ratio", "scan_min_s", "scan_max_s", "scan_hold_s", "scan_angle_deg", "rear_scan_every", "scan_turn_deg_s", "reload_retreat_px", "reload_retreat_speed", "weapon"]:
		_check(s.has(key), "stalker tiene %s" % key)
	var w: Dictionary = s.get("weapon", {})
	for key in ["damage", "rpm", "magazine", "reload_time_s", "range_px", "falloff", "noise_profile", "burst_min_s", "burst_max_s", "burst_pause_min_s", "burst_pause_max_s", "trigger_full_auto_px", "trigger_rounds_min", "trigger_rounds_max", "trigger_pause_min_s", "trigger_pause_max_s"]:
		_check(w.has(key), "stalker.weapon tiene %s" % key)
	var np = JSON.parse_string(FileAccess.get_file_as_string("res://data/noise_profiles.json"))
	_check(np.has(str(w.get("noise_profile", ""))), "stalker.weapon tiene perfil de ruido definido")
	_check(float(s.get("aim_radius_min_px", 0.0)) > 0.0 and float(s.get("aim_radius_max_px", 0.0)) > float(s.get("aim_radius_min_px", 0.0)), "radio de error de la mira coherente (min > 0, max > min)")
	_check(float(s.get("reaction_min_s", 0.0)) > 0.0 and float(s.get("reaction_min_s", 0.0)) < 2.0, "retardo de reflejos razonable")
	_check(float(s.get("preferred_min_px", 0.0)) < float(s.get("preferred_max_px", 0.0)), "banda preferida de distancia coherente")
	_check(float(w.get("trigger_rounds_min", 1)) <= float(w.get("trigger_rounds_max", 0)), "ráfaga por balas coherente (min <= max)")
	_check(str(s.get("training", "")) in ["rookie", "intermediate", "skilled", "expert", "veteran", "master"], "training es un nivel válido")
	_check(float(s.get("close_reflex_min_s", 1.0)) <= float(s.get("close_reflex_max_s", 0.0)), "reflejo cercano coherente (min <= max)")
	_check(float(s.get("distant_reflex_start_px", 0.0)) > float(s.get("close_reflex_distance_px", 0.0)), "reflejo lejano arranca más allá del cercano")
	_check(float(s.get("settle_min_s", 1.0)) <= float(s.get("settle_max_s", 0.0)), "settle coherente (min <= max)")
	_check(float(s.get("settle_offset_px", 0.0)) > 0.0, "settle tiene desvío inicial")
	_check(float(s.get("lead_min_fraction", 1.0)) <= float(s.get("lead_max_fraction", 0.0)) and float(s.get("lead_max_px", 0.0)) > 0.0, "predicción (lead) coherente")
	_check(int(s.get("lead_smoothing_steps", 0)) >= 1, "lead_smoothing_steps >= 1")
	_check(float(s.get("bullet_speed_px_s", 0.0)) > 0.0, "velocidad de bala del lead > 0")
	_check(float(s.get("walking_spread_multiplier", 0.0)) >= 1.0, "multiplicador de dispersión en movimiento >= 1")
	_check(float(s.get("strafe_pause_s", -1.0)) >= 0.0 and float(s.get("strafe_cooldown_s", -1.0)) >= 0.0, "strafe con pausa y cooldown no negativos")
	_check(float(s.get("relocate_angle_min_deg", 0.0)) <= float(s.get("relocate_angle_max_deg", 0.0)), "relocation: ángulo min <= max")
	_check(float(s.get("relocate_move_min_s", 1.0)) <= float(s.get("relocate_move_max_s", 0.0)) and float(s.get("relocate_distance_min_px", 0.0)) > 0.0, "relocation: duración y distancia coherentes")
	_check(float(s.get("relocate_chance", -1.0)) >= 0.0 and float(s.get("relocate_chance", 2.0)) <= 1.0, "relocation: probabilidad en [0, 1]")
	_check(float(s.get("abandon_health_ratio", 0.0)) > 0.0 and float(s.get("abandon_health_ratio", 1.0)) < 1.0 and float(s.get("abandon_recovery_margin", 0.0)) > 0.0, "abandono por vida baja coherente")
	_check(float(s.get("abandon_health_ratio", 1.0)) + float(s.get("abandon_recovery_margin", 0.0)) <= 1.0, "abandono: umbral + margen no supera 1")
	_check(float(s.get("abandon_distance_px", 0.0)) > 0.0 and float(s.get("abandon_fight_range_ratio", 0.0)) >= 1.0, "abandono: distancia y alcance de respuesta coherentes")
	_check(float(s.get("scan_min_s", 1.0)) <= float(s.get("scan_max_s", 0.0)) and float(s.get("scan_hold_s", 0.0)) > 0.0 and float(s.get("scan_angle_deg", 0.0)) > 0.0, "barrido de mirada coherente")
	_check(int(s.get("rear_scan_every", 0)) >= 1, "rear_scan_every >= 1")
	_check(float(w.get("trigger_pause_min_s", 1.0)) <= float(w.get("trigger_pause_max_s", 0.0)), "pausa de ráfaga lejana coherente (min <= max)")


func _test_fog_config() -> void:
	var text := FileAccess.get_file_as_string("res://data/tuning.json")
	var parsed = JSON.parse_string(text)
	_check(typeof(parsed) == TYPE_DICTIONARY, "tuning.json es un objeto JSON válido (niebla)")
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var fog: Dictionary = parsed.get("fog", {})
	_check(fog.has("self_radius_m") and float(fog.get("self_radius_m", 0.0)) > 0.0, "fog.self_radius_m > 0")
	_check(fog.has("alpha") and float(fog.get("alpha", -1.0)) >= 0.0 and float(fog.get("alpha", 2.0)) <= 1.0, "fog.alpha en [0, 1]")
	var col = fog.get("color", [])
	_check(col is Array and col.size() == 3, "fog.color tiene 3 componentes RGB")
	if col is Array and col.size() == 3:
		var ok_col := true
		for c in col:
			if float(c) < 0.0 or float(c) > 1.0:
				ok_col = false
		_check(ok_col, "fog.color en [0, 1]")
	var dbg: Dictionary = parsed.get("debug", {})
	for key in ["show_cones", "show_sound_rings", "show_stalker_state", "show_stalker_path", "show_stalker_aim", "reveal_all"]:
		_check(dbg.has(key), "debug tiene %s" % key)
	_check(dbg.get("reveal_all", null) is bool, "debug.reveal_all es booleano")
	_check(dbg.get("reveal_all", true) == false, "por defecto la niebla está activa (debug.reveal_all = false)")


func _test_data_files() -> void:
	for file_name in ["noise_profiles.json", "items.json", "tuning.json", "zones.json"]:
		var text := FileAccess.get_file_as_string("res://data/" + file_name)
		_check(not text.is_empty(), "data/%s existe y no está vacío" % file_name)
		var parsed = JSON.parse_string(text)
		_check(typeof(parsed) == TYPE_DICTIONARY, "data/%s es un objeto JSON válido" % file_name)
