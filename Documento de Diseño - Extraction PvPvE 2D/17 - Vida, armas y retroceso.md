# 17 — Vida, armas y retroceso

> Sistemas implementados en el slice local. Todo se ajusta desde `data/weapons.json` y `data/tuning.json`, sin tocar código.

## 17.1 Vida

- Jugador: **100 HP**, barra en el HUD y flash rojo al recibir daño.
- El acechador ataca cuerpo a cuerpo solo en persecución: **16 de daño cada 1 s** dentro de **48 px**.
- Muerte (provisoria, M1): se resetea la vida y volvés al spawn. **No se pierde loot todavía**; eso llega con el loop offline.
- Curación: **H** consume un *Vendaje* del inventario y cura **35**. No hay regeneración pasiva.
- El acechador tiene **100 HP**, barra sobre el cuerpo cuando está herido, se puede abatir y **reaparece a los 12 s** en su spawn.
- El daño del jugador es por disparo (hitscan) y el del acechador por contacto; no hay daño por caída ni por distancia todavía.

## 17.2 Armas

| Arma | Modo | Daño | Cadencia | Cargador | Reserva | Recarga | Alcance |
|---|---|---|---|---|---|---|---|
| **Pistola** | semiautomática | 26 | 320 rpm | 12 | 60 | 1,3 s | 520 px |
| **Subfusil** | automática | 15 | 760 rpm | 30 | 120 | 1,9 s | 460 px |
| **Fusil** | semiautomática | 55 | 120 rpm | 10 | 40 | 2,2 s | 720 px |

- Cambio con **1 / 2 / 3**; recarga con **R** (también automática al vaciar el cargador).
- El alcance está en píxeles: 32 px = 1 m (pistola ≈ 16 m, fusil ≈ 22 m).
- El ruido del disparo escala con el arma: pistola 28 m, subfusil 32 m, fusil 40 m.

## 17.3 Modelo de retroceso

La idea es que el **primer disparo sea preciso** y que sostener fuego tenga un costo visible:

1. **Retroceso acumulado (`recoil_vec`)**: cada disparo suma un vector en pantalla con una subida fija (`recoil_kick_px`) y una desviación lateral aleatoria (`recoil_side_px`). Ese vector se aplica a la dirección del disparo usando una referencia de 600 px, así la subida se siente igual apuntando hacia cualquier lado.
2. **La mira es la dirección real**: el retroceso desplaza la dirección de apuntado (ratón + retroceso), y tanto la mira dibujada como la línea tenue de dirección y los disparos usan esa dirección. En ráfaga la mira **sube y se despega del cursor**; se compensa bajando el ratón. Al soltar, vuelve sola.
3. **Tope (`recoil_max_px`)**: la subida se estanca; el arma no termina apuntando al cielo.
4. **Recuperación (`recoil_recovery_px_s`)**: al soltar, el vector vuelve a cero. El subfusil recupera lento y acumula en ráfaga; la pistola recupera rápido; el fusil recupera todavía más lento y cada disparo deja la mira arriba, así que dos tiros seguidos acumulan subida.
5. **Bloom (`spread_*`)**: además del retroceso, cada disparo abre un cono aleatorio que se cierra solo. La mira dibujada se abre con el bloom.
6. **Movimiento (`move_spread_multiplier`)**: disparar corriendo abre más el cono que disparar quieto.
7. **Shake de cámara (`camera_shake_px`)**: patea la cámara por disparo y por daño recibido; es el golpe “físico” del arma.
8. **Disparo automático**: con el subfusil, mantener el clic dispara a cadencia completa mientras el gatillo esté apretado (el clic se lee en `_input`, antes de la UI, así el HUD no se lo come). Las semiautomáticas tienen un buffer de gatillo de 0,14 s para no perder un clic justo antes de que termine el cooldown.

**Valores actuales de retroceso** (`data/weapons.json`):

| Perilla | Pistola | Subfusil | Fusil |
|---|---|---|---|
| `recoil_kick_px` (subida por disparo) | 12 | 6 | **46** |
| `recoil_side_px` (desvío lateral) | 4 | 3 | **9** |
| `recoil_max_px` (tope) | 24 | 40 | **92** |
| `recoil_recovery_px_s` (recuperación) | 90 | 55 | **38** |
| `spread_per_shot_deg` / `spread_max_deg` | 1,6 / 7 | 0,8 / 7,5 | **3,2 / 10** |
| `camera_shake_px` | 2,2 | 1,4 | **4,6** |

Referencia: 600 px = 1 radián de desvío, o sea `recoil_max_px = 92` ≈ 8,7° de subida máxima; a 180 px de la mira se ven ~27 px de desplazamiento. El fusil pega un golpe seco por disparo y, si spameás clics, la mira trepa y tarda en volver; el subfusil trepa de a poco mientras mantenés el clic; la pistola apenas se mueve.

**Cómo leer las perillas:**

- Si el fusil “patea demasiado”: bajar `recoil_kick_px` o `recoil_max_px`, o subir `recoil_recovery_px_s`.
- Si el fusil “no se siente”: subir `recoil_kick_px` / `recoil_max_px`, o bajar `recoil_recovery_px_s` (tarda más en volver y acumula más entre disparos).
- Si el subfusil “no se siente”: bajar `recoil_recovery_px_s` (acumula más) o subir `recoil_kick_px`.
- Si los tiros se sienten injustos: bajar `spread_per_shot_deg` y `spread_max_deg`; si se sienten demasiado precisos, al revés.
- La pistola debería premiar el disparo pausado; el subfusil, controlar la ráfaga; el fusil, un disparo por vez.

## 17.4 Controles nuevos

| Tecla | Acción |
|---|---|
| 1 / 2 / 3 | Pistola / Subfusil / Fusil |
| R | Recargar |
| H | Curar con Vendaje |
| Clic izquierdo | Disparar (mantener en el subfusil) |

## 17.5 Pendiente

- Munición y armas como loot, y loadout desde el depósito (con el loop offline).
- Sonidos de disparo, recarga, impacto y dolor.
- Retroceso con patrón fijo y aprendible por arma (hoy la parte lateral es aleatoria).
- Daño por distancia, hitboxes, penetración y rebote.
- Feedback de impacto en el acechador (sangre/partículas) y números de daño opcionales.
- Estados de arma: encasquillarse, recarga cancelable, golpe cuerpo a cuerpo.

---
**Navegación:** [[README|Índice]] · Anterior: [[16 - Guía de playtest M1]]
