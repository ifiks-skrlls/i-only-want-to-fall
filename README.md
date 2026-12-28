# I Only Want to Fall 0.14.0 — mundos distintos seguidos

> **0.14.0.** Dos mundos seguidos nunca son del mismo tipo (familia de terreno). Al pulsar siguiente mundo o al avanzar solo, el nuevo mundo se elige entre las familias distintas a la actual. Una familia puede volver a salir después de un mundo intermedio. Las semillas, los favoritos y la reproducibilidad de cada semilla no cambian.

## Versión 0.13.0


> **0.13.0.** El impulso acelera en la dirección en la que vuela y mira la cámara. Antes, durante el impulso la trayectoria se nivelaba hacia un rumbo fijo (la pendiente nunca bajaba de unos −9°), así que aunque picaras o apuntaras hacia abajo, el impulso te llevaba casi horizontal. Ahora la pendiente la sigue marcando el joystick, como fuera del impulso. Duración (2,6 s), enfriamiento (1 s), velocidad máxima y aceleración no cambian.

> **0.12.0** (nombre nuevo: «I Only Want to Fall», antes Wingsuit Zen). El impulso ya no se activa con doble arriba. Se activa con el botón **Impulso** (abajo a la izquierda, táctil o ratón) o con la tecla **Espacio** en PC. Mismo impulso, duración y enfriamiento que antes. Tirar hacia arriba durante el impulso sigue cancelándolo.

## Versión 0.11.0 (referencia)


> **Aviso de reconstrucción.** Esta versión **no es el ZIP original de la 0.11.0**, que no está disponible. Se reconstruyó sobre el código real de la **0.10.1** siguiendo la descripción de la 0.11.0 del documento maestro (sección 6) y corrigiendo los detalles señalados en la revisión. Puede diferir de la entrega original en detalles. Si tienes una copia local de la 0.11.0 original, compárala antes de decidir cuál usar.

Proyecto completo para Godot 4.7.2 / GDScript / Compatibility. Descomprimir, importar `project.godot` y ejecutar. Conserva la versión anterior como respaldo. Sin dependencias externas ni internet.

## Qué cambia respecto a 0.10.1

### Tres cámaras
- Botón **Cámara**, abajo a la derecha, cicla entre:
  1. **Primera persona** (la original, por defecto).
  2. **Tercera persona** con silueta low-poly, 15 m atrás y 3,4 m arriba.
  3. **Panorámica**, 105 m atrás y 28 m arriba. La silueta se escala ×2,5 para que siga viéndose a esa distancia, aunque sigue siendo pequeña.
- **Ajuste ante obstáculos:** un rayo visual desde el jugador hacia la posición de la cámara acerca la cámara al obstáculo de forma rápida y la aleja despacio cuando se despeja.
- **Retorno temporal a primera persona** cuando el hueco es tan estrecho que la cámara quedaría a menos de 5 m. Vuelve sola al despejarse.
- La cámara **no participa en físicas ni colisión**: el rayo solo decide dónde se dibuja. La colisión de vuelo usa las mismas sondas de antes.
- El modo de cámara no se guarda: al reiniciar la app vuelve a primera persona.

### Menú Ajustes (botón **Ajustes**)
- Abrirlo **pausa el vuelo y el contador** de la vuelta anterior, y silencia el viento mientras está abierto.
- Controles y valores por defecto:

| Ajuste | Rango | Por defecto |
|---|---|---|
| Sensibilidad del giro | 0,65–1,35 × | 1,00 |
| Tamaño del joystick | 64–112 px | 84 px |
| Invertir eje vertical | sí/no | no |
| Vibración visual (temblor de cámara) | sí/no | sí |
| FOV dinámico | sí/no | sí |
| Fondo planetario detallado | sí/no | sí |

