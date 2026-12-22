# 17 — Vida, armas y retroceso

> Sistemas implementados en el slice local. Todo se ajusta desde `data/weapons.json` y `data/tuning.json`, sin tocar código.
> Desde esta iteración, las armas y la IA del acechador toman sus curvas y perillas de **Zero Sievert** (ver [[18 - Referencia técnica Zero Sievert]]).

## 17.1 Vida

- Jugador: **100 HP**, barra en el HUD y flash rojo al recibir daño.
- Curación: **H** consume un *Vendaje* del inventario y cura **35**. No hay regeneración pasiva.
- Muerte (provisoria, M1): se resetea la vida y volvés al spawn. **No se pierde loot todavía**; eso llega con el loop offline.
- El acechador tiene **100 HP**, barra sobre el cuerpo cuando está herido (con sus balas restantes dibujadas debajo), se puede abatir y **reaparece a los 12 s** en su spawn.
- El jugador hace daño por disparo (hitscan) con **caída por distancia** (ver 17.3). El acechador hace daño **a distancia con su subfusil** (ver 17.4); ya no ataca cuerpo a cuerpo.

## 17.2 Armas

| Arma | Modo | Daño | Cadencia | Cargador | Reserva | Recarga | Alcance | Caída de daño |
|---|---|---|---|---|---|---|---|---|
| **Pistola** | semiautomática | 26 | 320 rpm | 12 | 60 | 1,3 s | 520 px | 100 % hasta 433 px, 40 % a 490, 0 a 520 |
| **Subfusil** | automática | 15 | 760 rpm | 30 | 120 | 1,9 s | 460 px | 100 % hasta 259 px, 70 % a 374, 40 % a 431, 0 a 460 |
| **Fusil** | automática | 30 | 600 rpm | 20 | 60 | 2,2 s | 720 px | 100 % hasta 617 px, 40 % a 686, 0 a 720 |

- **Clases de arma (decisión de diseño):** el **fusil es automático** (mantener el clic, como los rifles de asalto de Zero Sievert a 600–720 rpm); **DMR y sniper, cuando se sumen, son solo semiautomáticos** (un clic, un tiro; sin ráfaga sostenida), igual que la pistola. La diferencia entre DMR y sniper será daño por tiro, cadencia, cargador y alcance, no el modo de fuego.
- Papel de cada una hoy: pistola = precisa y de reserva, premia el clic pausado; subfusil = cadencia alta y controlable, castiga a distancia; fusil = automático de golpe fuerte (30 por bala, el doble que el subfusil), pero con retroceso que trepa fuerte y tarda en asentar, cargador más chico y recarga larga.
- Cambio con **1 / 2 / 3**; recarga con **R** (también automática al vaciar el cargador).
- El alcance está en píxeles: 32 px = 1 m (pistola ≈ 16 m, subfusil ≈ 14 m, fusil ≈ 22 m).
- El ruido del disparo escala con el arma: pistola 28 m, subfusil 32 m, fusil 40 m.

## 17.3 Modelo de retroceso y curvas (referencia: Zero Sievert)

La idea es que el **primer disparo sea preciso** y que sostener fuego tenga un costo visible:

