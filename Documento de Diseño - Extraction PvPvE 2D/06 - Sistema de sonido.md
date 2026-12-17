# 06 — Sistema de sonido

## 6.1 Modelo base: alcance fijo
- Cada evento de sonido tiene un radio definido y el **servidor** decide qué jugadores lo perciben.
- Ventajas: justo y predecible, simple en red, resistente a trampas, y hace que el equipamiento tenga valor concreto.

## 6.2 Enfoque híbrido (para conservar la ambigüedad)
1. El **alcance es fijo** y lo decide el servidor según el equipo.
2. Dentro del alcance, la información es **imprecisa** (margen de error en la posición o solo la dirección general).
3. La precisión **mejora con la cercanía**.
4. Los auriculares extienden el **alcance**, no la precisión.
5. El servidor mezcla **ruidos de ambiente** (viento, animales, ramas) para generar falsos positivos.

## 6.3 Familias de auriculares
Regla de diseño: **cerca o lejos, nunca ambos a la vez.**

| Tipo | Rol | Fortaleza | Debilidad |
|---|---|---|---|
| **De cercanía** | Sigiloso | Oye pasos, respiración y movimientos suaves con claridad en radio corto | Ciego a lo lejano; un tiroteo a distancia llega como murmullo |
| **De distancia** | Explorador/francotirador | Capta disparos, motores y movimiento lejano con poco detalle | Lo cercano suena apagado; vulnerable a quien se acerca en silencio |

## 6.4 Fuentes de impredecibilidad (basadas en el entorno y el equipo, no en azar puro)
- Rendimiento variable según el entorno (campo abierto vs. interiores).
- Interferencia por anomalías, tormentas o emisiones.
- Saturación: un disparo cercano "aturde" auriculares de distancia unos segundos.
- Desgaste o estática en modelos baratos.

## 6.5 Sin auriculares
Debe ser viable: alcance corto y neutro, mayor dependencia de la vista y el ambiente.

## 6.6 Pendiente
Definir la **tabla de ruidos** (cuánto suena caminar, correr, lootear, disparar, etc.).

---
**Navegación:** [[README|Índice]] · Anterior: [[05 - Información como equipamiento]] · Siguiente → [[07 - Diseño de ítems]]
