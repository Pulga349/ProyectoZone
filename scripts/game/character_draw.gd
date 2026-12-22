extends RefCounted
## Renderizado 3/4 top-down compartido para personajes (jugador y acechador).
## Mantiene el origen en los pies (0, 0) para conservar colisiones, raycasts y Y-sort.

const DrawProxy = preload("res://scripts/game/draw_proxy.gd")


## Dibuja sombra en el piso, mochila, cuerpo con postura, arma y cabeza en vista 3/4.
## `opts` espera: facing (Vector2), body_color (Color), pack_color (Color),
## head_color (Color), alpha (float), crouched (bool), weapon_length (float),
## weapon_width (float), walk_phase (float), moving (bool).
static func draw_character(canvas: CanvasItem, opts: Dictionary) -> void:
	var facing: Vector2 = opts.get("facing", Vector2.RIGHT)
	if facing.length_squared() < 0.0001:
		facing = Vector2.RIGHT
	else:
		facing = facing.normalized()

	var alpha: float = float(opts.get("alpha", 1.0))
	var crouched: bool = bool(opts.get("crouched", false))
	var moving: bool = bool(opts.get("moving", false))
	var walk_phase: float = float(opts.get("walk_phase", 0.0))

	var body_col: Color = opts.get("body_color", Color(0.8, 0.7, 0.3))
	var vest_col: Color = opts.get("vest_color", body_col.darkened(0.28))
	var pack_col: Color = opts.get("pack_color", Color(0.28, 0.30, 0.24))
	var head_col: Color = opts.get("head_color", Color(0.86, 0.74, 0.60))
	var helmet_col: Color = opts.get("helmet_color", body_col.darkened(0.35))
	body_col.a *= alpha
	vest_col.a *= alpha
	pack_col.a *= alpha
	head_col.a *= alpha
	helmet_col.a *= alpha

	var crouch_drop := 4.5 if crouched else 0.0
	var bob := absf(sin(walk_phase)) * (1.2 if crouched else 2.2) if moving else 0.0
	var side := facing.orthogonal()

	# Sombra proyectada en el piso bajo los pies.
	DrawProxy.fill_ellipse(canvas, Vector2(1.5, 4.0), Vector2(12.5, 6.5), Color(0.0, 0.0, 0.0, 0.36 * alpha))

	# Botas / pies con leve paso alternado.
	var step_offset := sin(walk_phase) * 3.0 if moving else 0.0
	var foot_col := Color(0.14, 0.13, 0.12, alpha)
	var left_foot := side * -4.2 + facing * step_offset + Vector2(0.0, 2.0)
	var right_foot := side * 4.2 - facing * step_offset + Vector2(0.0, 2.0)
	canvas.draw_circle(left_foot, 3.0, foot_col)
	canvas.draw_circle(right_foot, 3.0, foot_col)

	var torso_center := Vector2(0.0, -7.0 + crouch_drop - bob)
	var head_center := Vector2(0.0, -15.5 + crouch_drop * 1.15 - bob) + facing * 1.5

	# Mochila detrás del torso (si mira hacia arriba se dibuja después del torso).
	var pack_pos := torso_center - facing * 6.5 + Vector2(0.0, -1.5)
	var facing_up := facing.y < -0.25
	if not facing_up:
		_draw_backpack(canvas, pack_pos, side, pack_col)

	# Torso + hombros en perspectiva 3/4.
	var torso_radii := Vector2(10.5, 7.5 if crouched else 9.0)
	DrawProxy.fill_ellipse(canvas, torso_center, torso_radii, body_col)
	DrawProxy.fill_ellipse(canvas, torso_center + Vector2(0.0, -1.0), torso_radii * 0.72, vest_col)

	if facing_up:
		_draw_backpack(canvas, pack_pos, side, pack_col)

	# Arma proyectada desde el hombro/pecho en dirección de apuntado.
	var w_len := float(opts.get("weapon_length", 22.0))
	var w_width := float(opts.get("weapon_width", 3.6))
	var gun_origin := torso_center + side * 3.5 + facing * 4.0
	var gun_tip := gun_origin + facing * w_len
	canvas.draw_line(gun_origin, gun_tip, Color(0.10, 0.10, 0.11, alpha), w_width)
	canvas.draw_line(gun_origin, gun_origin + facing * (w_len * 0.45), Color(0.24, 0.24, 0.26, alpha), w_width * 0.7)

	# Cabeza y casco/capucha arriba del torso.
	canvas.draw_circle(head_center, 6.2, head_col)
	canvas.draw_arc(head_center, 6.2, 0.0, TAU, 16, Color(0.08, 0.08, 0.08, 0.7 * alpha), 1.2)
	# Casco/gorra cubriendo la mitad superior/trasera de la cabeza.
	var cap_pts := PackedVector2Array()
	var back_angle := (-facing).angle()
	for i in 9:
		var a := back_angle - PI * 0.65 + (PI * 1.3) * (float(i) / 8.0)
		cap_pts.append(head_center + Vector2.from_angle(a) * 6.5)
	cap_pts.append(head_center)
	canvas.draw_colored_polygon(cap_pts, helmet_col)


static func _draw_backpack(canvas: CanvasItem, center: Vector2, side: Vector2, col: Color) -> void:
	var pts := PackedVector2Array([
		center - side * 5.0 + Vector2(0, -4.5),
		center + side * 5.0 + Vector2(0, -4.5),
		center + side * 5.5 + Vector2(0, 4.5),
		center - side * 5.5 + Vector2(0, 4.5),
	])
	canvas.draw_colored_polygon(pts, col)