- **Guardar y volar** aplica los cambios, los guarda en `user://settings_0110.cfg` y reanuda el vuelo.
- **Restaurar valores** solo rellena el formulario con los valores por defecto. No cambia nada hasta pulsar Guardar y volar.
- Si no se puede escribir el archivo, el menú sigue abierto con un aviso y los cambios siguen activos durante la sesión.

### Fondo planetario con nubes y anillos
- Dos capas nuevas en el shader de cielo del **generador 101**: bancos de nubes lejanas y dos anillos finos y cruzados. Sin geometría, luces, texturas ni colisiones nuevas. Se desactivan con «Fondo planetario detallado».
- Los generadores anteriores conservan su cielo original.

### Correcciones de la revisión
1. **Mensaje de estado sin solaparse:** el mensaje central («Choque», «IMPULSO») bajó a y=146, debajo de las dos filas de botones. Antes, a 1280×720, se solapaba con Clima/Sonido (x 590–830, y 100–134).
2. **Carrera al pulsar Reiniciar, Semillas o cargar favorito durante la transición automática:** esas acciones se ignoran mientras el avance está pendiente, y un avance diferido que ya no corresponde se cancela. «Nuevo mapa» y «Volver al mapa anterior» ya estaban protegidos.
3. **Código muerto retirado:** la pantalla «Fin del descenso» nunca se mostraba (`show_finish(true)` no se llamaba). Se quitó su overlay, sus botones y la llamada. Ningún flujo de juego cambia.
4. **FPS con `int()`** en la telemetría. **Versión 0.11.0** en `project.godot`, en el HUD y en este README.

## Lo que NO cambia
Verificado contra 0.10.1 por huella SHA-256 (`tests/check_011.py`): 23 archivos idénticos byte a byte (`boost.gd`, `wind_audio.gd`, `palette.gd`, `terrain.gd`, `formations.gd`, `seed_key.gd`, `weather.gd`, `planet_weather.gd`, `bubble.gdshader`, `scenes/main.tscn`, los dos WAV, `icon.svg`, `.gitignore` y las suites anteriores). Dentro de `main.gd` y `hud.gd`, 23 y 15 funciones (semillas, favoritos, alternancias de viento/sonido/clima, joystick, telemetría) también coinciden por hash.

Aceleración, boost de doble UP, viento sin música, desaceleración, retroceso por colisión, transición automática, retorno de 10 s, generadores históricos, RNG, semillas, favoritos y su migración: sin cambios.

Sensibilidad e invertir eje se aplican solo a la entrada: el giro y el picado. El boost de doble UP sigue leyendo el gesto físico, así que invertir el eje no cambia cuándo se activa.

## Novedades heredadas de 0.10.1
- Cielo con soles y lunas (tamaño, posición y fase por semilla) dibujados en el shader de cielo. La luz direccional coincide con el astro principal visible. Sin órbitas ni astronomía física.
- Nueve atmósferas para el generador 0.10.1: cielo abierto, amanecer dorado, mar de bruma, nubes sulfurosas, nieve mineral, noche azul, burbujas aerinas, ceniza magmática y polvo cristalino. Son decorativas: no dañan ni alteran la trayectoria. La ceniza son fragmentos cálidos, no lava líquida. La lluvia sale de la generación actual y solo se conserva en el histórico 0.10.0.
- Fenómenos 3D: una malla por condición, hasta 125 objetos en celdas de 285 m alrededor del jugador, sin colisiones ni cambios físicos.
- Cordillera fracturada con terrazas, marcos, bloques y plataformas colgantes ancladas a superficies reales.
- Botón **Clima: clásico** restaura la iluminación original y oculta los fenómenos nuevos.

## Semillas y compatibilidad
ID 101, claves 8.000.000.001–9.000.000.000. Seleccionar generador 0.10.1. Clima = floor(seed / 36) % 9; familia = seed % 6; paleta = floor(seed / 6) % 6. Hay 324 combinaciones. Los nueve generadores (0.5, 0.6, 0.7, 0.8, 0.8.1, 0.8.2, 0.9, 0.10, 0.10.1) siguen siendo seleccionables. Si Android aísla los datos, introduce la semilla y el generador a mano.

