extends Node
## Autoload "GameData": carga los JSON de data/ y expone consultas simples.
## Cambiar radios, velocidades o ítems = editar data/*.json, sin tocar código.

const DATA_DIR := "res://data/"
const KIND_LABELS := {
	"footstep": "pasos",
	"fumble": "ruido de loot",
	"gunshot": "disparo",
}

var noise_profiles: Dictionary = {}
var items: Dictionary = {}
var weapons: Dictionary = {}
var tuning: Dictionary = {}
var zones: Dictionary = {}
var px_per_meter: float = 32.0


func _ready() -> void:
	noise_profiles = _load_json("noise_profiles.json")
	items = _load_json("items.json")
	weapons = _load_json("weapons.json")
	tuning = _load_json("tuning.json")
	zones = _load_json("zones.json")
	px_per_meter = float(tuning.get("px_per_meter", 32.0))


func _load_json(file_name: String) -> Dictionary:
	var path := DATA_DIR + file_name
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("GameData: no se pudo leer %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GameData: JSON inválido en %s" % path)
		return {}
	return parsed


func noise_radius_px(profile: String) -> float:
	var p: Dictionary = noise_profiles.get(profile, {})
	return float(p.get("radius_m", 0.0)) * px_per_meter


func noise_kind(profile: String) -> String:
	var p: Dictionary = noise_profiles.get(profile, {})
	return str(p.get("kind", "unknown"))


func noise_text(profile: String) -> String:
	var kind := noise_kind(profile)
	return str(KIND_LABELS.get(kind, kind))


func item_name(item_id: String) -> String:
	var it: Dictionary = items.get(item_id, {})
	return str(it.get("name", item_id))


func weapon(weapon_id: String) -> Dictionary:
	return weapons.get(weapon_id, {})