1. **Retroceso acumulado (`recoil_vec`)**: cada disparo suma un vector en pantalla con una subida fija (`recoil_kick_px`) y una desviación lateral aleatoria (`recoil_side_px`), multiplicado por la curva `recoil_by_distance` según a qué distancia está la mira (punto 9). Ese vector se aplica a la dirección del disparo usando una referencia de 600 px, así la subida se siente igual apuntando hacia cualquier lado.
2. **La mira es libre y es la dirección real (estilo Zero Sievert)**: la mira sigue al cursor por **todo el mapa**, sin el tope de 180 px alrededor del jugador (ver «Mirilla libre» abajo). El retroceso corre la mira respecto del cursor y tanto la mira dibujada como la línea tenue de dirección y los disparos usan la dirección del jugador al punto de mira. En ráfaga la mira **sube y se despega del cursor**; se compensa bajando el ratón. Al soltar, vuelve sola.
3. **Tope (`recoil_max_px`)**: la subida se estanca; el arma no termina apuntando al cielo.
4. **Recuperación (`recoil_recovery_px_s`)**: al soltar, el vector vuelve a cero. El subfusil recupera lento y acumula en ráfaga; la pistola recupera rápido; el fusil automático recupera todavía más lento (42 px/s) y, a 600 rpm, cada disparo deja la mira arriba: la ráfaga trepa de forma notoria y persistente.
5. **Bloom (`spread_*`)**: además del retroceso, cada disparo abre un cono aleatorio que se cierra solo. La mira dibujada se abre con el bloom.
6. **Movimiento (`move_spread_multiplier`)**: disparar corriendo abre más el cono que disparar quieto.
7. **Shake de cámara (`camera_shake_px`)**: patea la cámara por disparo y por daño recibido; es el golpe “físico” del arma.
8. **Disparo automático**: con el subfusil y el fusil, mantener el clic dispara a cadencia completa mientras el gatillo esté apretado (el clic se lee en `_input`, antes de la UI, así el HUD no se lo come). La cadencia es exacta: el sobrante de tiempo de cada frame se arrastra al siguiente disparo (si no, 600 rpm a 60 fps darían 7 frames por tiro = 514 rpm). Las semiautomáticas (pistola, y a futuro DMR y sniper) tienen un buffer de gatillo de 0,14 s para no perder un clic justo antes de que termine el cooldown.
9. **Caída de daño por distancia (`falloff`)**: cada bala hace `daño × multiplicador` según la distancia recorrida hasta el impacto (`scripts/shared/curve_math.gd` interpola curvas `[px, multiplicador]`). Sale de `eff_range` de Zero Sievert, reescalada al `range_px` de cada arma.
10. **Retroceso según distancia de la mira (`recoil_by_distance`)**: el pateo de cada disparo se multiplica por una curva según `aim_distance_px` (distancia del cursor al personaje). Sale de `eff_range_recoil` de Zero Sievert. Apuntar lejos con subfusil patea menos que a quemarropa; el fusil patea menos a media distancia que pegado o al límite.
11. **Recuperación asistida por movimiento del ratón (`recover_from_mouse_movement`, `mouse_dis_max`)**: los píxeles que movés el ratón en el frame se acumulan; la recuperación se multiplica por `1 + min(movimiento / mouse_dis_max, 1) × recover_from_mouse_movement`. Mover el ratón asienta el arma hasta un 140 % más rápido (pistola), 120 % (subfusil) o 100 % (fusil); quieto, recupera solo con `recoil_recovery_px_s`.

### Mirilla libre por todo el mapa (estilo Zero Sievert)

En Zero Sievert el cursor/mirilla se mueve **libremente como un mouse** por la pantalla (modo por defecto del stick derecho; el modo «Circular» —mirilla sobre un círculo alrededor del jugador— es alternativo y solo con gamepad). El retroceso mueve la mira y se compensa moviendo el mouse (`recover_from_mouse_movement`), y el color de la mirilla indica el objetivo/alcance. El prototipo replica eso:

- **Posición de la mira (`aim_point_world()`)**: `posición del jugador + dirección_con_retroceso × aim_distance_px`, donde `aim_distance_px` es la distancia del **cursor** al jugador (cualquier punto del mapa, no un radio fijo). Se limita al rectángulo del sector para que no se pierda si el ratón sale de la ventana; el cursor del sistema se oculta y se confina a la ventana (`MOUSE_MODE_CONFINED_HIDDEN`).
- **Disparo y personaje (`aim_direction()`)**: dirección normalizada del jugador al punto de mira; la usan `_fire()`, el cañón/personaje y el retroceso. El cono de visión (`aim_dir`, dirección cruda al cursor) sigue al ratón aunque la mira esté lejos.
- **Retroceso**: el vector `_recoil_vec` (en px) se convierte en desvío angular con la referencia de 600 px (`aim_recoil_direction()`), así el desvío es el mismo hacia cualquier lado y a cualquier distancia; la mira se corre respecto del cursor y vuelve con `recoil_recovery_px_s` (más rápido moviendo el ratón).
- **Colores de la mira (`_reticle_color()`)**: blanca (`0.95, 0.95, 0.90`) dentro del alcance útil, ámbar en la caída de daño (`falloff < 0,99`) y roja pasada la caída máxima (`≥ range_px`) o sobre un enemigo hostil vivo. Con la niebla activa, el tinte rojo por enemigo solo se aplica si el enemigo está **dentro del polígono de visibilidad** (si no, la mira lo delataría detrás de la niebla).
- **Capas**: la mira se dibuja en `_aim_overlay` (`DrawProxy`, z 12), encima de la niebla (z 11) y debajo del HUD; la línea tenue va del jugador a la mira y la cruz se abre con el bloom (`spread`).

