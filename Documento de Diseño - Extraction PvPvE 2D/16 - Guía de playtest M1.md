# 16 — Guía de playtest M1

> Objetivo: jugar el slice local y decidir con sensaciones y números qué tunear **antes** de sumar red o features nuevas. El proyecto está en la raíz de `ProyectoZone`; cómo abrirlo y los controles están en su `README.md`.

## 16.1 Antes de jugar

- Abrir el proyecto en Godot (4.4+) y correr con F5. Una partida de prueba dura 2–4 minutos.
- **Auriculares**, si se puede: el sonido es el pilar de atmósfera. Hoy no hay audio final, pero los avisos del HUD y los anillos son la versión de debug de lo que después va a sonar.
- Para juzgar **tensión**, en `data/tuning.json` poner:
  - `debug.show_sound_rings: false` (saca los anillos de debug)
  - `debug.show_stalker_state: false` (el HUD deja de decirte qué está haciendo el acechador)
  - `debug.show_cones: false` (opcional: sin conos dibujados)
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
| `stalker.attack_range_px` | 48 | Distancia a la que ataca cuerpo a cuerpo | 36–60 |
| `stalker.attack_damage` | 16 | Daño por ataque | 10–25 |
| `stalker.attack_cooldown_s` | 1.0 | Tiempo entre ataques | 0.7–1.5 |
| `player.max_health` | 100 | Vida máxima | 80–120 |
| `player.heal_amount` | 35 | Curación por Vendaje | 20–50 |
| `extraction.hold_time_s` | 5.0 | Segundos expuesto en la zona verde | 3–8 |
| `sound.max_error_ratio` | 0.35 | Error de la posición estimada de un sonido | 0.20–0.50 |

> Armas y retroceso se ajustan aparte, en `data/weapons.json`; ver [[17 - Vida, armas y retroceso]].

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
