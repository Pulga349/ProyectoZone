# 15 — Punto de partida técnico (prototipo)

> Aterriza [[11 - Consideraciones técnicas]] y el primer tramo de [[12 - Alcance y plan de prototipado]] en decisiones concretas para empezar a construir.

## 15.1 Motor: Godot 4.x (recomendado)

**Recomendación: Godot 4.x (última estable), en 2D top-down, con GDScript.**

| Criterio | Godot 4.x | Unity |
|---|---|---|
| 2D | Nativo y muy cómodo (TileMapLayer, Y-sort, luces y oclusores 2D) | Bueno, pero más peso y configuración |
| Servidor dedicado | El mismo proyecto corre con `--headless` | Posible, con más pasos |
| Red | ENet incluido; suficiente para 8–16 jugadores con lógica propia | Ecosistema más maduro (Mirror, FishNet, Netcode) |
| Iteración | Rápida, proyecto liviano, sin cuenta ni licencia | Editor pesado, cuenta y licencias |
| Costo | Gratis (MIT) | Gratis con condiciones; cuidado con servicios pagos |
| Fricción en esta PC | Ninguna (no requiere SDK de .NET si se usa GDScript) | Requiere instalación grande y cuenta |

**Por qué no Unity (por ahora):** el cuello de botella del prototipo no es el motor sino validar el loop (sigilo, sonido, visión, extracción). Unity recién conviene si ya lo dominás o si el equipo va a crecer con gente de Unity; el costo de migrar más adelante es bajo si la lógica vive en datos y reglas puras.

**Lenguaje:** GDScript. Iteración sin paso de compilación y exportación headless directa. Si más adelante hace falta rendimiento, se optimiza lo puntual o se pasa ese módulo a C# (GDExtension/C#).

**Trampa a evitar — ¿isométrico o top-down?** Para el prototipo, **top-down 3/4 ortogonal** (estilo *Zero Sievert* / *Hotline Miami*): colisiones, conos de visión, tilemaps y arte provisional son mucho más simples. Lo isométrico queda como opción visual a evaluar después; no cambia las reglas.

## 15.2 Arquitectura objetivo del prototipo

- **Servidor autoritativo dedicado (headless):** el mismo proyecto corre como servidor con `--headless` y habla por ENet (UDP) en localhost/LAN para 2–4 clientes.
- **Cliente "tonto":** manda intención (movimiento, apuntado, acciones); el servidor simula y responde. El cliente solo renderiza; predice únicamente su propio movimiento (interpolación + reconciliación).
- **Ritmo:** simulación a 20–30 Hz, snapshots a 15–20 Hz, interpolación de ~100 ms. Ajustable en datos.
- **Percepción en el servidor (el corazón del juego):** por jugador y por tick se calcula qué percibe:
  - **Visión:** cono (ángulo + alcance) + oclusión por raycast contra paredes/obstáculos.
  - **Sonido:** cada acción emite un evento con radio fijo según su perfil de ruido; el servidor decide quién lo oye y le manda una pista imprecisa (dirección general, error que crece con la distancia, precisión que mejora al acercarse, ajustes por auriculares). Los ruidos de ambiente son pistas falsas que genera el servidor.
  - **Regla de oro:** nunca se envía al cliente una entidad que ese jugador no puede percibir; el cliente no calcula línea de vista ni radios.
- **Sesión vs. zona:** vida, inventario y estado del jugador viven en la sesión del servidor y sobreviven al cambio de zona. Cada zona es una escena/instancia independiente con su propio estado; el sonido no cruza y el traspaso lo coordina el servidor.
- **Datos, no lógica:** ítems, perfiles de ruido, armas, zonas y facciones van en JSON dentro de `data/`. Cambiar un radio o una velocidad no debe requerir tocar código.

## 15.3 Estructura de proyecto propuesta

```text
ProyectoZone/
  project.godot
  data/
    items.json
    noise_profiles.json
    tuning.json   # velocidades, visión, tiempos, debug
    zones.json    # paredes, arbustos, loot, extracción, patrulla
  scenes/
    world/sector_test.tscn
    entities/player.tscn
    entities/stalker.tscn
  scripts/
    shared/      # reglas puras: percepción, carga de datos
    game/        # slice local: mundo, jugador, acechador (luego server/ y client/)
    ui/          # HUD de debug
  tests/         # pruebas headless de reglas y datos
```

## 15.4 Datos de ejemplo

`data/noise_profiles.json` (números de arranque, a tunear):