**Valores actuales de retroceso** (`data/weapons.json`):

| Perilla | Pistola | Subfusil | Fusil |
|---|---|---|---|
| `recoil_kick_px` (subida por disparo) | 12 | 6 | **13** |
| `recoil_side_px` (desvío lateral) | 4 | 3 | **5** |
| `recoil_max_px` (tope) | 24 | 40 | **92** |
| `recoil_recovery_px_s` (recuperación base) | 90 | 55 | **42** |
| `spread_base_deg` (base, quieto / moviéndose) | 0,4 / 0,72 | 1,1 / 2,31 | **0,4 / 0,96** |
| `spread_per_shot_deg` / `spread_max_deg` | 1,6 / 7 | 0,8 / 7,5 | **1,8 / 8,5** |
| `camera_shake_px` | 2,2 | 1,4 | **3,0** |
| `recover_from_mouse_movement` | 1,4 | 1,2 | 1,0 |
| `mouse_dis_max` (px de ratón por frame para el tope) | 50 | 40 | 30 |

**Curva de retroceso por distancia (`recoil_by_distance`, nodos `[px, multiplicador]`):**

| Arma | Nodos | Lectura |
|---|---|---|
| **Pistola** | `0:1, 260:1, 318:0.75, 462:0.85, 520:1` | Casi siempre 1,0; apenas más suave a media distancia. |
| **Subfusil** | `0:1, 259:0.5, 374:0.5, 431:0.75, 460:0.9` | A quemarropa patea el doble que en su banda cómoda (260–374 px). |
| **Fusil** | `0:1, 240:1, 274:0.8, 309:0.65, 617:0.65, 686:0.8, 720:1` | Pega más fuerte pegado (≤ 240 px) y al límite del alcance; 0,65 en su banda útil. |

**Curva de daño (`falloff`, nodos `[px, multiplicador]`):**

| Arma | Nodos | Lectura |
|---|---|---|
| **Pistola** | `0:1, 433:1, 491:0.4, 520:0` | Daño completo hasta 433 px; cae rápido al final. |
| **Subfusil** | `0:1, 259:1, 374:0.7, 431:0.4, 460:0` | Completo hasta 259 px; pierde fuerza antes que el fusil. |
| **Fusil** | `0:1, 617:1, 686:0.4, 720:0` | Completo casi todo su alcance; 40 % en el borde. |

> **Desvío consciente de Zero Sievert:** en ZS los rifles hacen solo 30 % de daño por debajo de ~70 unidades (castigo a quemarropa pensado para su cámara con ADS). Nuestro prototipo es top-down sin ADS, así que el fusil mantiene 1,0 hasta 617 px; los multiplicadores de `recoil_by_distance` sí conservan el patrón de ZS (más pateo cerca y en el borde). Si en playtest el fusil resulta demasiado cómodo de cerca, se agrega un primer nodo `[0, 0.7]` en `falloff`.

Referencia: 600 px = 1 radián de desvío, o sea `recoil_max_px = 92` ≈ 8,7° de subida máxima; como la mira libre está a la distancia del cursor, el desplazamiento visible es `|recoil| × distancia / 600` (con el tope del fusil: ~46 px a 300 px de distancia y ~92 px a 600 px).

