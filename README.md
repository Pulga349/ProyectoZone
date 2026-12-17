# ProyectoZone — Prototipo M1 (slice local de un sector)

Esqueleto jugable del prototipo descrito en `Documento de Diseño - Extraction PvPvE 2D/15 - Punto de partida técnico.md`.
Un solo mapa local, sin red todavía: sirve para probar **movimiento, sigilo, visión, sonido y extracción** y ver si el loop es divertido antes de escribir el servidor.

## Abrir

1. Instalar **Godot 4.4 o superior** (versión estándar, no hace falta .NET).
2. Abrir Godot → *Import* → seleccionar `project.godot` de esta carpeta.
3. F5 para correr. La escena principal es `scenes/world/sector_test.tscn`.

## Controles

| Tecla | Acción |
|---|---|
| WASD / flechas | Moverse |
| Ratón | Apuntar (dirección del cono de visión) |
| Shift | Correr (ruidoso) |
| Ctrl | Agacharse (silencioso; dentro de un arbusto te oculta) |
| 1 / 2 / 3 | Pistola / Subfusil / Fusil |
| Clic izquierdo | Disparar (mantener en el subfusil) |
| R | Recargar |
| H | Curar con Vendaje |
| E | Recoger loot del contenedor cercano |
| F | Linterna (solo indicador visual en M1) |

## Qué demuestra este slice

- **Visión:** cono con oclusión por paredes (abanico de raycast), dibujado para el jugador y para el acechador.
- **Sonido:** cada acción emite un evento con radio fijo (`data/noise_profiles.json`); se dibuja el anillo real y, para quien lo oye, una estimación imprecisa (dirección real + error que crece con la distancia).
- **Sigilo:** agachado dentro de un arbusto el jugador es invisible para el acechador.
- **Acechador bot:** patrulla, investiga ruidos que le llegan y persigue si te ve; navega alrededor de las paredes con A* (grilla construida desde `zones.json`) y si te alcanza, volvés al inicio (en M1 no se pierde nada).
- **Loot y extracción:** dos contenedores, inventario simple y zona verde que asegura lo llevado tras mantenerte 5 s adentro.
- **Vida y combate:** 100 HP, ataque cuerpo a cuerpo del acechador, curación con Vendaje, y tres armas con cargador, reserva, recarga y daño (pistola, subfusil, fusil).
- **Retroceso con feel:** subida acumulada con tope, bloom del cono, shake de cámara y recuperación distinta por arma; la mira se abre y se cierra sola.
- **HUD de debug:** vida, arma/municiones, estado, postura, inventario, estado del acechador y avisos de lo que oíste.

## Estructura

```text
project.godot
data/                      # todo lo tuneable, sin tocar código
  noise_profiles.json      # radios de ruido por acción y arma
  items.json               # ítems y modificadores
  weapons.json             # daño, cadencia, cargador, retroceso y spread por arma
  tuning.json              # velocidades, visión, vida, tiempos, debug
  zones.json               # paredes, arbustos, loot, extracción, patrulla
scenes/
  world/sector_test.tscn   # escena principal
  entities/player.tscn
  entities/stalker.tscn
scripts/
  shared/perception.gd     # reglas puras: cono, oído, error de sonido, direcciones
  shared/grid_nav.gd       # navegación A* en grilla desde las paredes
  shared/game_data.gd      # autoload que carga data/*.json
  game/world.gd            # sector, ruido, loot, extracción, HUD
  game/player.gd           # jugador local
  game/stalker.gd          # bot de prueba
  ui/hud.gd
tests/run_tests.gd         # pruebas headless de reglas y datos
```

## Pruebas headless

Probadas con Godot 4.8. Código de salida 0 = todo OK.

```powershell
# Reglas puras (cono, oído, error de sonido, direcciones) y validez de los JSON
godot --headless --path . --script res://tests/run_tests.gd

# Prueba de humo: corre el sector real y ejercita loot, reacción al disparo y extracción
godot --headless --fixed-fps 60 --path . res://tests/smoke_test.tscn --quit-after 1200

# Navegación: el acechador debe rodear una pared para llegar a un objetivo del otro lado
godot --headless --fixed-fps 60 --path . res://tests/nav_smoke_test.tscn --quit-after 1500

# Combate: daño del disparo, retroceso, vida, curación, ataque del bot y muerte
godot --headless --fixed-fps 60 --path . res://tests/combat_smoke_test.tscn --quit-after 600

# Fuego automático: el subfusil dispara en ráfaga al mantener el clic y el retroceso mueve la mira
godot --headless --fixed-fps 60 --path . res://tests/auto_fire_test.tscn --quit-after 600

# Fusil: patea fuerte, acumula subida entre disparos y la mira vuelve sola
godot --headless --fixed-fps 60 --path . res://tests/rifle_recoil_test.tscn --quit-after 600
```

## Siguientes pasos (M1 → M2)

- Tunear en `data/` velocidades, radios y visión jugando el slice.
- Agregar arte provisional (o mantener polígonos) y game feel de cámara/sonido.
- Recién cuando el slice sea divertido: separar `scripts/server` y `scripts/client`, servidor headless con ENet y mover la percepción tal cual al servidor.
- Ideas para probar en el slice: esconderse en arbustos, tirar un disparo para atraer al acechador y cruzar por otro lado, lootear agachado vs. corriendo.
- Guía de playtest con escenarios y perillas de tuning: `Documento de Diseño - Extraction PvPvE 2D/16 - Guía de playtest M1.md`.
- Vida, armas y modelo de retroceso: `Documento de Diseño - Extraction PvPvE 2D/17 - Vida, armas y retroceso.md`.
