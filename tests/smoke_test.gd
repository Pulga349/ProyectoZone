extends Node
## Prueba de humo del slice M1 (sin ventana): instancia el sector real y ejercita
## recoger loot, la reacción del acechador a un disparo y la extracción.
## Uso:  godot --headless --fixed-fps 60 --path . res://tests/smoke_test.tscn --quit-after 1200

const WORLD_SCENE := preload("res://scenes/world/sector_test.tscn")

var _world = null
var _frame := 0
var _failures := 0
var _extraction_start_frame := -1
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


func _physics_process(_delta: float) -> void:
	if _finished:
		return
	_frame += 1
	match _frame:
		5:
			var cont: Dictionary = _world.containers[0]
			_world.player.global_position = cont["pos"] + Vector2(10, 0)
			_world.try_interact(_world.player)
			_check(_world.player.inventory.size() == 1 and _world.player.inventory[0] == "vendaje", "recoger loot agrega el ítem al inventario")
			_check(not _world.containers[0]["active"], "el contenedor queda vacío tras recoger")
		7:
			_world._emit_from(_world.player, "pistol", _world.player.global_position)
		9:
			_check(_world.stalker.state == "investigate", "el disparo hace que el acechador investigue")
			var center: Vector2 = _world.extraction_rect.position + _world.extraction_rect.size * 0.5
			_world.player.global_position = center
			_world.player.velocity = Vector2.ZERO
			_extraction_start_frame = _frame
		_:
			if _extraction_start_frame > 0 and _world.extractions_done >= 1:
				_check(_world.player.inventory.size() == 1, "el inventario se conserva al extraer")
				_finish()
				return
	if _extraction_start_frame > 0 and _frame - _extraction_start_frame > 60 * 8:
		_check(false, "la extracción no se completó a tiempo")
		_finish()


func _finish() -> void:
	_finished = true
	if _failures == 0:
		print("SMOKE OK")
	else:
		printerr("SMOKE FALLÓ (%d fallos)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