**Cómo se siente el fusil automático** (600 rpm = un disparo cada 0,1 s; recupera 4,2 px entre tiros):

| Dónde apuntás | Multiplicador | Pateo efectivo | Subida neta por tiro | Resultado |
|---|---|---|---|---|
| Pegado (≤ 240 px) | 1,0 | 13 | +8,8 px | Llega al tope de 92 px en ~11 tiros (1,1 s de ráfaga). |
| Banda útil (310–615 px) | 0,65 | 8,45 | +4,25 px | ~43 px a los 10 tiros, ~85 px al vaciar el cargador de 20. |
| Borde del alcance (≥ 685 px) | 0,8–1,0 | 10,4–13 | +6,2 a +8,8 px | Vuelve a patear fuerte, como en Zero Sievert. |

Al soltar, la mira baja 42 px/s (unos 2,2 s desde el tope); si movés el ratón, el doble de rápido. El subfusil, en cambio, patea menos por tiro (la mitad en su banda cómoda) y llega más lejos con el cargador; la pistola apenas se mueve.

**Cómo leer las perillas:**

- Si el fusil “patea demasiado”: bajar `recoil_kick_px` o `recoil_max_px`, o subir `recoil_recovery_px_s`. Para suavizarlo solo a distancia media, bajar el nodo central de `recoil_by_distance` (hoy 0,65). Para que trepe más lento sin dejar de ser fuerte, bajar la cadencia (`rpm`) a 480–540.
- Si el fusil “no se siente”: subir `recoil_kick_px` / `recoil_max_px`, o bajar `recoil_recovery_px_s` (tarda más en volver y acumula más entre disparos).
- Si el subfusil “no se siente”: bajar `recoil_recovery_px_s` (acumula más) o subir `recoil_kick_px`; si solo molesta a quemarropa, subir los nodos `259/374` de `recoil_by_distance`.
- Si querés que mover el ratón ayude más (o menos): subir/bajar `recover_from_mouse_movement`; `mouse_dis_max` define cuánto movimiento por frame hace falta para llegar al tope.
- Si el daño a distancia se siente mal: mover los nodos de `falloff` (el último debe coincidir con `range_px`).
- Si los tiros se sienten injustos: bajar `spread_per_shot_deg` y `spread_max_deg`; si se sienten demasiado precisos, al revés.
- La pistola debería premiar el disparo pausado; el subfusil, controlar la ráfaga; el fusil automático, soltar en ráfagas cortas y dejar que la mira baje antes de seguir. Los DMR y sniper (solo semiautomáticos) premiarán un disparo por vez.

## 17.4 IA del acechador armado (referencia: Zero Sievert)

El acechador es un **NPC armado con subfusil** que replica el sistema de IA de Zero Sievert 1.5 (`ai_profiles.json` + `npc_preset.json`). En ZS los valores se resuelven por capas: `_defaults` → `_weapons[type]` → perfil de facción (acá `hunter`) → preset (`hunter_skilled`) → NPC → spawn; los objetos se fusionan y los arrays se reemplazan. Nuestro M1 aplana esa herencia en `data/tuning.json` → `stalker` (perillas generales) y `stalker.weapon` (arma), tomando como base el perfil **hunter** con entrenamiento **skilled** y el override `_weapons.smg`.

**Comportamiento (lo que hace ZS y quedó replicado):**

