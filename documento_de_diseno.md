# Documento de Diseño — Extraction PvPvE 2D (título provisorio)

> Estado: **borrador de diseño conceptual**. Todo lo aquí escrito es una base para iterar, no una especificación cerrada.
> Los tiers, números y valores concretos están pendientes de prototipado y pruebas.

---

## 1. Visión general

### 1.1 Concepto
Juego online **PvPvE en 2D con vista isométrica/top-down**, inspirado en la atmósfera de *Stalker* y *Zero Sievert*, con el riesgo y la recompensa de los *extraction shooters* (*Tarkov*), pero con un **loop corto, claro y divertido**.

### 1.2 Referentes
- **Zero Sievert / Stalker:** atmósfera, tensión por lo desconocido, exploración, anomalías.
- **Tarkov:** perder lo que llevás, información como equipamiento (auriculares, miras).
- **Rob Run:** loop de extracción acortado a lo que divierte (extraction shooter de temática criminal con mapas de extracción fijos y loot directo, sin evaluar su valor).
- **Rust (solo como inspiración parcial):** base propia que puede ser atacada.

### 1.3 Fantasía central
> Un carroñero que arriesga todo en cada salida a una zona prohibida, donde el mayor peligro no es solo el entorno, sino qué hacen los demás para sobrevivir. Podés jugar sigiloso o agresivo, y ambos caminos son válidos.

### 1.4 Pilares de diseño
1. **Riesgo y recompensa legibles:** la apuesta se entiende en un segundo.
2. **Atmósfera de tensión:** sonido ambiguo, visión limitada, "¿son solo hojas?".
3. **Libertad del jugador:** moverse entre zonas, elegir estilo, elegir facción.
4. **Sigilo y PvP en igualdad de condiciones:** ningún estilo es estrictamente superior.
5. **Simpleza:** recortar todo lo que no refuerza lo anterior.

---

## 2. Loops de jugabilidad

### 2.1 Loop de minuto a minuto
Escuchar y mirar → avanzar con cautela → decidir pelear o evitar → lootear → volver a escuchar.

### 2.2 Loop de partida
Prepararse (qué llevar) → entrar → objetivo/loot → sobrevivir → extraer.

- **Incentivo hacia adentro:** mejor loot en zonas más profundas, objetivos valiosos.
- **Presión hacia afuera:** emisiones, cierre de zonas, escasez de recursos, ruido que atrae PvE.
- **Decisiones clave:** la primera (qué llevás) y la última (cuándo salís).

### 2.3 Loop de meta
Con lo obtenido se mejora la base, el equipo y la reputación, lo que permite acceder a zonas más peligrosas.

---

## 3. Riesgo y pérdida

### 3.1 Dentro de la partida
- Al morir se pierde **el equipamiento que llevabas y lo looteado**.
- Compensación sugerida: un **kit básico de seguro** para evitar quedar en cero y reducir el efecto bola de nieve.

### 3.2 La base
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

## 4. Sigilo vs. PvP: equilibrio

### 4.1 Principio
Cada estilo tiene su moneda y su costo; ninguno es estrictamente mejor.

| | Sigiloso | Agresivo |
|---|---|---|
| **Gana** | Loot seguro, bajo perfil, extracciones limpias | Loot de otros jugadores, control de zonas |
| **Arriesga** | Ser descubierto sin poder defenderse | Gastar munición y salud, atraer atención |
| **Limitación natural** | Carga poco o es lento | Es ruidoso y visible |

### 4.2 Hacer viable al sigiloso
- Sigilo como habilidad real: agacharse, moverse lento, esconderse en arbustos/sombras, apagar la linterna.
- Loot propio del sigilo (cajas con alarma, objetos frágiles, documentos).
- Evitar peleas debe ser rentable: el loot principal está en el mapa, no en los cuerpos.
- Herramientas de distracción (piedras, señuelos sonoros).
- Posibilidad de escape (humo, ruido de fondo, zonas donde perderse).

### 4.3 Hacer viable al agresivo
- Matar vale la pena, pero no es lo único (el loot de cuerpos no supera al de explorar bien).
- Pelear tiene costo real: el tiroteo hace ruido y atrae jugadores y PvE.
- Zonas calientes opcionales de alto riesgo y alta recompensa.

### 4.4 El PvE como regulador
- **Castiga el ruido:** los tiroteos atraen amenazas.
- **Castiga la pasividad:** emisiones y presión de tiempo obligan a moverse.
- **Crea cruces forzados:** rutas de extracción donde ambos estilos coinciden.

### 4.5 Riesgo a monitorear
Que el sigilo sea aburrido (mucha espera) o que el agresivo domine por puntería. Medir en pruebas qué estilo obtiene más loot por partida.

