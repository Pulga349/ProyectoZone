# 03 — Riesgo y pérdida

## 3.1 Dentro de la partida
- Al morir se pierde **el equipamiento que llevabas y lo looteado**.
- Compensación sugerida: un **kit básico de seguro** para evitar quedar en cero y reducir el efecto bola de nieve.

## 3.2 La base
- La base funciona como **depósito**: lo guardado ahí no se pierde al morir en partida.
- Idea original: la base solo puede perderse si **otros jugadores la asaltan** (estilo Rust).

**Problema identificado:** un raid offline es incompatible con un loop corto (injusticia, bola de nieve, complejidad de construcción y defensa).

**Opciones evaluadas (de menos a más riesgosa):**

| Opción | Descripción |
|---|---|
| **A. Raid como partida** | Atacar una base implica entrar a un mapa especial donde está activa; el dueño defiende en vivo o con trampas/bots configurados. |
| **B. Depósito seguro + expuesto** | Parte de lo guardado es 100% seguro y otra parte rinde más pero puede perderse. El jugador elige cuánto arriesgar. |
| **C. Protección con límites** | Un raid solo se lleva un porcentaje o número fijo de ítems, y luego la base queda protegida un tiempo. |
| **D. Base compartida/disputada** | Base de clan o punto central en lugar de bases individuales. |

**Decisión provisional:** para el prototipo, la base es un **depósito 100% seguro**. El riesgo de la base (preferiblemente opción B) se agrega en una segunda etapa.

**Preferencia del diseñador:** conviven la idea de *perder algo por descuido* y la de *atacar a otros*. Se podría ofrecer **infiltración sigilosa** y **asalto frontal** como dos formas de atacar una base.

---
**Navegación:** [[README|Índice]] · Anterior: [[02 - Loops de jugabilidad]] · Siguiente → [[04 - Sigilo vs PvP - Equilibrio]]