1. **Reflejos por capas**: base `reaction_min_s` 0,33 + hasta 0,25 s por distancia (`reaction_close_px` 80 → `vision_range_px`) + hasta 0,17 s por ángulo (borde del cono). Encima, de `firing`: **reflejo cercano** si el jugador está a ≤ 80 px y dentro de ±60° (0,10–0,16 s) y **extra lejano** que crece de 180 a 420 px (+0,30 s). A 150 px de frente son ~0,41 s; a 300 px ~0,73 s.
2. **Settle (convergencia inicial)**: en cada nuevo avistamiento a > 96 px la mira nace corrida **8 px perpendicular** a la línea de tiro; el desvío se mantiene mientras corren los reflejos y recién ahí se cierra linealmente en **0,15–0,30 s** (más lento cuanto más largos los reflejos). Si te vuelve a ver dentro de 1,5 s, el desvío arranca a la mitad (`settle_expected_multiplier` 0,5).
3. **Lead (predicción de movimiento)**: el nivel de entrenamiento (`training: skilled`) fija qué fracción del tiempo de vuelo se adelanta, entre 0,2 (rookie) y 0,8 (master); skilled = **0,44**. La velocidad del jugador se suaviza en 4 pasos y el adelanto es `velocidad × 0,44 × (distancia / 1400 px/s)`, con tope de **24 px**.
4. **Mira con retraso y círculo de error**: la mira persigue al jugador con lerp del 7 % por frame a 60 Hz (`aim_track_lerp`). Cada disparo cae dentro de un círculo centrado en la mira (retraso + lead + settle), radio **16 → 32 px** (+2,5 por tiro, −20 px/s en pausas). En movimiento el radio se multiplica por **1,5** (`walking_spread_multiplier`).
5. **Ráfagas**: cadencia 600 rpm. A ≤ 200 px sostiene el fuego por tiempo (**0,35–0,65 s**) y pausa 0,45–0,85 s; a más de 200 px dispara **6–10 balas** y pausa **0,08–0,15 s** (valores de `trigger_rounds_*` / `trigger_pause_*` de ZS).
6. **Recarga**: cargador de 20, recarga 1,8 s; si te tiene a la vista y a menos de 160 px **retrocede mientras recarga** hasta ganar 48 px de margen. Si está huyendo por vida baja, recarga sin dejar de correr.
7. **Espaciado y strafe**: mantiene la banda 90–220 px (retrocede si te acercás, avanza si te alejás). En banda hace strafes perpendiculares de **40 px en 1,25 s**, con **pausa de 0,25 s** y **cooldown de 1,25 s** (de `strafe` de ZS: `move_seconds 1.25`, `pause 0.25`, `cooldown 1.25`).
8. **Reubicación (relocation)**: al terminar una ráfaga, con probabilidad `relocate_chance` (0,6), busca un nuevo ángulo alrededor del jugador (**65–135°**, al menos **96 px** de recorrido), camina hasta el destino en **3–4 s** (respetando el leash) y no puede volver a reubicarse hasta pasar **2 s** de cooldown. En ZS es una táctica con peso (`hunter`: weight 10, cooldown 2 s); acá se aproxima con una probabilidad.
9. **Abandono por vida baja (abandonment)**: por debajo del **30 %** de vida deja de atacar y huye en dirección opuesta al jugador (tramos de hasta 192 px, respetando el leash, aunque recargue o te pierda de vista). Mientras huye solo dispara si seguís a tiro (≤ `range_px × 1,3` = 468 px; en la práctica su visión de 300 px manda). Vuelve a pelear recién al superar **40 %** (umbral + 0,1 de margen).
10. **Giro limitado (`rotating_angle`)**: el cuerpo gira como máximo **7° por frame** a 60 Hz (420°/s, `skilled`); un giro de 180° le lleva ~0,43 s.
11. **Barrido de mirada en reposo (`awareness`)**: parado en patrulla o investigando, cada **0,45–0,8 s** mira a un costado dentro de ±55° (110°) durante **0,45 s** girando a 300°/s; cada **3 vistazos** mira hacia atrás (180°). Si te ve durante el barrido, pasa a persecución.
12. **Reacción a golpes, leash, oído y daño**: si le disparás desde fuera de su vista, tarda **0,25–0,40 s** en reaccionar (no dispara en ese lapso) y va hacia el tirador; persigue sin verte solo hasta **640 px** de su spawn; patrulla e investiga ruidos con estimación imprecisa; sus disparos usan `falloff` (8 de daño base, 60 % a 300 px, 30 % a 360 px) y emiten ruido `smg`.

**Perillas nuevas o cambiadas en `data/tuning.json` → `stalker`:**

