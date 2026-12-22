extends RefCounted
## Evaluación de curvas [distancia_px, multiplicador] tomadas de Zero Sievert
## (`eff_range` y `eff_range_recoil` de weapon_glance_stat.json).
## Las curvas viven en data/weapons.json y se muestrean con interpolación lineal:
## fuera del rango definido se usa el primer o el último valor.

static func sample(points: Array, x: float) -> float:
	if points.is_empty():
		return 1.0
	var first: Array = points[0]
	if x <= float(first[0]):
		return float(first[1])
	for i in range(1, points.size()):
		var a: Array = points[i - 1]
		var b: Array = points[i]
		var x0 := float(a[0])
		var x1 := float(b[0])
		if x <= x1:
			var t := 0.0 if x1 <= x0 else (x - x0) / (x1 - x0)
			return lerpf(float(a[1]), float(b[1]), t)
	var last: Array = points[points.size() - 1]
	return float(last[1])


## Multiplicador de daño según la distancia recorrida por la bala.
static func damage_multiplier(weapon: Dictionary, distance_px: float) -> float:
	return clampf(sample(weapon.get("falloff", []), distance_px), 0.0, 2.0)


## Multiplicador de retroceso según la distancia del cursor al personaje
## (equivalente top-down de `eff_range_recoil`: cómo cambia el retroceso con
## la distancia a la que estás apuntando).
static func recoil_multiplier(weapon: Dictionary, aim_distance_px: float) -> float:
	if not weapon.has("recoil_by_distance"):
		return 1.0
	return maxf(sample(weapon.get("recoil_by_distance", []), aim_distance_px), 0.0)
