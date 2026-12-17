# 08 — El mundo

## 8.1 Estructura: anillos de riesgo creciente
El mundo se organiza en **anillos concéntricos**:

| Anillo | Tamaño de mapa | Densidad de jugadores | Carácter |
|---|---|---|---|
| **Zona novatos** (exterior) | Pequeño | Baja | Tutorial jugable, bajo riesgo, encuentros frecuentes |
| **Zona intermedia** | Mediano | **Alta** | Corazón del PvP entre humanos |
| **Núcleo veteranos** (interior) | Grande | Baja | Dominado por facciones de IA en hotspots; el jugador es un intruso |

> **Nota:** el mapa de referencia es solo un ejemplo visual. Lo importante es la estructura de anillos y la libertad de movimiento, no el diseño concreto.

## 8.2 Libertad del jugador (principio rector)
- Un veterano **puede volver** a la zona de novatos.
- Un novato **puede ir** al núcleo si quiere.
- Se puede **avanzar de anillo dentro de una misma partida**.

## 8.3 Cómo sostener esa libertad sin romper el equilibrio
- **Veteranos farmeando novatos:** el loot exterior es de bajo valor; el equipo caro del veterano lo marca como objetivo; opcionalmente, reputación/marca por matar repetidamente a jugadores mucho más débiles.
- **Novatos en el núcleo:** apuesta legítima; entrar con poco equipo facilita pasar inadvertido y arriesga poco.
- **Todos al centro:** cada anillo tiene loot **distinto, no solo mejor** (materiales, planos, ítems exclusivos), para dar razones de visitar todos.

## 8.4 Zonas separadas con transiciones sutiles
- Cada zona es una **instancia/mapa independiente**; los jugadores migran entre ellas.
- Las transiciones **no deben parecer una pantalla de carga**.

**Técnicas para ocultar la transición:**
- Pasillos o cuellos de botella (túneles, puertas, puentes, alcantarillas).
- Cambio gradual de ambiente (sonido, luz, color).
- Animaciones de paso (trepar un muro, abrir una compuerta, cruzar un vado).
- Precarga por proximidad.

**Decisiones de diseño asociadas:**
- Varias transiciones por zona para evitar un único embudo.
- Breve protección al aparecer en la zona nueva (evitar *spawn camping*).
- Los perseguidores pueden seguir al jugador con un pequeño retraso, pero **no se dispara a través del límite**.
- El sonido **no cruza** entre zonas.
- Enfriamiento breve entre cruces para evitar el abuso del límite.
- Las transiciones son **lugares con identidad** (puente colapsado, túnel inundado, puerta militar), con reglas propias posibles.

**Nota técnica:** el servidor es siempre la fuente de verdad durante el cruce, para evitar duplicación de ítems o escapes de muerte.

## 8.5 Extracciones
- Extracciones fijas en anillos exteriores.
- **Extracciones desbloqueables** en zonas interiores mediante **mini misiones** o ayudando a una facción.
- Posibles costos de uso: un objeto, una activación ruidosa, un tiempo de espera expuesto.
- Posibilidad de que una extracción quede "quemada" o marcada un tiempo tras usarse.
- Diseñar para que avanzar hacia adentro no vuelva la salida un castigo.

## 8.6 Ideas de ambiente
- Ríos y agua como ruido que puede tapar pasos propios o ajenos.
- Emisiones desde el núcleo como "reloj" que empuja a salir.
- Sectores dentro de cada anillo con ambientes distintos (granjas, ruinas, fábricas, pantano) para dar variedad.

---
**Navegación:** [[README|Índice]] · Anterior: [[07 - Diseño de ítems]] · Siguiente → [[09 - Facciones]]