| Perilla | Valor | Qué cambia |
|---|---|---|
| `training` | `skilled` | Nivel que fija `lead_fraction` (0,2 rookie → 0,8 master; skilled 0,44) |
| `rotating_angle_deg_per_frame` | 7 | Giro máximo por frame a 60 Hz (skilled) |
| `close_reflex_distance_px` / `close_reflex_angle_deg` | 80 / 60 | Radio y ángulo para el reflejo cercano |
| `close_reflex_min_s` / `close_reflex_max_s` | 0,10 / 0,16 | Retardo del reflejo cercano |
| `distant_reflex_start_px` / `span_px` / `extra_s` | 180 / 240 / 0,30 | Extra de reflejos lejanos (180 → 420 px) |
| `settle_enabled` / `settle_min_distance_px` | true / 96 | Activa el desvío inicial y su distancia mínima |
| `settle_offset_px` / `settle_min_s` / `settle_max_s` | 8 / 0,15 / 0,30 | Desvío perpendicular y tiempo de cierre |
| `settle_expected_multiplier` / `settle_expected_window_s` | 0,5 / 1,5 | Desvío reducido si te vuelve a ver enseguida |
| `lead_enabled` / `lead_min_fraction` / `lead_max_fraction` | true / 0,2 / 0,8 | Predicción de movimiento y rango por entrenamiento |
| `lead_smoothing_steps` / `lead_max_px` / `bullet_speed_px_s` | 4 / 24 / 1400 | Suavizado de velocidad, tope de adelanto y velocidad de bala usada en el cálculo |
| `walking_spread_multiplier` | 1,5 | Multiplicador del círculo de error en movimiento |
| `strafe_enabled` / `distance_px` / `seconds` / `pause_s` / `cooldown_s` | true / 40 / 1,25 / 0,25 / 1,25 | Strafe en banda (recorrido, duración, pausa y cooldown) |
| `relocate_enabled` / `relocate_chance` | true / 0,6 | Activa la reubicación tras ráfaga y su probabilidad |
| `relocate_cooldown_s` / `relocate_distance_min_px` | 2,0 / 96 | Cooldown entre reubicaciones y recorrido mínimo |
| `relocate_angle_min_deg` / `relocate_angle_max_deg` | 65 / 135 | Ángulo del nuevo punto alrededor del jugador |
| `relocate_move_min_s` / `relocate_move_max_s` / `relocate_stop_px` | 3 / 4 / 24 | Ventana de movimiento y radio para dar por llegado el destino |
| `abandon_enabled` / `abandon_health_ratio` | true / 0,3 | Activa la huida y el umbral de vida |
| `abandon_recovery_margin` / `abandon_distance_px` / `abandon_fight_range_ratio` | 0,1 / 192 / 1,3 | Margen para volver a pelear, tramo de huida y alcance de respuesta |
| `scan_min_s` / `scan_max_s` / `scan_hold_s` / `scan_angle_deg` | 0,45 / 0,8 / 0,45 / 110 | Barrido de mirada en reposo (intervalo, duración del vistazo y amplitud) |
| `rear_scan_every` / `scan_turn_deg_s` | 3 / 300 | Un vistazo hacia atrás cada N y velocidad de giro del barrido |
| `weapon.trigger_rounds_min` / `max` | 6 / 10 | Balas por ráfaga de lejos (actualizado a ZS) |
| `weapon.trigger_pause_min_s` / `max_s` | 0,08 / 0,15 | Pausa entre ráfagas de lejos (actualizado a ZS) |

**Perillas que se mantienen de la iteración anterior:**

