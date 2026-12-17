extends SceneTree
## Pruebas headless de las reglas puras y de los datos.
## Uso:  godot --headless --path . --script res://tests/run_tests.gd
## Código de salida 0 = todo OK, 1 = hubo fallos.

const Perception = preload("res://scripts/shared/perception.gd")
const GridNav = preload("res://scripts/shared/grid_nav.gd")

var _failures := 0


func _initialize() -> void:
	_test_cone()
	_test_hearing()
	_test_sound_estimation()
	_test_direction()
	_test_grid_nav()
	_test_weapons()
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
		for key in ["damage", "rpm", "magazine", "reserve", "reload_time_s", "range_px", "fire_mode", "spread_base_deg", "recoil_kick_px", "noise_profile"]:
			_check(w.has(key), "%s tiene %s" % [wid, key])
		_check(str(w.get("fire_mode", "")) in ["semi", "auto"], "%s tiene un modo de disparo válido" % wid)
		_check(np.has(str(w.get("noise_profile", ""))), "%s tiene perfil de ruido definido" % wid)


func _test_data_files() -> void:
	for file_name in ["noise_profiles.json", "items.json", "tuning.json", "zones.json"]:
		var text := FileAccess.get_file_as_string("res://data/" + file_name)
		_check(not text.is_empty(), "data/%s existe y no está vacío" % file_name)
		var parsed = JSON.parse_string(text)
		_check(typeof(parsed) == TYPE_DICTIONARY, "data/%s es un objeto JSON válido" % file_name)
