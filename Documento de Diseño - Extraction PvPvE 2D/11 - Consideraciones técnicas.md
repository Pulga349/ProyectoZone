# 11 — Consideraciones técnicas

- **Servidor autoritativo** y arquitectura pensada contra trampas desde el día uno.
- El servidor envía a cada cliente **solo lo que ese jugador puede percibir** (visión y sonido).
- Predicción del cliente y reconciliación para armas de proyectil.
- Cada zona es una instancia; el traspaso entre zonas debe conservar el estado y evitar duplicación de ítems.
- Diseñar con **datos configurables** (ítems, facciones, reglas de lugares, zonas).
- Motores posibles: **Godot** (gratuito y cómodo para 2D) o **Unity** con Netcode/Mirror/FishNet/Photon.
- Partidas cortas (10 a 15 minutos) y 8 a 16 jugadores por mapa como referencia inicial.

> **Bajada a tierra:** ver [[15 - Punto de partida técnico]] para la decisión de motor, arquitectura del prototipo y primeros pasos concretos.

---
**Navegación:** [[README|Índice]] · Anterior: [[10 - Campamentos, pueblos y puestos de avanzada]] · Siguiente → [[12 - Alcance y plan de prototipado]]