---

## 5. Información como equipamiento

**Principio:** todo lo que da información o ventaja también expone al jugador o le quita otra cosa.

| Equipo | Ventaja | Costo |
|---|---|---|
| Auriculares | Oír más | Ocupan slot; si son caros, son un blanco valioso |
| Mira con zoom | Ver más lejos en el cono de visión | Reduce visión periférica/cercana |
| Láser | Apuntar mejor y más rápido | Visible desde lejos |
| Linterna / fuentes de luz | Ver en la oscuridad | Delata la posición |

**Reglas de equilibrio:**
1. Ventajas de nicho, no un "mejor siempre".
2. El zoom tiene tradeoff real (más lejos, menos a los costados).
3. La luz es una decisión, no un valor por defecto.
4. Lo que delata (láser, linterna) se ve de lejos pero con cono estrecho o alcance máximo.
5. Los ítems de información son escasos o caros: llevarlos es una apuesta.

**Idea adicional:** camuflaje contra la luz (ropa oscura que reduce visibilidad en sombras a costa de protección).

---

## 6. Sistema de sonido

### 6.1 Modelo base: alcance fijo
- Cada evento de sonido tiene un radio definido y el **servidor** decide qué jugadores lo perciben.
- Ventajas: justo y predecible, simple en red, resistente a trampas, y hace que el equipamiento tenga valor concreto.

### 6.2 Enfoque híbrido (para conservar la ambigüedad)
1. El **alcance es fijo** y lo decide el servidor según el equipo.
2. Dentro del alcance, la información es **imprecisa** (margen de error en la posición o solo la dirección general).
3. La precisión **mejora con la cercanía**.
4. Los auriculares extienden el **alcance**, no la precisión.
5. El servidor mezcla **ruidos de ambiente** (viento, animales, ramas) para generar falsos positivos.

### 6.3 Familias de auriculares
Regla de diseño: **cerca o lejos, nunca ambos a la vez.**

| Tipo | Rol | Fortaleza | Debilidad |
|---|---|---|---|
| **De cercanía** | Sigiloso | Oye pasos, respiración y movimientos suaves con claridad en radio corto | Ciego a lo lejano; un tiroteo a distancia llega como murmullo |
| **De distancia** | Explorador/francotirador | Capta disparos, motores y movimiento lejano con poco detalle | Lo cercano suena apagado; vulnerable a quien se acerca en silencio |

### 6.4 Fuentes de impredecibilidad (basadas en el entorno y el equipo, no en azar puro)
- Rendimiento variable según el entorno (campo abierto vs. interiores).
- Interferencia por anomalías, tormentas o emisiones.
- Saturación: un disparo cercano "aturde" auriculares de distancia unos segundos.
- Desgaste o estática en modelos baratos.

### 6.5 Sin auriculares
Debe ser viable: alcance corto y neutro, mayor dependencia de la vista y el ambiente.

### 6.6 Pendiente
Definir la **tabla de ruidos** (cuánto suena caminar, correr, lootear, disparar, etc.).

---

## 7. Diseño de ítems

- **Versión inicial:** ítems simples, sin tiers.
- **Evolución:** tiers para todo (auriculares, armas, mochilas, linternas, miras) tras iterar.
- **Recomendación técnica:** definir cada ítem como **datos, no lógica** (ej. alcance, precisión, penalizaciones), de modo que los tiers sean solo cambios de valores.

---

## 8. El mundo

### 8.1 Estructura: anillos de riesgo creciente
El mundo se organiza en **anillos concéntricos**:

| Anillo | Tamaño de mapa | Densidad de jugadores | Carácter |
|---|---|---|---|
| **Zona novatos** (exterior) | Pequeño | Baja | Tutorial jugable, bajo riesgo, encuentros frecuentes |
| **Zona intermedia** | Mediano | **Alta** | Corazón del PvP entre humanos |
| **Núcleo veteranos** (interior) | Grande | Baja | Dominado por facciones de IA en hotspots; el jugador es un intruso |

> **Nota:** el mapa de referencia es solo un ejemplo visual. Lo importante es la estructura de anillos y la libertad de movimiento, no el diseño concreto.

### 8.2 Libertad del jugador (principio rector)
- Un veterano **puede volver** a la zona de novatos.
- Un novato **puede ir** al núcleo si quiere.
- Se puede **avanzar de anillo dentro de una misma partida**.

