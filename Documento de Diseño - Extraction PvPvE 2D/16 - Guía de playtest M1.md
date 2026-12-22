# 16 — Guía de playtest M1

> Objetivo: jugar el slice local y decidir con sensaciones y números qué tunear **antes** de sumar red o features nuevas. El proyecto está en la raíz de `ProyectoZone`; cómo abrirlo y los controles están en su `README.md`.

## 16.1 Antes de jugar

- Abrir el proyecto en Godot (4.4+) y correr con F5. Una partida de prueba dura 2–4 minutos.
- **Auriculares**, si se puede: el sonido es el pilar de atmósfera. Hoy no hay audio final, pero los avisos del HUD y los anillos son la versión de debug de lo que después va a sonar.
- La **niebla de guerra** está activa por defecto: solo ves el cono de visión y un círculo cercano alrededor del jugador; el resto queda tapado. Para volver a **ver todo como antes** (modo debug), poné `debug.reveal_all: true` en `data/tuning.json` o alterná con **F3** en partida (el HUD avisa cuando está desactivada).
- La **mirilla es libre, como un mouse**: el cursor del sistema se oculta y lo reemplaza la cruz, que podés llevar a cualquier punto del mapa (el cono de visión la sigue). **Blanca** = dentro del alcance útil, **ámbar** = caída de daño, **roja** = fuera de alcance o sobre un enemigo visible. Disparar la corre hacia arriba y el retroceso se asienta moviendo el ratón; con la niebla activa no tiñe enemigos ocultos.
- Para juzgar **tensión**, en `data/tuning.json` poner:
  - `debug.show_sound_rings: false` (saca los anillos de debug)
  - `debug.show_stalker_state: false` (el HUD deja de decirte qué está haciendo el acechador)
  - `debug.show_cones: false` (opcional: sin conos dibujados)
  - `debug.reveal_all: true` (opcional: sin niebla, ves todo el mapa como en el modo debug)
- Para **depurar** un problema puntual, volver a `true` lo que haga falta.
- El HUD muestra el estado del acechador; un jugador real no lo vería. Al evaluar tensión, ignorar esa línea (o apagarla con el flag de arriba).

## 16.2 Cinco escenarios (2–4 min cada uno)

| # | Escenario | Qué observar | Qué reportar |
|---|---|---|---|
| **1. Infiltración limpia** | Entrar agachado desde el spawn hasta la zona verde sin disparar ni correr. | ¿Se puede sin que te vea? ¿El agacharse se siente útil o solo lento? ¿Es tenso o aburrido? | Tiempo aproximado, veces que el acechador pasó a investigar/perseguir, y una frase de sensación. |
| **2. Ruido controlado** | Desde lejos, disparar y observar cómo el acechador investiga. | ¿Se entiende de dónde viene el ruido? ¿Investiga el lugar correcto? ¿Da tiempo a rodearlo? | Si el aviso "Oíste disparo a ~X m al …" te sirvió, si el bot llegó cerca o lejos, y si pudiste pasar por otro lado. |
| **3. Huida** | Correr, dejarte ver y escapar. | ¿Se puede romper la persecución? ¿El acechador te alcanza de forma justa? | Si lograste escapar, cuánto tardó en perderte, y si el "te encontró" se sintió merecido o injusto. |
| **4. Loot con riesgo** | Recoger los dos contenedores y extraer. | ¿El ruido de lootear se nota? ¿Vale la pena el riesgo? | Cuántas veces te delató el loot y si volverías a lootear en la misma situación. |
| **5. Extracción** | Mantenerte en la zona verde 5 s con el acechador cerca. | ¿5 s es mucho o poco? ¿La espera es tensa? | Si la espera se sintió tensa, larga o trivial, y qué cambiarías (tiempo, tamaño de zona, ruido de extracción). |

## 16.3 Plantilla de reporte

Copiar, completar y pegar en el chat:

```text
Escenario 1 — Infiltración:
- Sensación:
- Tiempo/resultado:
- Problema principal:

Escenario 2 — Ruido:
- Sensación:
- ¿El bot fue al lugar correcto?:
- Problema principal:

Escenario 3 — Huida:
- Sensación:
- ¿Se puede escapar?:
- Problema principal:

Escenario 4 — Loot:
- Sensación:
- ¿El ruido te delató?:
- Problema principal:

Escenario 5 — Extracción:
- Sensación:
- ¿5 s se sienten bien?:
- Problema principal:

General:
- ¿El mapa es muy grande / chico?:
- ¿Qué fue lo más divertido?:
- ¿Qué fue lo más frustrante?:
- ¿Jugarías otra partida? (sí/no):
```

## 16.4 Perillas y qué cambian

Todo se ajusta en `data/tuning.json` y `data/noise_profiles.json`, sin tocar código.

