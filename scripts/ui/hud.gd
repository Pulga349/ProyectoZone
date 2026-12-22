extends CanvasLayer
## HUD de debug del slice M1: vida, arma/municiones, estado, inventario,
## extracción, avisos de sonido, ayuda y flash de daño.

const BAR_WIDTH := 220.0

var _status: Label = null
var _log_label: Label = null
var _help: Label = null
var _prompt: Label = null
var _hp_bg: ColorRect = null
var _hp_fill: ColorRect = null
var _damage_flash: ColorRect = null
var _flash_alpha := 0.0


func _ready() -> void:
	_hp_bg = ColorRect.new()
	_hp_bg.position = Vector2(18, 14)
	_hp_bg.size = Vector2(BAR_WIDTH, 14)
	_hp_bg.color = Color(0.06, 0.07, 0.07, 0.85)
	_hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.position = Vector2(18, 14)
	_hp_fill.size = Vector2(BAR_WIDTH, 14)
	_hp_fill.color = Color(0.30, 0.80, 0.40)
	_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hp_fill)

	_status = _make_label(Vector2(18, 38), Vector2(680, 300), 16)
	_log_label = _make_label(Vector2(18, 560), Vector2(820, 150), 15)
	_help = _make_label(Vector2(880, 14), Vector2(380, 300), 14)
	_help.modulate = Color(1, 1, 1, 0.85)
	_help.text = "WASD: mover · ratón: mover la mira y apuntar\nShift: correr · Ctrl: agachar\n1/2/3: pistola / subfusil / fusil\nClic: disparar · R: recargar\n(mantener: subfusil y fusil)\nE: recoger · H: curar · F: linterna\nF2: alternar mapa chico/grande\nF3: niebla de guerra on/off (debug)\n\nLa mira sigue al cursor por todo el mapa;\ndisparar hace ruido y el retroceso la corre:\nsoltá y mové el ratón para asentarla.\nEl acechador dispara: usá distancia,\ncobertura y arbustos.\nAgachado en un arbusto sos invisible."
	_prompt = _make_label(Vector2(18, 520), Vector2(760, 30), 18)
	_prompt.modulate = Color(0.7, 1.0, 0.7)

	_damage_flash = ColorRect.new()
	_damage_flash.position = Vector2.ZERO
	_damage_flash.size = Vector2(1280, 720)
	_damage_flash.color = Color(0.75, 0.08, 0.08, 0.0)
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_damage_flash)


func _process(delta: float) -> void:
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 1.6)
		var c := _damage_flash.color
		c.a = _flash_alpha
		_damage_flash.color = c


func show_damage_flash() -> void:
	_flash_alpha = 0.32


func set_health(ratio: float) -> void:
	var r := clampf(ratio, 0.0, 1.0)
	_hp_fill.size = Vector2(BAR_WIDTH * r, 14.0)
	if r < 0.3:
		_hp_fill.color = Color(0.90, 0.22, 0.18)
	elif r < 0.6:
		_hp_fill.color = Color(0.95, 0.65, 0.20)
	else:
		_hp_fill.color = Color(0.30, 0.80, 0.40)


func _make_label(pos: Vector2, size: Vector2, font_size: int) -> Label:
	var lbl := Label.new()
	lbl.position = pos
	lbl.size = size
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", Color(0.93, 0.94, 0.9))
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	lbl.add_theme_constant_override("outline_size", 4)
	add_child(lbl)
	return lbl


func set_status(status: String, prompt: String, log_lines: Array) -> void:
	if _status != null:
		_status.text = status
	if _prompt != null:
		_prompt.text = prompt
	if _log_label != null:
		_log_label.text = _join_lines(log_lines)


func _join_lines(lines: Array) -> String:
	var out := ""
	for l in lines:
		if not out.is_empty():
			out += "\n"
		out += str(l)
	return out