### 8.3 Cómo sostener esa libertad sin romper el equilibrio
- **Veteranos farmeando novatos:** el loot exterior es de bajo valor; el equipo caro del veterano lo marca como objetivo; opcionalmente, reputación/marca por matar repetidamente a jugadores mucho más débiles.
- **Novatos en el núcleo:** apuesta legítima; entrar con poco equipo facilita pasar inadvertido y arriesga poco.
- **Todos al centro:** cada anillo tiene loot **distinto, no solo mejor** (materiales, planos, ítems exclusivos), para dar razones de visitar todos.

### 8.4 Zonas separadas con transiciones sutiles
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

### 8.5 Extracciones
- Extracciones fijas en anillos exteriores.
- **Extracciones desbloqueables** en zonas interiores mediante **mini misiones** o ayudando a una facción.
- Posibles costos de uso: un objeto, una activación ruidosa, un tiempo de espera expuesto.
- Posibilidad de que una extracción quede "quemada" o marcada un tiempo tras usarse.
- Diseñar para que avanzar hacia adentro no vuelva la salida un castigo.

### 8.6 Ideas de ambiente
- Ríos y agua como ruido que puede tapar pasos propios o ajenos.
- Emisiones desde el núcleo como "reloj" que empuja a salir.
- Sectores dentro de cada anillo con ambientes distintos (granjas, ruinas, fábricas, pantano) para dar variedad.

---

## 9. Facciones

### 9.1 Facciones de IA
- Dominan el **núcleo**, peleando entre sí en **hotspots**.
- Resuelven la baja densidad de jugadores en el mapa grande.
- Generan dinámicas emergentes (el "tercero en discordia", infiltración mientras pelean).

**Cuidados:**
- Definir qué quieren y por qué pelean (justifica los hotspots).
- IA **legible**: patrullas con rutas aprendibles, puntos ciegos, comportamientos explotables.
- Evitar que el núcleo sea un muro de dificultad.
- Que el espacio entre hotspots no esté vacío (anomalías, PvE ambiental, pequeño loot).

### 9.2 El jugador y las facciones
- En algún punto de la **historia principal** el jugador elige facción.
- Cada facción da una **ventaja de estilo de juego, no de poder bruto**, con su costo.

**Ejemplos de ventajas (provisorios):**

| Facción (ejemplo) | Ventaja | Costo |
|---|---|---|
| Rastreadores | Pasos silenciosos, ven huellas recientes | Menos carga o peor armadura |
| Soldados del muro | Mejor equipo defensivo, extracciones propias | Más ruidosos y visibles |
| Chatarreros | Mejor valoración y rendimiento de loot | Armas básicas, dependen de evitar peleas |
| Fanáticos del núcleo | Resistencia a anomalías y emisiones | Más hostilidad de las demás facciones |

**Reglas:**
- La elección tiene peso real, pero es reversible con un precio (reputación, equipo, tiempo).
- No obliga al PvP entre jugadores de bandos distintos.
- No reemplaza a la zona como filtro de riesgo.
- Las ventajas se definen como **datos** (paquetes de modificadores).
- Incentivos para que ninguna facción quede vacía (loot o extracciones exclusivas).

---

## 10. Campamentos, pueblos y puestos de avanzada

### 10.1 Campamentos de facción en el núcleo
- Funcionan como **puntos de respiro** y refugio parcial.
- Permiten **extracciones cercanas** desbloqueables ayudando a la facción.
- Dividen el mapa en zonas "seguras" para una u otra facción.

### 10.2 Qué significa "seguro"
Se opta por **seguridad parcial**: el campamento protege con su guardia de IA, que responde a quien ataque, pero no bloquea el combate con una regla mágica.

**Cuidados:**
- Los servicios (curación, reabastecimiento) tienen precio, para que no sean refugios eternos.
- Pocos campamentos pero significativos.
- Evitar el *campeo* desde afuera de la puerta.

### 10.3 Dos tipos de lugar

| Tipo | Comportamiento | Tensión |
|---|---|---|
| **Pueblos** | Tolerancia con reglas; conviven distintas facciones | No romper las reglas; infiltración y comercio |
| **Puestos de avanzada** | Hostiles por bando; atacan a la facción rival a la vista | Entrar como intruso y salir con vida |

### 10.4 Reglas dentro de un pueblo (ejemplos)
- No disparar.
- No robar.
- Restricciones de ambiente (no correr con el arma en alto, ciertos ítems prohibidos).
- Servicios con precio (comercio, curación, reparación).

**Principio:** romper una regla es **una opción, no un bloqueo**. Se castiga con persecución de la guardia, pérdida de reputación o marca temporal, lo que genera decisiones y no limitaciones.