| Perilla | Valor actual | Qué cambia | Rango sugerido |
|---|---|---|---|
| `player.walk_speed` | 120 | Ritmo base de exploración | 90–150 |
| `player.run_speed` | 200 | Velocidad para huir/cruzar | 160–240 |
| `player.crouch_speed` | 60 | Costo real de ir agachado | 40–80 |
| `player.vision_range_m` | 11 | Cuánto ves hacia adelante | 8–14 |
| `player.vision_half_angle_deg` | 38 | Amplitud del cono (más = ves más a los costados) | 30–50 |
| `fog.self_radius_m` | 1.75 | Radio cercano que percibís alrededor tuyo aunque mires a otro lado | 1–3 |
| `fog.alpha` / `fog.color` | 0.96 / `[0.02, 0.025, 0.03]` | Opacidad y color de la niebla fuera de la visión | 0.85–1.0 |
| `debug.reveal_all` | false | Modo debug "ver todo": sin niebla (también con F3 en partida) | true / false |
| `noise_profiles.walk.radius_m` | 4 | A qué distancia te oyen caminando | 3–6 |
| `noise_profiles.run.radius_m` | 9 | A qué distancia te oyen corriendo | 6–12 |
| `noise_profiles.crouch.radius_m` | 2 | A qué distancia te oyen agachado | 1–3 |
| `noise_profiles.loot.radius_m` | 3 | A qué distancia se oye lootear | 2–5 |
| `noise_profiles.pistol.radius_m` | 28 | A qué distancia se oye un disparo | 20–40 |
| `player.step_interval_s` | 0.75 / 0.50 / 0.32 | Cadencia de pasos por postura (más = menos eventos) | ±30% |
| `stalker.vision_range_px` | 300 | Alcance de visión del bot (32 px = 1 m) | 240–380 |
| `stalker.vision_half_angle_deg` | 32 | Amplitud de su cono | 25–45 |
| `stalker.walk_speed` / `chase_speed` | 70 / 115 | Ritmo de patrulla y de persecución | 60–90 / 100–140 |
| `stalker.investigate_time_s` | 4.0 | Cuánto revisa un ruido antes de volver | 2–6 |
| `stalker.lose_sight_time_s` | 2.5 | Cuánto sigue persiguiendo sin verte | 1.5–4 |
| `stalker.max_health` | 100 | Vida del bot (cuántos disparos aguanta) | 60–150 |
| `stalker.reaction_min_s` / `reaction_far_s` / `reaction_angle_s` | 0.33 / 0.25 / 0.17 | Retardo antes del primer disparo (base + extra por distancia + extra por ángulo) | 0.15–0.50 / 0–0.4 / 0–0.25 |
| `stalker.close_reflex_*` / `distant_reflex_*` | 80 px / 60° / 0.10–0.16 s; 180→420 px / +0.30 s | Reflejo cercano (pegado y de frente) y extra de reflejos lejanos | — |
| `stalker.training` | `skilled` | Fija la fracción de predicción (`lead`): 0.2 rookie → 0.8 master (skilled 0.44) | rookie–master |
| `stalker.lead_*` / `bullet_speed_px_s` | true / 0.2–0.8 / 4 pasos / 24 px / 1400 | Predicción de movimiento del jugador: fracción, suavizado, tope y velocidad de bala | 12–36 px / 1000–2000 |
| `stalker.settle_*` | true / 96 px / 8 px / 0.15–0.30 s | Desvío inicial perpendicular de la mira y tiempo de cierre tras los reflejos | 4–14 px / 0.10–0.45 s |
| `stalker.aim_track_lerp` | 0.07 | Con qué rapidez su mira sigue al jugador (más = más letal) | 0.04–0.12 |
| `stalker.aim_radius_min_px` / `aim_radius_max_px` | 16 / 32 | Radio del círculo de error de su mira (dispersión) | 10–22 / 22–48 |
| `stalker.aim_radius_per_shot_px` / `aim_radius_decay_px_s` | 2.5 / 20 | Cuánto se abre por disparo y cuánto se cierra en las pausas | 1.5–4 / 12–35 |
| `stalker.walking_spread_multiplier` | 1.5 | Multiplicador del círculo de error cuando el bot se mueve | 1.0–2.0 |
| `stalker.hit_react_min_s` / `hit_react_max_s` | 0.25 / 0.40 | Cuánto tarda en reaccionar si le disparás por la espalda | 0.10–0.50 |
| `stalker.preferred_min_px` / `preferred_max_px` | 90 / 220 | Banda de distancia que intenta mantener (retrocede/avanza) | 60–120 / 170–300 |
| `stalker.strafe_enabled` / `strafe_distance_px` / `strafe_seconds` / `strafe_pause_s` / `strafe_cooldown_s` | true / 40 / 1.25 / 0.25 / 1.25 | Strafe perpendicular dentro de la banda (recorrido, duración, pausa y cooldown) | — / 20–70 / 0.8–1.6 / 0.1–0.4 / 1.0–3.0 |
| `stalker.relocate_enabled` / `relocate_chance` / `relocate_cooldown_s` | true / 0.6 / 2.0 | Reubicación tras una ráfaga: probabilidad y cooldown entre reubicaciones | 0.3–1.0 / 1–4 s |
| `stalker.relocate_angle_min_deg` / `max_deg` / `relocate_distance_min_px` / `relocate_move_min_s` / `max_s` | 65 / 135 / 96 / 3.0 / 4.0 | Nuevo ángulo alrededor del jugador, recorrido mínimo y ventana de movimiento | — |
| `stalker.abandon_enabled` / `abandon_health_ratio` / `abandon_recovery_margin` | true / 0.3 / 0.1 | Vida baja: huye por debajo del 30 % y vuelve a pelear sobre 40 % | 0.2–0.4 / 0.05–0.2 |
| `stalker.abandon_distance_px` / `abandon_fight_range_ratio` | 192 / 1.3 | Tramo de huida y alcance (× `range_px`) al que responde disparando | 120–260 / 1.0–1.5 |
| `stalker.scan_min_s` / `scan_max_s` / `scan_hold_s` / `scan_angle_deg` / `rear_scan_every` / `scan_turn_deg_s` | 0.45 / 0.8 / 0.45 / 110 / 3 / 300 | Barrido de mirada en reposo: intervalo, duración y amplitud del vistazo, frecuencia del vistazo hacia atrás y velocidad de giro | — |
| `stalker.rotating_angle_deg_per_frame` | 7 | Giro máximo por frame a 60 Hz (skilled); 180° en ~0.43 s | 4–12 |
| `stalker.reload_retreat_px` / `reload_retreat_speed` | 160 / 95 | Si te tiene cerca mientras recarga, retrocede | 100–220 / 70–130 |
| `stalker.weapon.damage` / `rpm` / `magazine` / `reload_time_s` | 8 / 600 / 20 / 1.8 | Arma del bot (subfusil) | 5–12 / 450–750 / 12–30 / 1.4–2.4 |
| `stalker.weapon.range_px` / `falloff` | 360 / `0:1, 200:1, 300:0.6, 360:0.3` | Alcance y caída de daño de su subfusil | 280–420 |
| `stalker.weapon.burst_*` / `trigger_*` | 0.35–0.65 s / 6–10 balas / 0.08–0.15 s | Duración y pausas de las ráfagas (cerca por tiempo, lejos por balas) | ±40 % |
| `stalker.max_pursuit_distance_px` | 640 | Hasta dónde persigue sin verte desde su spawn | 400–900 |
| `player.max_health` | 100 | Vida máxima | 80–120 |
| `player.heal_amount` | 35 | Curación por Vendaje | 20–50 |
| `extraction.hold_time_s` | 5.0 | Segundos expuesto en la zona verde | 3–8 |
| `sound.max_error_ratio` | 0.35 | Error de la posición estimada de un sonido | 0.20–0.50 |