Semillas de referencia (generador 0.10.1, sin cambios):

| Semilla | Familia | Atmósfera |
|---|---|---|
| 47005 | Cordillera fracturada | Cielo abierto |
| 47089 | Cordillera fracturada | Nubes sulfurosas |
| 47198 | Archipiélago suspendido | Burbujas aerinas |
| 47055 | Catedral mineral | Mar de bruma |
| 47164 | Corona colosal | Noche azul |
| 47237 | Anillos titánicos | Ceniza magmática |
| 47268 | Macizo perforado | Polvo cristalino |
| 47018 | Archipiélago suspendido | Amanecer dorado |
| 47124 | Macizo perforado | Nieve mineral |

## Pruebas realmente realizadas
Ejecutadas en un contenedor Linux con el binario oficial de **Godot 4.7.2 Stable**, en headless y con Mesa bajo Xvfb. No se probó en el Motorola G85 ni con táctil real.

1. **Suites Python `tests/check*.py`, 9 de 9 en verde:** las 8 anteriores, sin cambios, y `check_011.py`, nueva.
2. **Importación y ejecución headless** de la escena principal, sin errores de script.
3. **Prueba de humo en Godot** (`tests/smoke_011.gd`): **42 de 42 comprobaciones pasan**, sin errores de script. Cubre cámaras y su distancia, obstáculos y retorno a primera persona, pausa de ajustes, guardar, recargar y restaurar, sensibilidad, invertir sin tocar el boost, FOV dinámico, la carrera de la transición y valores finitos en 900 frames aleatorios.
4. **Capturas con renderizador GL** de primera persona, tercera, panorámica, ajustes y fondo con la capa de detalle activa y desactivada. Confirman que el shader compila y que la silueta y el menú se ven bien.
5. **Sondeo de la disposición del HUD** en ventanas de 1280×720, 1920×1080 y 2400×1080 (área visible de 1280×720 y 1600×720 con el escalado del proyecto). La versión anterior se solapaba y esta no.

**No probado:** Android, exportación APK, táctil real, FPS y temperatura en el G85, sensación de vuelo y el aspecto final de nubes y anillos en un teléfono.

## Cómo probar
- Importa `project.godot` en Godot 4.7.2 y ejecuta.
- Prueba de humo sin pantalla: `godot --headless --path . --script res://tests/smoke_011.gd`. Respalda y restaura tu archivo de ajustes.
- Suites Python: `python3 -I tests/check_011.py` y el resto de `tests/check*.py`.

## Limitaciones
- La tercera persona usa un solo rayo por frame. Un muro muy fino puede dejar ver la cámara al otro lado.
- La silueta es deliberadamente simple: cápsula, alas y cola. En panorámica ocupa pocos píxeles.
- El fondo detallado solo existe en el generador 101; los anteriores no tienen esa capa.
- Colores, densidades y el coste de nubes y anillos son experimentales y no están perfilados en el G85. Si baja el FPS, desactiva «Fondo planetario detallado».
- Los ajustes no tienen botón Cancelar. Para salir sin cambios, basta con no pulsar Guardar y volar.
- El modo de cámara no se guarda entre sesiones.
- El boost de doble UP no se invierte, por diseño.

## Registro de versiones
- **0.11.0 (reconstruida):** cámaras, ajustes persistentes, fondo planetario detallado y correcciones 1–4.
- Generador: 0.10.1, sin cambios.
- **0.12.0:** botón Impulso y tecla Espacio. Se retira el doble arriba. Versión en `project.godot`, HUD y README.
- **0.13.0:** el impulso ya no nivela la trayectoria hacia un rumbo fijo; acelera en la dirección de vuelo que sigue la cámara. Sin cambios en duración, enfriamiento ni resto de la física. Nueva comprobación en `tests/smoke_011.gd` (45/45) y `tests/check_013.py`.
