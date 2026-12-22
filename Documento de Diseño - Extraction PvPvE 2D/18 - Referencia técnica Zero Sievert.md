# 18 — Referencia técnica: análisis de Zero Sievert

> Extracción de patrones, estructuras de datos, números de referencia y lecciones de arquitectura a partir de la documentación oficial de modding (`Modding Documentation/`, Game 1.5.0 · Mod API 5) y los datos vanilla (`ZS_vanilla/gamedata/`) en `C:\Users\Martin\Desktop\Cosas sueltas\Zero Sievert`.
> **Propósito:** inspirar decisiones concretas para **ProyectoZone** (M1 → M4) sin copiar código ni assets propietarios.

---

## 18.1 Qué contiene la carpeta analizada

La carpeta es una instalación de *ZERO Sievert* que expone dos fuentes muy útiles para diseño técnico y balance:

1. **`ZS_vanilla/gamedata/` (~50 archivos JSON):** definiciones completas en texto plano de armas, munición, mods, armaduras, mochilas, visores/linternas, consumibles, medicación, inyectores, tablas de loot, perfiles de IA, patrullas nómadas (`roaming`), clima, mejoras de base y kits iniciales.
2. **`Modding Documentation/`:** documentación HTML oficial que explica cómo funcionan esos sistemas por dentro, incluidos su **Mod API 5** y el modo **Co-op / PvP**.
3. **Grupos de audio en raíz (`audiogroup_*.dat`):** listado práctico de categorías sonoras que el juego separa (pasos, ambiente, goteo, latidos, cofres, equipamiento, PDA, pitido de granada, impactos de bala).

---

## 18.2 Arquitectura orientada a datos y overrides por capas

En `ProyectoZone` ya definimos `data/*.json`. *Zero Sievert* muestra cómo escalar ese enfoque cuando crecen los ítems, facciones y mapas sin llenar el código de `if/elif`:

- **Separación estricta por dominio:** un archivo por responsabilidad (`weapon.json`, `ammo.json`, `w_mod.json`, `weapon_glance_stat.json`, `armor.json`, `headset.json`, `medication.json`, `chest.json`, `ai_profiles.json`, `roaming.json`, `weather.json`).
- **Herencia por capas (patch/merge) en `ai_profiles.json`:**
  - Orden de resolución: `_defaults` → `_weapons` (por `weapon.type`) → perfil de facción → preset → NPC → instancia/spawn.
  - Cada capa solo declara los campos que cambia; el resto se hereda.
  - Las claves que empiezan con `_` (`_comment`) se documentan dentro del propio JSON y se ignoran en ejecución.
- **Aliases y rangos aleatorios (`npc_preset.json` / `ai_profiles.json`):**
  - Tokens legibles como `"{rookie}"`, `"{veteran}"`, `"{human_medium}"` o `"{use_weapon_type}"` traducen etiquetas de diseño a números en un solo diccionario central.
  - Los rasgos de IA aceptan `[min, max]` para sortear variación individual sin duplicar perfiles.

**Qué aplicar en ProyectoZone:**
- Cuando sumemos más tipos de enemigos/facciones en M2–M3, conviene pasar `data/tuning.json` a un esquema con `_defaults` + overrides por facción/arma/tier, manteniendo la convención de `_comment` inline.

---

## 18.3 Combate, alcance efectivo y retroceso

Archivos clave: `weapon.json`, `ammo.json`, `w_mod.json`, `weapon_types.json`, `weapon_glance_stat.json`.

### Curvas de rango efectivo (`weapon_glance_stat.json`)