| Perilla | Valor | Qué cambia |
|---|---|---|
| `reaction_min_s` / `reaction_far_s` / `reaction_angle_s` | 0,33 / 0,25 / 0,17 | Retardo base, extra por distancia y extra por ángulo |
| `reaction_close_px` | 80 | Distancia a la que empieza a sumar el extra por distancia |
| `aim_track_lerp` | 0,07 | Velocidad de la mira por frame (más = te sigue mejor) |
| `aim_radius_min_px` / `per_shot_px` / `max_px` | 16 / 2,5 / 32 | Círculo de error: radio inicial, crecimiento por tiro y tope |
| `aim_radius_decay_px_s` | 20 | Rapidez con que se cierra el círculo en las pausas |
| `hit_react_min_s` / `hit_react_max_s` | 0,25 / 0,40 | Reacción al ser herido desde fuera de su vista |
| `preferred_min_px` / `preferred_max_px` | 90 / 220 | Banda de distancia que intenta mantener |
| `reload_retreat_px` / `reload_retreat_speed` | 160 / 95 | Retirada durante la recarga |
| `max_pursuit_distance_px` | 640 | Límite de persecución desde su spawn |
| `weapon.damage` / `rpm` / `magazine` / `reload_time_s` / `range_px` | 8 / 600 / 20 / 1,8 / 360 | Arma del acechador |
| `weapon.falloff` | `0:1, 200:1, 300:0.6, 360:0.3` | Caída de daño de su subfusil |
| `weapon.burst_min_s` / `burst_max_s` / `burst_pause_*` | 0,35–0,65 / 0,45–0,85 | Ráfaga por tiempo (cerca) y su pausa |
| `weapon.trigger_full_auto_px` | 200 | Distancia a partir de la cual usa ráfaga por balas |

**Desvíos conscientes respecto de Zero Sievert (M1):**

- **Banda y círculo de error**: ZS usa `spacing` por ratios del arma (`near_ratio 0,2`, `far_ratio 1,05`), histéresis y `recoil_radius_*` de 12–22 px; mantenemos 90–220 px y 16→32 px porque ya están probados con el jugador top-down sin ADS. El daño del subfusil también está reescalado a píxeles.
- **Reflejos base**: ZS `hunter_skilled` usa mínimo 0,25 s + 0,167–0,30 s por distancia + 0,15–0,333 s por ángulo y `aim_factor 1,3`; conservamos 0,33 / 0,25 / 0,17 para no volver al bot un laser al sumar lead y settle.
- **Ráfaga cercana**: ZS `hunter` usa `burst_min/max 0,3–6 s` y `burst_extra 0,6`; dejamos 0,35–0,65 s con pausa 0,45–0,85 s para que el intercambio a corta distancia sea legible.
- **Relocation**: ZS la modela como táctica con peso dentro de `tactics` y `hunter.relocate_after_burst: false`; acá se dispara tras una ráfaga con probabilidad 0,6 y cooldown 2 s para que se note en playtest. `relocate_chance`, `bullet_speed_px_s` 1400 y `settle_expected_window_s` 1,5 son perillas nuestras para aproximar el comportamiento.
- **Abandono**: ZS agrega `cooldown_seconds 15` y `abandonment` con tramos de 192 px; no implementamos el cooldown de 15 s (el bot queda en modo huida mientras esté bajo 30 % y vuelve a pelear al superar 40 %).
- **Vida del acechador**: ZS `hunter_skilled` usa `hp {human_medium}` (65); nuestro bot mantiene 100 HP por balance del slice.
- **Sigilo M1**: oído, investigación y visión son los del slice (sin atenuación por paredes ni búsqueda de escondites); los reflejos cercano/lejano, lead, settle, giro, barrido y tácticas nuevas sí están activos en combate.

**Pendiente de Zero Sievert (aún no implementado):** cobertura y asomarse (`cover`, `peek_weight 6`, `peek` 40 px / `max_path` 64), supresión por balas cercanas (`suppression`: 3 casi-fallos ≤32 px en 1,2 s, presiones 0,25/0,45, decaimiento 0,18/s, umbral 0,6), puerta de cámara (`camera_enabled`), `min_far_effectiveness 0,4`, `reload_push` (avanzar cuando el jugador recarga), oído con atenuación por paredes y alcances de `hunter` (caminar 168 / correr 336), investigación de escondites (`search_seconds 35`, `lost_contact_seconds 12`), rasgos individuales (`traits` en pools assault/opportunist/patient/mobile/survivalist), comunicación entre aliados, y estadísticas finas de `hunter_skilled` (`recoil_crosshair_delay 0,12`, `recoil_radius 12–22`, `recoil_crosshair_speed 2`, `prob_attack 1,7`). Se priorizan según lo que pida el playtest; no tiene sentido replicar cobertura, supresión o aliados hasta que el M1 tenga esos sistemas.