> Armas del jugador (daño, curvas `falloff` y `recoil_by_distance`, retroceso y recuperación con el ratón) se ajustan aparte en `data/weapons.json`; el arma y las perillas de IA del acechador en `data/tuning.json` → `stalker`. Detalle completo en [[17 - Vida, armas y retroceso]].

> **Ojo con el escenario 3 (Huida):** el acechador ahora **dispara a distancia** (subfusil, ráfagas, ~8 de daño por bala). Ya no hace falta que te alcance para lastimarte: usá cobertura, cortá la línea de vista y rompé el cono. Si querés evaluar el combate aparte, mirá si sus ráfagas se sienten justas (retardo inicial, dispersión, pausas) o si pega demasiado.

## 16.5 Qué no tocar todavía

- No sumar features nuevas (audio final, linterna funcional, daño, red) hasta cerrar esta pasada.
- No perseguir arte: los polígonos alcanzan para juzgar el loop.
- No cambiar el mapa ni agregar zonas: primero entender este sector.

## 16.6 Criterio para pasar a M2

Tres partidas seguidas en las que:

1. Se entienda **por qué** el acechador te vio u oyó (sin mirar el HUD de debug).
2. Exista al menos **una situación tensa** que den ganas de repetir.
3. El sigilo y el ruido se sientan como una decisión, no como una lotería.

Si eso se cumple, seguimos con el servidor headless y los 2 clientes en localhost.

---
**Navegación:** [[README|Índice]] · Anterior: [[15 - Punto de partida técnico]]