En vez de un único `range_px` binario (como hoy en [weapons.json](file:///c:/Users/Martin/Desktop/ProyectoZone/data/weapons.json)), *Zero Sievert* usa curvas `[distancia, multiplicador_daño]` (`eff_range`) y de retroceso (`eff_range_recoil`) por tipo de arma:

| Tipo | Corta distancia | Banda óptima | Caída / límite | Qué logra en gameplay |
|---|---|---|---|---|
| **shotgun** | `0` → `2.0x` | `64–96` → `1.0x` | `130` → `0.5x`, `140` → `0` | Letal a quemarropa, inútil lejos. |
| **pistol** | `0–150` → `1.0x` | `0–150` → `1.0x` | `170` → `0.4x`, `180` → `0` | Confiable en CQB y media corta. |
| **smg** | `0–90` → `1.0x` | `0–90` → `1.0x` | `130` → `0.7x`, `160` → `0` | Fuerte cerca; pierde fuerza antes que el fusil. |
| **rifle** | `0–70` → `0.3x` | `90–180` → `1.0x` | `200` → `0.4x`, `210` → `0` | Penaliza disparar pegado al enemigo; premia distancia media. |
| **dmr** | `0–60` → `0x` | `90–250` → `1.0x` | `270` → `0.4x`, `280` → `0` | Ineficaz en CQB; obliga a llevar secundaria. |
| **sniper** | `0–90` → `0x` | `140–500` → `1.0x` | `600` → `0` | Máximo alcance, nulo a quemarropa. |

Además, controla el **game feel del apuntado** por clase de arma:
- `recover_from_mouse_movement`: velocidad de cierre de la mira al mover el cursor (`1.4` en pistola, `1.2` en SMG/escopeta, `1.0` en fusil, `0.8` en DMR, `0.65` en sniper).
- `default_extend_view` (`1.15`, o `1.25` en anti-material): cuánto se desplaza la cámara hacia donde apunta el jugador.

### Modos de fuego y cadencias (decisión para ProyectoZone)

En `weapon.json` los `fire_mode` son `automatic`, `semi_automatic` y `bolt_action`, y `rate_of_fire` está en frames a 60 fps (rpm = 3600 / `rate_of_fire`):

| Clase ZS | Modo | Cadencia (rpm) | Retroceso | Cargador | Daño | Lectura |
|---|---|---|---|---|---|---|
| **rifle** (26 armas: AK, M4, G36…) | `automatic` (25 de 26; el Adar es semi) | 600–720 típico (900–1200 en algunos) | 75–140 (hasta 20 en la Santa EC 74) | 10–30 (60–100 en variantes) | 14–30 | Arma principal de asalto: ráfaga sostenida y trepada fuerte. |
| **dmr** (SKS, SVD, M1A…) | `semi_automatic` (6 de 8; Scar H y AVT-40 figuran automáticos) | 240–450 | 135–190 | 10–20 | 24–33 | Un disparo por clic, más daño y más pateo por tiro. |
| **sniper** (R700, Mosin, Barrett…) | `bolt_action` (6 de 6) | 36–60 | 140–210 | 5–10 | 52–85 | Cerrojo, daño altísimo, cadencia mínima. |
| **smg** (16 armas) | `automatic` (16 de 16) | 600–900 (hasta 1800 en una) | 31–95 | 20–60 | 11–16 | Ráfaga controlable, pierde fuerza antes que el rifle. |
| **pistol** (7 armas) | `semi_automatic` (5 de 7; hay una automática y un revólver) | 80–720 | 65–150 | 5–20 | 15–50 | Disparo pausado, recuperación rápida. |

**Decisión en ProyectoZone (ver [[17 - Vida, armas y retroceso]]):** el **fusil es automático** (600 rpm, 20 balas, 30 de daño, pateo 13 por tiro con recuperación 42 px/s y tope 92 px: trepa ~4,3 px por tiro en su banda útil y llega al tope en ~11 tiros pegado). **DMR y sniper quedan reservados como semiautomáticos** (un clic, un tiro, sin fuego sostenido), diferenciados por daño, cadencia y cargador. Además, la cadencia del jugador ahora arrastra el sobrante de tiempo entre frames para que 600 rpm sean 10 tiros por segundo reales a 60 fps.

### Separación arma / munición / accesorios

- **Arma (`weapon.json`):** cadencia, ergonomía (`ergo`), precisión base, retroceso, modo de fuego, tiempo/tipo de recarga y mapa de slots de mods (`barrel`, `handguard`, `magazine`, `brake`, `scope`, `stock`, más `att_1..4` para láser/linterna/empuñadura).
- **Munición (`ammo.json`):** `damage`, `pen` (penetración contra `armor.class` y `pierce`), `dur` (desgaste), `number` (perdigones) y modificadores de `acc` / `recoil`.
- **Mods (`w_mod.json`):** ajustan `acc`, `recoil`, `ergo`, `damage`, `magazine_size`, `reload_speed` y `scope_optic` (para zoom/extensión de visión), con tradeoffs claros (ej.: cargador tambor sube capacidad pero penaliza fuerte `ergo`).

**Qué aplicar en ProyectoZone:**
- **Implementado en M1 (ver [[17 - Vida, armas y retroceso]]):** `falloff` por arma (`eff_range` reescalada a `range_px`), `recoil_by_distance` (`eff_range_recoil` según la distancia del cursor a la mira), `recover_from_mouse_movement` y `mouse_dis_max` con recuperación asistida por movimiento del ratón (`scripts/shared/curve_math.gd` + `data/weapons.json`). Desvío consciente: no se aplica el castigo 0,3x del rifle a quemarropa porque el prototipo es top-down sin ADS.
- **Modos de fuego:** fusil automático a 600 rpm (como los rifles ZS), pistola semiautomática; DMR y sniper a futuro solo semiautomáticos.
- Pendiente: desplazamiento de cámara hacia la mira (`default_extend_view`), separación arma/munición/mods y penalización a quemarropa si el playtest la pide.

---

## 18.4 IA táctica, sigilo, oído y PvE regulador

Archivos clave: `ai_profiles.json`, `roaming.json`, `npc_preset.json`. Esta es la parte más rica y directamente aplicable a nuestros pilares de **tensión, sigilo y PvE como regulador**.

### 1. Personalidad individual (`traits`)
Cada NPC sortea al spawnear 5 rasgos en `[0, 1]`:
- `aggression` (empuja, persigue, esprinta)
- `risk_tolerance` (busca menos cobertura)
- `patience` (sostiene ángulo y espera)
- `reposition_preference` (strafea y cambia ángulo)
- `teamwork` (coopera en avances y callouts)

No tocan puntería ni reflejos: el nivel de amenaza se controla por tier (`rookie` → `master`), mientras que los rasgos evitan que todos los bots actúen idénticos.

### 2. Combate "justo" contra el jugador (`firing`, `hit_reaction`, `suppression`)
- **Puerta de cámara (`camera_enabled`):** los NPCs solo disparan al jugador cuando están dentro de la pantalla del jugador (con pequeñas ventanas de gracia de `0.3–0.5 s`), evitando muertes frustrantes desde fuera de vista.
- **Convergencia inicial de puntería (`settle_enabled`):** en cada nuevo avistamiento a más de `96 px`, la mira del bot arranca desviada `8 px` a un costado y cierra en `0.15–0.30 s`. Así los primeros tiros suelen fallar y dan ventana de reacción.
- **Respeto al rango efectivo (`min_far_effectiveness: 0.4`):** si el bot queda fuera de la banda efectiva de su arma, deja de disparar parado y avanza o busca cobertura para no superar el alcance útil del jugador con la misma arma.
- **Supresión por fuego entrante (`suppression`):** si `3` balas pasan a menos de `32 px` en `1.2 s`, el bot expuesto corre a cubrirse; además acumula presión (`near_miss_pressure: 0.25`, `hit_pressure: 0.45`, decae `0.18/s`) que por encima de `0.6` le impide flanquear o pushear.
- **Reacción al impacto (`hit_reaction`):** retardo por tier (`0.25–0.40 s` rookie hasta `0.08–0.15 s` master) antes de correr a cobertura; si le disparan desde donde no ve, reacciona aunque esté en combate.

### 3. Oído, sigilo e investigación (`hearing`, `investigation`, `reload_push`)
- **Oído atenuado por paredes:** en `ai_profiles.json`, escuchar pasos distingue caminar (`112 px`, error `36 px`) de correr (`224 px`, error `24 px`) y multiplica el alcance por `wall_range_multiplier: 0.55` (+`20 px` de incertidumbre) si hay pared de por medio.
- **Oído de acciones tácticas:** `actions_enabled: true` permite oír recargas y curaciones dentro de `160 px`.
- **Push por recarga (`reload_push`):** si un NPC ve u oye recargar al jugador (o un aliado lo avisa), tiene una ventana de `1.8 s` para avanzar agresivamente.
- **Investigación de escondites (`investigation`):** al perder de vista al jugador, busca en puntos cercanos (`96 px`) donde podría esconderse, recuerda por `12 s` los ya revisados y comparte esa memoria con aliados.
- **Visión nocturna (`awareness.night_sight_multiplier`):** de noche los NPCs conservan el `80%` (`0.8`) de su alcance visual diurno.

### 4. PvE dinámico que regula ruido y pasividad (`roaming.json`)
Para evitar que un disparo atraiga a todo el mapa en fila india:
- **Spots de ruido con fusión y límite:** disparos sin silenciador crean puntos de ruido (`noise_hearing_range_px: 750`), se fusionan dentro de `250 px`, duran `90 s` y se recuerdan hasta `8` spots.
- **Control de congestión:** máximo `2` grupos responden al mismo spot (`noise_responders_per_spot: 2`), máximo `2` grupos activos yendo a ruidos en todo el mapa (`noise_max_active_responders: 2`), y memoria de área (`600 px` por `180 s`, contando incluso grupos muertos para que matar a los primeros no llame refuerzos infinitos al mismo tiroteo).
- **Motivos diferenciados al oír disparos (`noise_motive_weights`):**
  - `uninterested` (**50%**): ignora disparos lejanos (mantiene presencia en el resto del mapa).
  - `aggressive` (**20%**): va directo mientras haya tiros recientes (`20 s`).
  - `patient` (**18%**): se detiene lejos (`450 px` ±20%) y vigila `40 s` esperando emboscar al ganador.
  - `scavenger` (**12%**): espera `30 s` de silencio tras el tiroteo y recién ahí va a lootear cuerpos.
- **Retirada con heridas (`departure_health_percent: 30`):** si tras el combate sobrevive con menos del 30% de vida, camina hacia la extracción más cercana y abandona el mapa.
- **Presupuesto de CPU (`schedule` y `queries`):** pensar cada `8` frames y chequear visión cada `6` frames (a 60 FPS), limitando búsquedas de ruta a `2` por NPC por frame (`8` globales en el juego).

**Qué hace Zero Sievert con las IAs (lectura de `ai_profiles.json` 1.5 + `npc_preset.json`):**

- **Resolución por capas:** `_defaults` → `_weapons[weapon.type]` → perfil de facción (`hunter`, `bandit`, `green_army`…) → preset (`hunter_rookie/skilled/master`) → NPC → instancia/spawn. Los objetos se fusionan en profundidad y los arrays se reemplazan; cada capa solo declara lo que cambia. En `hunter` se agregan overrides por arma (p. ej. `weapon_overrides.dmr.chase 0,7`).
- **Perfil `hunter`:** `training: skilled`; rasgos en pools (`assault`, `opportunist`, `patient`, `mobile`, `survivalist`); persecución (`pursuit.max_distance_px 960`, `lost_contact_seconds 12`, `search_seconds 35`, `direct_chase_scale 1,1`, `hold_scale 0,65`); abandono (`abandonment.enabled true`, `health_ratio 0,3`, `cooldown_seconds 15`); reubicación (`relocation.weight 10`, `cooldown 2 s`, ruta `3–4 s`, ángulo `65–135°`, movimiento mínimo `96 px`); `reload_push.direct_chance 1`; `strafe` (cooldown `1,25 s`, pausa `0,25 s`); `flank` (cooldown `5 s`); oído (`walk 168`, `run 336`); `hunter.enabled true`, `hunter.relocate_after_burst false`; conciencia (`scan 0,45–0,8 s`, `hold 0,45 s`, ángulo `110°`, percepción `2`); tácticas (`peek_weight 6`, `peek` a `40 px`, `max_path 64`).
- **Override `_weapons.smg`:** `strafe.weight 2`; `tactics.push_weight 3`; `spacing` (`near_ratio 0,2`, `far_ratio 1,05`, `weight 2`); `interception 0,25`; `flank 0,85`; `pursuit` (`stop 24`, `advance 112`); `defensive_reposition` (`weight 0,25`, `close 0,25`, `max 80`).
- **`firing` (defaults):** reflejo cercano (`≤80 px` y `±60°`: `0,10–0,16 s`), reflejo lejano (`start 180`, `span 240`, `extra 0,30 s`), `walking_spread_multiplier 1,5`; ráfagas (`burst_min/max 0,3–6 s`, `burst_extra 0,6`); `settle` (`enabled`, `min_distance 96`, `offset 8 px`, `0,15–0,30 s`, `expected_multiplier 0,5`, cierra recién terminado el retardo de reflejos); `trigger` lejano (`full_auto 200 px`, `rounds 6–10`, `pause 0,08–0,15 s`); `outranged` (`2–3` balas, pausa `0,8–1,3 s`, ×0,35); `return_fire` (`4 s / 400 px`); `lead` (`enabled`, `min_fraction 0,2`, `max_fraction 0,8` de rookie a master, `smoothing_steps 4`, `max_px 24`); `min_far_effectiveness 0,4`.
- **Otros defaults:** `reload.retreat_distance_px 160`, `retreat_seconds 2,5`; `hit_reaction` (`rookie 0,25–0,4`, `skilled 0,15–0,25`, `master 0,08–0,15`, `fire_angle 35°`, `rear_angle 100°`, `far_distance_px 128`, `cover_distance_px 160`); `strafe` (`distance 40`, `move 1,25 s`, `pause 0,25 s`, `cooldown 4 s`); `spacing` (`near_ratio 0,35`, `far_ratio 1,3`, `hysteresis 24`, `min_move 32`, `max_move 96`, `move_seconds 2`, `pause 0,25 s`, `cooldown 5 s`); `suppression` (`3` casi-fallos `≤32 px` en `1,2 s`, presiones `0,25/0,45`, decaimiento `0,18/s`, umbral `0,6`); `abandonment` (huye en tramos `≤192 px`, dispara solo a `≤range×1,3`, vuelve a pelear sobre `ratio+0,1`); `awareness` (`rear_scan_every 3`, `scan_hold 0,55 s`, `scan_angle 95°`).
- **`npc_preset.json` `hunter_skilled`:** `hp {human_medium}` (65), `spd_not_alerted 0,25`, `spd_alerted 0,75`, `rotating_angle 7` (skilled), `aim_factor 1,3`, `recoil_crosshair_delay 0,12`, `recoil_radius_min 12`, `recoil_radius_max 22`, `reflexes_minimum 15` (0,25 s), distancia `10–18` (0,167–0,30 s), ángulo `9–20` (0,15–0,333 s), `sweet_angle 45`, `chance 65 %–0,85`, `prob_attack 1,7`; `general.shared`: `recoil_crosshair_speed 2`, `max 4`, `recoil_radius_decrease 0,1`.

**Qué aplicar en ProyectoZone:**
- **Implementado en M1 (ver [[17 - Vida, armas y retroceso]]):** el acechador pasó de melee a NPC armado con subfusil y ahora replica el núcleo de `hunter` / `_weapons.smg` / `firing`: reflejos por distancia/ángulo + reflejo cercano/lejano, settle de 8 px que cierra recién pasados los reflejos en 0,15–0,30 s, lead con fracción 0,44 (skilled) suavizado en 4 pasos y tope 24 px, mira con retraso (lerp 0,07/frame), círculo de error 16→32 px con ×1,5 en movimiento, ráfagas cerca por tiempo y lejos por 6–10 balas con pausa 0,08–0,15 s, recarga con retroceso si el jugador está a <160 px, strafe 40 px / 1,25 s + pausa 0,25 s + cooldown 1,25 s, reubicación tras ráfaga (65–135°, ≥96 px, 3–4 s, cooldown 2 s), abandono bajo 30 % de vida (huye, dispara solo a ≤468 px, vuelve sobre 40 %), giro limitado a 7°/frame y barrido de mirada en reposo (±55°, hold 0,45 s, atrás cada 3). Todo en `data/tuning.json` → `stalker`.
- En [perception.gd](file:///c:/Users/Martin/Desktop/ProyectoZone/scripts/shared/perception.gd) y [stalker.gd](file:///c:/Users/Martin/Desktop/ProyectoZone/scripts/game/stalker.gd), pendiente:
  1. Cobertura y asomarse (`cover`, `peek`), supresión por balas cercanas (`suppression`), puerta de cámara (`camera_enabled`), `min_far_effectiveness` y `reload_push` (requieren sistemas de cobertura/recarga que M1 todavía no tiene).
  2. Atenuar el radio audible cuando el raycast detecta pared entre emisor y oyente (`wall_range_multiplier`), y usar los alcances de `hunter` (`walk 168 / run 336`).
  3. Cuando haya más de 1 bot/grupo en un sector, copiar el límite de respondedores por área + los 4 motivos (`aggressive`, `patient`, `scavenger`, `uninterested`) de `roaming.json` y la comunicación entre aliados.
  4. Rasgos individuales (`traits`) sorteados al spawnear y el cooldown de 15 s de `abandonment`.
  5. Estadísticas finas de `hunter_skilled` que hoy se aproximan: `aim_factor 1,3`, `recoil_crosshair_delay 0,12`, `recoil_radius 12–22` con `recoil_radius_decrease 0,1` y `recoil_crosshair_speed 2`, `prob_attack 1,7`.

---

## 18.5 Información como equipamiento, supervivencia y mundo

Archivos clave: `headset.json`, `medication.json`, `injector.json`, `weather.json`, `chest.json`, `chest_sound.json`, `loadout.json`, `upgrade_base_kit.json`.

- **Óptica y luz (`headset.json`):** *Zero Sievert* usa el slot `headset` para linternas direccionales vs. omnidireccionales y 3 tiers de visión nocturna (`brightness`, `contrast`, `gamma`, `grain`, tintes RGB).
  - *Nota para ProyectoZone:* en nuestro [items.json](file:///c:/Users/Martin/Desktop/ProyectoZone/data/items.json) usamos `headset_near` / `headset_far` para **auriculares de oído**. Conviene mantener separados dos slots explícitos (`earpiece` para oído y `headgear`/`optic` para luz/NVG) para que ambos ejes de información tengan tradeoffs independientes.
- **Curación con fricción (`medication.json`):** cada ítem separa `hp`, `bleed`, `wound` y `radiation`, y define `duration`, `can_move` y `speed_multiplier` (ej. `0.5` mientras te curás). Curarse en combate cuesta movilidad y hace ruido (`snd_medikit_1`).
- **Inyectores (`injector.json`):** buffs temporales con tradeoffs negativos (ej.: inmunidad al sangrado o más stamina a cambio de drenar hambre/sed más rápido).
- **Tablas de loot con rareza y sonido por contenedor (`chest.json`, `chest_sound.json`):**
  - Cada tipo de cofre define `item_min`/`item_max` y probabilidades por rareza (`uncommon`, `rare`, `epic`, `legendary`).
  - `chest_sound.json` asigna sonidos distintos de apertura y cierre por tipo (`cabinet`, `body`, `bag`, `box`, `safe`, `cash_register`), dando información táctica extra a quien escucha cerca.
- **Clima (`weather.json`):** capas de oscuridad (`darkness`), niebla (`fog_layer`), viento y lluvia radiactiva que alteran visibilidad y ambiente sin cambiar reglas base.
- **Niebla de guerra (ajustes de opciones de ZS):**
  - **Fog Of War** (on/off): tapa lo que está detrás de paredes y fuera de la línea de visión.
  - **Fog Of War Alpha**: qué tan oscura es la sombra (opacidad de la niebla).
  - **Fog Of War Field Of View** (opcional): más allá de una distancia corta también tapa lo que queda fuera del cono de visión del jugador (si está apagado, se ve todo alrededor salvo lo ocluido por paredes).
  - **Out-of-sight enemy visibility**: segundos que un enemigo sigue mostrado tras salir de la línea de visión antes de desvanecerse (`0` = se desvanece de inmediato; la habilidad *Scouting* lo alarga).
  - **Clima y luces:** `weather.json` trae `darkness` (0–1) y `fog_layer` (opacidad/tiling) con partículas de lluvia/nieve/niebla (toggle **Fog/Rain Particles**); los cascos pueden traer `torch` (lámpara direccional u omnidireccional) y `night_vision` (overlay con color/brillo/contraste/gamma/grain); hay mods de arma `torch` y `laser` con teclas para prenderlos/apagarlos.
  - *Nota para ProyectoZone:* en M1 el fog es un polígono de visibilidad (cono + círculo cercano, ocluido por paredes) con niebla opaca y toggle **F3** / `debug.reveal_all` (ver [[17 - Vida, armas y retroceso]], sección 17.5). Pendientes: `alpha` y `field_of_view` como perillas, persistencia de enemigos fuera de la vista, clima y luces/NVG.
- **Mirilla (`crosshair`):**
  - El cursor/mirilla se mueve **libremente como un mouse** por la pantalla (modo por defecto del stick derecho); el modo «Circular» —mirilla sobre un círculo alrededor del jugador— es alternativo y solo con gamepad.
  - El retroceso mueve la mira y se compensa moviendo el mouse (`recover_from_mouse_movement`, `mouse_dis_min`/`max`, `player_ignore_dis`).
  - Tinte de la mirilla según la persona debajo (hostil/neutral/amigo), con opción de daltonismo; opción `raw_mouse`.
  - Tutorial «Crosshairs and Range»: mirilla blanca = impacto 100 % (fuera del rango ideal puede seguir siendo 100 % si da en el centro de masa); roja = más allá del alcance máximo (25 % de daño). `Crosshair Myopia` = radio en el que debe quedar el cursor para evitar impactos rasantes.
  - *Nota para ProyectoZone:* implementada en M1 la mirilla libre por todo el mapa con cursor oculto, colores blanco/ámbar/rojo por alcance y rojo sobre hostil visible, retroceso que la corre respecto del cursor y recuperación al mover el ratón (ver [[17 - Vida, armas y retroceso]], 17.3). Pendientes: tinte neutral/amigo con daltonismo, `Crosshair Myopia` y `raw_mouse`.
- **Base y arranque (`loadout.json`, `upgrade_base_kit.json`):** kits iniciales por arquetipo (`Assault`, `Bruiser`, etc.) y módulos de base mejorables por niveles (`ammo`, `bed`, `forge`, `infirmary`, `kitchen`, etc.).

---

## 18.6 Lecciones de red, PvP y co-op (para M2 en adelante)

De `Modding Documentation/Co-op/` y `Mod API 5/Network and PvP.html`:

- **Reglas de autoridad y sincronización:**
  - Enviar **cambios de estado y eventos**, nunca estado completo cada frame (los canales tienen límite por defecto de `30` mensajes/s).
  - RNG, timers y generación de mapa/loot deben vivir en la **autoridad**; si cada máquina corre timers o RNG propios, el estado diverge.
- **Antitrampa y límites en PvP (`Teams, PvP and Game Modes.html`):**
  - Incluso en un modelo donde el tirador detecta sus impactos, la autoridad/víctima valida y rechaza hits si:
    - la posición reportada del tirador difiere más de `260 px` de la última vista,
    - la distancia supera `1800 px`,
    - supera `40` impactos reportados en el último segundo,
    - o el daño excede `daño_arma × 2.2`.
  - En **ProyectoZone**, como M2 usará **servidor dedicado autoritativo**, la validación de línea de vista, posición, cadencia y daño directo en el servidor evita de raíz este problema, pero esos topes son una buena referencia de sanity-check.
- **Visibilidad en PvP (`Filters.html`):** ocultar por completo etiquetas de nombre, flechas de borde de pantalla, pings y marcadores de escuadrón para enemigos (`coop_player_visible`).
- **Sistema de abatido/revivir (`coop_down_rules`):** si en algún momento agregamos juego en escuadrones, parametrizar en datos `bleed_s`, `revive_s`, probabilidad de revivir que decae con el tiempo (`revive_chance_start` → `revive_chance_end`), si recibir daño cancela el revivir (`hit_stops_revive`) y aceleración de sangrado al arrastrarse (`crawl_bleed_mult`).

---

## 18.7 Checklist de audio táctico (para salir de los anillos de debug en M1→M2)

Tomado de la separación de `audiogroup_*.dat` en la carpeta raíz:

1. **Pasos (`footstep`):** diferenciados por postura/superficie.
2. **Armas y recarga:** disparo, recarga inicio/fin/cerrojo.
3. **Impactos (`bullet_hit`):** confirmación auditiva de impacto en pared vs. carne/armadura.
4. **Contenedores (`chest`):** sonidos reconocibles por tipo (bolso, caja, cuerpo, caja fuerte).
5. **Equipamiento y consumibles (`equipment`):** uso de vendas/medkits, encendido de linterna.
6. **Ambiente y tensión (`ambience`, `drip`, `heart`, `grenade_ear_effect`):** ruido ambiental para generar falsas alertas (pilar de [06 - Sistema de sonido](file:///c:/Users/Martin/Desktop/ProyectoZone/Documento%20de%20Dise%C3%B1o%20-%20Extraction%20PvPvE%202D/06%20-%20Sistema%20de%20sonido.md)) y feedback fisiológico (latidos con poca vida, pitido por aturdimiento).

---
**Navegación:** [[README|Índice]] · Anterior: [[17 - Vida, armas y retroceso]]