## 17.5 Niebla de guerra y modo debug

- **Qué se ve:** el mundo (piso, paredes, arbustos, loot, jugador y acechadores) solo se dibuja dentro del **cono de visión** del jugador (`player.vision_range_m` / `vision_half_angle_deg`, ocluido por paredes con raycast) más un **círculo cercano** de `fog.self_radius_m` (1,75 m = 56 px) alrededor del jugador. Fuera de ese polígono se pinta la niebla (`fog.color`, `fog.alpha` 0,96).
- **Capas:** la niebla (`FogOfWarLayer`, z 11) tapa el mundo y el overlay (z 1 y z 10: anillos de ruido reales, ruta del acechador, trazadoras y la UI del acechador), pero queda debajo de la mira (z 12), de los marcadores de sonido percibido (z 13) y del HUD (`CanvasLayer`). Los marcadores de sonido se siguen viendo porque son información que el jugador ya oyó.
- **No afecta la lógica:** la IA del acechador, el oído, el loot y la extracción usan sus propias reglas; la niebla es solo presentación y los tests headless corren igual.
- **Modo debug "ver todo" (como antes):** `data/tuning.json` → `debug.reveal_all: true` arranca sin niebla, o **F3** en partida la activa/desactiva en caliente (el HUD avisa cuando está desactivada). Los demás flags de `debug` (`show_cones`, `show_sound_rings`, `show_stalker_state`, `show_stalker_path`, `show_stalker_aim`) siguen independientes.
- **Cómo se dibuja:** `Perception.visibility_polygon()` lanza 31 rayos en el cono (hasta el alcance o la pared) y 24 rayos en el resto del círculo (hasta `self_radius_m` o la pared), y devuelve un polígono en estrella alrededor del jugador. La capa de niebla pinta el complemento con cuñas entre rayos consecutivos hasta un radio exterior que cubre toda la pantalla.
- **Perillas:** `fog.self_radius_m`, `fog.alpha`, `fog.color` y `debug.reveal_all` en `data/tuning.json`.

## 17.6 Controles nuevos

| Tecla | Acción |
|---|---|
| Ratón | Mover la mirilla libre por todo el mapa y apuntar (el cursor del sistema se oculta) |
| 1 / 2 / 3 | Pistola / Subfusil / Fusil |
| R | Recargar |
| H | Curar con Vendaje |
| Clic izquierdo | Disparar (mantener en subfusil y fusil) |
| F3 | Niebla de guerra on/off (modo debug: ver todo) |

## 17.7 Pendiente

- Munición y armas como loot, y loadout desde el depósito (con el loop offline).
- Sonidos de disparo, recarga, impacto y dolor.
- Retroceso con patrón fijo y aprendible por arma (hoy la parte lateral es aleatoria).
- **Mirilla (pendientes de Zero Sievert):** tinte por bando (hostil/neutral/amigo) con opción daltonismo, radio de «miopía» de la mira (`Crosshair Myopia`), opción `raw_mouse` y desplazamiento de cámara hacia la mira (`default_extend_view`).
- **DMR y sniper**: sumarlos como armas separadas, **solo semiautomáticas** (sin fuego sostenido), con más daño por tiro, cadencia y cargador propios; en Zero Sievert los DMR rondan 240–450 rpm y los sniper son de cerrojo (36–60 rpm).
- Hitboxes, penetración, rebote y armadura.
- Feedback de impacto en el acechador (sangre/partículas) y números de daño opcionales.
- Estados de arma: encasquillarse, recarga cancelable, golpe cuerpo a cuerpo.

---
**Navegación:** [[README|Índice]] · Anterior: [[16 - Guía de playtest M1]] · Siguiente → [[18 - Referencia técnica Zero Sievert]]