```json
{
  "crouch":  { "radius_m": 2,  "kind": "footstep" },
  "walk":    { "radius_m": 4,  "kind": "footstep" },
  "run":     { "radius_m": 9,  "kind": "footstep" },
  "loot":    { "radius_m": 3,  "kind": "fumble" },
  "pistol":  { "radius_m": 28, "kind": "gunshot" }
}
```

`data/items.json` (ítems como modificadores, no como código):

```json
{
  "id": "headset_near",
  "slot": "headset",
  "modifiers": { "hear_near_bonus_m": 6, "hear_far_bonus_m": 0 }
}
```

## 15.5 Hoja de ruta del prototipo

| Etapa | Objetivo | Criterio de "listo" |
|---|---|---|
| **M0 — Preparación** | Instalar Godot 4.x, `git init`, proyecto que abre y corre | El proyecto vacío arranca y está versionado |
| **M1 — Slice local de un sector** | Moverse/agacharse/correr/apuntar, cono de visión con oclusión, ruido con radios visibles, loot + inventario, extracción con cuenta regresiva | Dos personas en la misma PC se stalkean y se divierten en un solo mapa |
| **M2 — Online 2–4 jugadores** | Servidor headless + 2 clientes en localhost/LAN; movimiento autoritativo; solo se envía lo percibido; sonido con imprecisión | Dos clientes se ven/oyen según las reglas, sin trampas obvias |
| **M3 — Loop completo** | Entrar → lootear → extraer → depósito; morir pierde lo llevado; kit de seguro | Una partida completa guarda y pierde ítems correctamente |
| **M4 — Pruebas de equilibrio** | 4–8 jugadores reales; medir loot por partida según estilo, aburrimiento o dominancia | Datos para ajustar radios, velocidades y loot |

**Checklist concreto de M1 (primera semana):**
1. Input: WASD, ratón para apuntar, Shift correr, Ctrl agachar, E interactuar, F linterna, clic disparar.
2. Jugador (`CharacterBody2D`) con velocidades de ejemplo: agachado 60, caminando 120, corriendo 200 (px/s, a datos).
3. `sector_test`: una sala con paredes (capa de oclusión), arbustos para esconderse, 2 contenedores de loot, 1 zona de extracción.
4. Cono de visión dibujado en debug (polígono) + raycast de oclusión, y aviso en HUD cuando alguien "te ve".
5. Eventos de ruido con anillos de debug y un log en HUD: "oíste pasos a tu izquierda (aprox.)".
6. Inventario mínimo y extracción con temporizador.
7. Un bot simple (o segundo jugador local) que reaccione al ruido.
8. Arte provisional: polígonos de colores o packs CC0 (Kenney, top-down).

## 15.6 Guardarraíles y riesgos técnicos

- **No escribir red antes de que el slice local sea divertido** (regla principal de [[12 - Alcance y plan de prototipado]]). Sí escribir la lógica de percepción y ruido como funciones puras para reutilizarla tal cual en el servidor.
- **Todo se valida en el servidor:** velocidad máxima, colisiones, línea de vista, cooldown de disparo y alcance. El cliente nunca decide si acierta un disparo ni qué entidad existe.
- **No simular acústica real:** el sonido es un sistema de información (radio fijo + imprecisión), no un motor de audio.
- **No optimizar de más:** con 16 jugadores, unos pocos raycasts por tick alcanzan; el interés se calcula por jugador y listo.
- **Diferido:** isométrico real, tiers, facciones, pueblos, territorio, raids a bases, segundo anillo, matchmaking, lag compensation avanzada.
- **Riesgo principal:** que el movimiento y la cámara se sientan mal aunque las reglas estén bien. Presupuestar tiempo de *game feel* (cámara, respuesta, sonido) dentro de M1.

## 15.7 Decisiones técnicas abiertas

1. ¿Top-down 3/4 (recomendado) o isométrico real para el prototipo?
2. ¿Pruebas online en LAN/localhost o ya un VPS barato para M2?
3. ¿GDScript (recomendado) o C#?
4. ¿Control WASD + ratón como base, con mando después?

## 15.8 Estado del esqueleto M1

El esqueleto ya está en la raíz del proyecto (`project.godot`, `data/`, `scenes/`, `scripts/`, `tests/`): sector de prueba con jugador (agacharse, correr, linterna, disparo), cono de visión con oclusión, ruido con radios visibles, loot, extracción y un acechador bot que patrulla, investiga ruidos y persigue. Cómo abrirlo, controles y pruebas headless están en el `README.md` del proyecto.

---
**Navegación:** [[README|Índice]] · Anterior: [[14 - Resumen ejecutivo]]
