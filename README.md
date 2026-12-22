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
| Ratón | Mover la mirilla libre por todo el mapa y apuntar (el cursor del sistema se oculta) |
| Shift | Correr (ruidoso) |
| Ctrl | Agacharse (silencioso; dentro de un arbusto te oculta) |
| 1 / 2 / 3 | Pistola / Subfusil / Fusil |
| Clic izquierdo | Disparar (mantener en subfusil y fusil) |
| R | Recargar |
| H | Curar con Vendaje |
| E | Recoger loot del contenedor cercano |
| F | Linterna (solo indicador visual en M1) |
| F2 | Alternar mapa chico / grande |
| F3 | Niebla de guerra on/off (modo debug: ver todo) |

## Qué demuestra este slice

- **Niebla de guerra:** el mundo (piso, paredes, arbustos, loot, jugador y acechadores) solo se ve dentro del **cono de visión** del jugador —con oclusión por paredes— más un círculo cercano de 1,75 m (56 px); lo que queda fuera se tapa con niebla. La mira, los marcadores de sonido percibido y el HUD quedan por encima. En **modo debug** (F3 en partida o `debug.reveal_all: true` en `data/tuning.json`) se ve todo como antes.
- **Mirilla libre estilo Zero Sievert:** la mira sigue al cursor por **todo el mapa** (sin el tope de 180 px alrededor del jugador); el disparo va del jugador a la mira y el cono de visión apunta hacia ella. El retroceso **corre la mira respecto del cursor** (se compensa moviendo el ratón) y al soltar vuelve sola. El color indica alcance: blanca dentro del rango útil, ámbar en la caída de daño y roja pasada la caída máxima o sobre un enemigo hostil **visible** (con niebla activa no delata enemigos ocultos). El cursor del sistema se oculta y queda confinado a la ventana.
- **Visión:** cono con oclusión por paredes (abanico de raycast), dibujado para el jugador y para el acechador.
- **Sonido:** cada acción emite un evento con radio fijo (`data/noise_profiles.json`); se dibuja el anillo real y, para quien lo oye, una estimación imprecisa (dirección real + error que crece con la distancia).
- **Sigilo:** agachado dentro de un arbusto el jugador es invisible para el acechador.
- **Acechador bot:** patrulla, investiga ruidos que le llegan y, si te ve, entra en combate; navega alrededor de las paredes con A* (grilla construida desde `zones.json`). Es un **NPC armado con subfusil** que replica la IA de Zero Sievert (`ai_profiles.json` perfil `hunter` + `npc_preset.json` `hunter_skilled` + override `_weapons.smg`): reflejos por distancia/ángulo con reflejo cercano (0,10–0,16 s) y extra lejano (+0,30 s), settle inicial de 8 px que cierra tras los reflejos en 0,15–0,30 s, lead (predicción 0,44 del tiempo de vuelo, tope 24 px), mira con retraso, círculo de error 16→32 px con ×1,5 en movimiento, ráfagas cerca por tiempo y lejos por 6–10 balas con pausa 0,08–0,15 s, recarga retrocediendo si estás cerca, strafe de 40 px en 1,25 s con pausa 0,25 s y cooldown 1,25 s, reubicación tras ráfaga (65–135°, ≥96 px, 3–4 s, cooldown 2 s), abandono por vida baja (<30 % huye; vuelve sobre 40 %), giro limitado a 7°/frame, barrido de mirada en reposo y reacción al ser herido. Si te mata, volvés al inicio (en M1 no se pierde nada).
- **Loot y extracción:** dos contenedores, inventario simple y zona verde que asegura lo llevado tras mantenerte 5 s adentro.
- **Vida y combate:** 100 HP, curación con Vendaje, y tres armas con cargador, reserva, recarga y daño: pistola semiautomática (320 rpm), subfusil automático (760 rpm, 30 balas) y fusil automático (600 rpm, 30 de daño, 20 balas, trepada fuerte y persistente). DMR y sniper quedan como futuras armas solo semiautomáticas.
- **Retroceso con feel (curvas de Zero Sievert):** subida acumulada con tope, retroceso que cambia según la distancia de la mira (`recoil_by_distance`), caída de daño por distancia (`falloff`), bloom del cono, shake de cámara y recuperación distinta por arma que se acelera moviendo el ratón (`recover_from_mouse_movement`); la mira se abre y se cierra sola.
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
  shared/perception.gd     # reglas puras: cono, oído, error de sonido, direcciones, polígono de visibilidad
  shared/grid_nav.gd       # navegación A* en grilla desde las paredes
  shared/curve_math.gd     # muestreo de curvas [px, multiplicador] de armas (falloff, recoil)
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

# Combate: daño del disparo, retroceso, vida, curación, ataque a distancia del bot y muerte
godot --headless --fixed-fps 60 --path . res://tests/combat_smoke_test.tscn --quit-after 600

# Fuego automático: el subfusil dispara en ráfaga al mantener el clic y el retroceso mueve la mira
godot --headless --fixed-fps 60 --path . res://tests/auto_fire_test.tscn --quit-after 600

# Fusil automático: ráfaga a 600 rpm, subida fuerte y persistente con tope, y recuperación lenta
godot --headless --fixed-fps 60 --path . res://tests/rifle_recoil_test.tscn --quit-after 600

# Curvas de Zero Sievert: daño por distancia, retroceso según distancia de la mira y recuperación moviendo el ratón
godot --headless --fixed-fps 60 --path . res://tests/weapon_zs_test.tscn --quit-after 600

# IA del acechador armado: reflejos, mira con retraso, círculo de error, ráfagas, recarga y reacción al golpe
godot --headless --fixed-fps 60 --path . res://tests/ai_zs_test.tscn --quit-after 1200

# Tácticas de tiro ZS: reflejo cercano/lejano, settle, lead, dispersión en movimiento, giro limitado y barrido de mirada
godot --headless --fixed-fps 60 --path . res://tests/ai_tactics_test.tscn --quit-after 600

# Tácticas de movimiento ZS: ráfaga lejana 6–10 balas, strafe con pausa/cooldown, relocation y abandono por vida baja
godot --headless --fixed-fps 60 --path . res://tests/ai_moves_test.tscn --quit-after 2400

# Niebla de guerra: polígono de visibilidad (cono + círculo cercano con paredes), capas, toggle F3 y debug.reveal_all
godot --headless --fixed-fps 60 --path . res://tests/fog_of_war_test.tscn --quit-after 300

# Mirilla libre: sigue al ratón por todo el mapa, se limita al sector, dispara hacia ella, retroceso y colores
godot --headless --fixed-fps 60 --path . res://tests/reticle_test.tscn --quit-after 300
```

## Siguientes pasos (M1 → M2)

- Tunear en `data/` velocidades, radios y visión jugando el slice.
- Agregar arte provisional (o mantener polígonos) y game feel de cámara/sonido.
- Recién cuando el slice sea divertido: separar `scripts/server` y `scripts/client`, servidor headless con ENet y mover la percepción tal cual al servidor.
- Ideas para probar en el slice: esconderse en arbustos, tirar un disparo para atraer al acechador y cruzar por otro lado, lootear agachado vs. corriendo.
- Guía de playtest con escenarios y perillas de tuning: `Documento de Diseño - Extraction PvPvE 2D/16 - Guía de playtest M1.md`.
- Vida, armas y modelo de retroceso: `Documento de Diseño - Extraction PvPvE 2D/17 - Vida, armas y retroceso.md`.