### 10.5 Comunicación al jugador
- Señales visuales (banderas, carteles, colores, tipos de muros).
- Señales sonoras (ambiente de gente vs. silencio/sirenas).
- Aviso claro al entrar (guardia, frase, cambio de ambiente).

### 10.6 Riesgos de diseño
- Puestos hostiles que sean muros de dificultad: deben ser **desafíos con solución** (puntos ciegos, patrullas con patrones).
- Pueblos como zonas de campeo: la guardia cubre un radio alrededor.
- Exceso de reglas: pocas, claras, y variables entre pueblos.
- Facción como pasaporte automático: usar **reputación** como valor que se gana o se pierde.

### 10.7 Territorio
- **Etapa inicial:** campamentos fijos y control estático.
- **Etapa posterior:** territorio dinámico (campamentos que cambian de manos, misiones emergentes para recuperarlos).

---

## 11. Consideraciones técnicas

- **Servidor autoritativo** y arquitectura pensada contra trampas desde el día uno.
- El servidor envía a cada cliente **solo lo que ese jugador puede percibir** (visión y sonido).
- Predicción del cliente y reconciliación para armas de proyectil.
- Cada zona es una instancia; el traspaso entre zonas debe conservar el estado y evitar duplicación de ítems.
- Diseñar con **datos configurables** (ítems, facciones, reglas de lugares, zonas).
- Motores posibles: **Godot** (gratuito y cómodo para 2D) o **Unity** con Netcode/Mirror/FishNet/Photon.
- Partidas cortas (10 a 15 minutos) y 8 a 16 jugadores por mapa como referencia inicial.

---

## 12. Alcance y plan de prototipado

**Regla principal:** no empezar por el online completo ni por el loot. Primero, un encuentro entre dos jugadores en un mapa pequeño que sea tenso y divertido.

**Orden sugerido:**
1. Prototipo local o de 2 a 4 jugadores en un mapa chico (un solo sector).
2. Probar el núcleo: movimiento, sigilo, sonido por alcance fijo, visión por cono, extracción.
3. Sumar PvE básico como regulador (atrae el ruido).
4. Sumar equipamiento de información (auriculares, miras, luces).
5. Base como depósito seguro y progresión simple.
6. Pruebas con jugadores reales; medir si el sigilo y el PvP están equilibrados.
7. Recién después: segundo anillo, transiciones, facciones, pueblos y puestos, historia principal.

**Diferido para etapas posteriores:**
- Tiers de ítems.
- Raids a bases y riesgo de depósito.
- Territorio dinámico.
- Historia principal y elección de facción.
- Justicia entre jugadores (recompensas por criminales).

---

## 13. Preguntas abiertas

1. **Visibilidad entre jugadores:** ¿los encuentros son a distancia (luces, láseres, sonidos lejanos) o más bien sorpresivos y cercanos?
2. **Tabla de ruidos:** radios concretos de caminar, correr, lootear, disparar, etc.
3. **Raid a la base:** qué variante adoptar (A, B, C o D) y cuándo.
4. **Cruce entre zonas:** ¿puntos de tensión propios o transiciones fluidas? ¿Cuánto retraso al perseguidor?
5. **Facciones y hostilidad:** ¿la facción cambia cómo te tratan las IA, o solo da ventajas personales?
6. **Justicia en los pueblos:** ¿solo guardia de IA, o también jugadores que cobran recompensas por criminales?
7. **Identidad del mundo:** dónde estamos, qué pasó, qué se busca adentro y quiénes pelean por eso (base del worldbuilding y del tono visual).
8. **Causa de la muerte y su explicación narrativa:** por qué volvés tras morir (clones, rescatistas, reemplazo).
9. **Matchmaking y densidad:** cuántos jugadores por zona y cómo mantenerlas pobladas.
10. **Título y tono visual del juego.**

---

## 14. Resumen ejecutivo

- Juego online **PvPvE 2D isométrico** de extracción con **loop corto**.
- **Tensión por información incompleta:** sonido con alcance fijo e impreciso, visión por cono, ambigüedad ambiental.
- **Sigilo y PvP equilibrados**; el PvE regula el ruido y la pasividad.
- Información como **equipamiento con tradeoffs** (auriculares de cerca o de lejos, nunca ambos).
- **Mundo de anillos** (novatos, intermedio, veteranos) con **libertad total** de movimiento y **transiciones sutiles** entre zonas separadas.
- **Facciones** que dominan el núcleo, con **pueblos** (tolerancia con reglas) y **puestos de avanzada** (hostilidad por bando).
- **Base** como depósito, con riesgo diferido a una segunda etapa.
- Todo definido como **datos** para facilitar el balance y los tiers futuros.
- Plan: prototipar **un solo sector** y validar el loop antes de escalar.
