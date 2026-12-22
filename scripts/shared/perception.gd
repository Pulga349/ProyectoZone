extends RefCounted
## Reglas puras de percepción (sin nodos ni física).
## Se usan igual en el slice local y, más adelante, en el servidor headless.
## Nota: se accede con preload ("const Perception = preload(...)") para no
## depender del caché de class_name de Godot.

## ¿El objetivo cae dentro del cono (ángulo medio y alcance) mirando desde "facing"?
static func is_in_cone(origin: Vector2, facing: Vector2, target: Vector2, half_angle_rad: float, range_px: float) -> bool:
	var to_target := target - origin
	var dist := to_target.length()
	if dist > range_px:
		return false
	if dist < 0.001:
		return true
	if facing.length_squared() < 0.0001:
		return true
	var dir := to_target / dist
	var f := facing.normalized()
	return f.dot(dir) >= cos(half_angle_rad)


## ¿El sonido (radio fijo) llega al oyente?
static func hears(listener_pos: Vector2, source_pos: Vector2, radius_px: float) -> bool:
	return listener_pos.distance_to(source_pos) <= radius_px


## Línea de vista libre entre dos puntos contra la máscara de oclusores (paredes).
static func has_line_of_sight(space_state: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2, occluder_mask: int) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, occluder_mask)
	var hit := space_state.intersect_ray(query)
	return hit.is_empty()


## Punto donde termina un rayo de visión: impacto contra pared o alcance máximo.
static func _vision_ray_point(space_state: PhysicsDirectSpaceState2D, origin: Vector2, angle: float, max_dist: float, occluder_mask: int) -> Vector2:
	var target := origin + Vector2.from_angle(angle) * max_dist
	var query := PhysicsRayQueryParameters2D.create(origin, target, occluder_mask)
	var hit := space_state.intersect_ray(query)
	if hit.is_empty():
		return target
	return hit.position


## Polígono de visibilidad en estrella alrededor de "origin" (coordenadas de mundo).
## Dentro del cono (facing ± half_angle_rad) ve hasta "range_px"; fuera del cono
## solo percibe un círculo inmediato de "self_radius_px". Ambos topados por paredes.
## Los vértices salen en orden angular creciente (barrido antihorario): sirven para
## dibujar el cono de debug y para recortar la niebla de guerra.
static func visibility_polygon(space_state: PhysicsDirectSpaceState2D, origin: Vector2, facing: Vector2, half_angle_rad: float, range_px: float, self_radius_px: float, cone_rays: int, back_rays: int, occluder_mask: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if cone_rays < 1:
		return pts
	var base_angle := facing.angle() if facing.length_squared() > 0.0001 else 0.0
	for i in cone_rays + 1:
		var t := float(i) / float(cone_rays)
		var a := base_angle - half_angle_rad + (2.0 * half_angle_rad) * t
		pts.append(_vision_ray_point(space_state, origin, a, range_px, occluder_mask))
	var back_span := TAU - 2.0 * half_angle_rad
	if back_rays > 0 and back_span > 0.0001:
		var back_step := back_span / float(back_rays + 1)
		for j in range(1, back_rays + 1):
			var a2 := base_angle + half_angle_rad + back_step * float(j)
			pts.append(_vision_ray_point(space_state, origin, a2, self_radius_px, occluder_mask))
	return pts


## Posición estimada de un sonido para quien lo oye.
## La dirección es la real, pero se le agrega un error que crece con la distancia
## dentro del radio audible (0 = precisión total, max_error_ratio = error máximo).
## Con rng == null devuelve la posición exacta (útil para pruebas deterministas).
static func estimate_sound(listener_pos: Vector2, source_pos: Vector2, radius_px: float, max_error_ratio: float, rng: RandomNumberGenerator = null) -> Vector2:
	var to_source := source_pos - listener_pos
	var dist := to_source.length()
	if dist < 0.001 or radius_px <= 0.0:
		return source_pos
	var ratio: float = clampf(dist / radius_px, 0.0, 1.0)
	var spread: float = ratio * max_error_ratio
	var angle_offset := 0.0
	var dist_factor := 1.0
	if rng != null:
		angle_offset = rng.randf_range(-spread, spread) * PI
		dist_factor = 1.0 + rng.randf_range(-spread, spread)
	return listener_pos + to_source.rotated(angle_offset) * dist_factor


## Nombre legible de la dirección (8 puntos cardinales; -Y = norte).
static func direction_name(from: Vector2, to: Vector2) -> String:
	var d := to - from
	if d.length() < 0.001:
		return "acá"
	var a := d.angle()
	var idx := int(round(a / (PI / 4.0)))
	idx = ((idx % 8) + 8) % 8
	var names := ["este", "sudeste", "sur", "sudoeste", "oeste", "noroeste", "norte", "noreste"]
	return names[idx]
