# Registro de cambios

## 1.9 — 22 de diciembre de 2026
- El widget **se ajusta al espacio disponible**:
  - Si la barra de tareas o un borde de la pantalla tapa una parte, se mueve hasta quedar completo a la vista.
  - Si la pantalla es muy baja para mostrarlo entero, se encoge en proporción, hasta un mínimo de 60%.
  - Se vuelve a ajustar solo al cambiar la resolución, la barra de tareas, el monitor, los ventiladores o la sección Processes.
- Dos ajustes nuevos en `Variables.inc`: `FitToScreen` (1 = activado) y `MinScale` (tamaño mínimo).

## 1.8 — 20 de diciembre de 2026
- Botón para abrir el **Administrador de tareas** de Windows, a la izquierda del ×. Es un pequeño monitor con una línea de pulso que se ilumina al pasar el mouse. También está en el menú de clic derecho como **Open Task Manager**.
- El nombre de la ciudad se corre un poco a la izquierda para dejarle espacio al botón.

## 1.7.1 — 12 de diciembre de 2026
- Botón **×** en la esquina superior derecha para cerrar el widget. Se ilumina al pasar el mouse. Para volver a abrirlo, usa el ícono de RodriPort en el menú Inicio o en el escritorio.

## 1.7 — 12 de diciembre de 2026
- Nueva sección **Processes**: los 5 programas más activos, con su % de CPU y de RAM y el total de los cinco. Agrupa las ventanas de un mismo programa (por ejemplo, todas las de Chrome) y muestra su nombre legible.
- Menú de clic derecho con dos interruptores:
  - **Start with Windows**: arrancar o no RodriPort al iniciar sesión.
  - **Processes**: mostrar u ocultar la sección de procesos. Al ocultarla, el widget se acorta.
- Ícono propio de RodriPort, con accesos directos en el menú Inicio y en el escritorio.
- LibreHardwareMonitor arranca de forma más confiable:
  - La tarea programada revisa cada 2 minutos y lo vuelve a abrir si no está corriendo, por ejemplo tras un inicio de sesión lento o si alguien lo cierra.
  - El arranque se retrasa 15 segundos después de iniciar sesión.
- El instalador quita el acceso directo de arranque propio de Rainmeter, para que el interruptor "Start with Windows" funcione de verdad.

## 1.6 — 11 de diciembre de 2026
- Nuevo orden de las fichas de System: arriba CPU temp y CPU load, una al lado de la otra; abajo Memory a la izquierda y GPU a la derecha.

## 1.5.1 — 11 de diciembre de 2026
- La velocidad de la CPU (GHz) ahora también se lee en procesadores Intel, cuyos sensores se llaman "CPU Core #1" en lugar de "Core #1".

## 1.5 — 11 de diciembre de 2026
- Si la GPU no reporta temperatura, que es lo normal en gráficos integrados como Intel Iris Xe, la ficha muestra **GPU load** (uso de la GPU) en lugar de quedarse en "--".

## 1.4 — 11 de diciembre de 2026
- La sección **Fans** muestra solo tantas filas como ventiladores haya.
- Si el equipo no reporta ventiladores, la sección desaparece y el widget se acorta. Pasa en muchas laptops, por ejemplo la HP Laptop 15-dw3xxx.

## 1.3 — 11 de diciembre de 2026
- Bahnschrift en todo el widget, con trazos un poco más gruesos para leerlo mejor.
- Panel un poco más transparente (opacidad 175).
- Nuevo orden de las fichas: a la izquierda CPU temp y debajo GPU temp; a la derecha Memory y debajo CPU load.
- Nueva sección **Daylight** al pie:
  - Curva del sol de hoy con la hora dorada en ámbar y la hora azul en índigo.
  - Un punto que marca dónde está el sol ahora.
  - El próximo momento de luz, por ejemplo "Golden hour in 43 min".
  - Los horarios de hora azul, hora dorada, amanecer y atardecer, de mañana y de tarde.
- La curva se calcula en el propio widget con `Lat` y `Lon`, sin internet.
- Los archivos de texto usan saltos de línea de Windows de forma uniforme. Antes `Variables.inc` y `LEEME.txt` mezclaban formatos y el Bloc de notas mostraba avisos.
- Licencia MIT.

## 1.2 — 11 de diciembre de 2026
- Nuevo **instalador automático** (`Instalar-RodriPort.cmd`):
  - Instala Rainmeter, LibreHardwareMonitor y el .NET Desktop Runtime si hace falta.
  - Configura el servidor web de sensores en 0.0.0.0:8085, con arranque minimizado y al iniciar sesión.
  - Instala y carga el widget, y cierra los widgets de ejemplo de Rainmeter.
- El nombre "RodriPort" ya no va en negrita. Usa la misma familia que el reloj, y la versión va en un tono más suave.

## 1.1 — 10 de diciembre de 2026
- Más contraste sobre fondos claros:
  - El panel es más opaco y tiene un borde claro.
  - El texto lleva un halo oscuro suave, y las etiquetas y los textos secundarios son más brillantes.
- Nombre y versión de la app arriba a la izquierda. La ciudad pasa arriba a la derecha y ya no tapa la fecha.
- Las etiquetas tienen un espaciado entre letras más ajustado.
- Las flechas de red se ven bien (antes salían como "?").
- La batería muestra "AC" cuando está conectada.

## 1.0 — 10 de diciembre de 2026
- Primera versión como skin de Rainmeter:
  - Hora y fecha.
  - Clima de Open-Meteo: actual, máxima y mínima, lluvia, sensación térmica, humedad, UV y atardecer.
  - CPU temp, GPU temp, memoria y carga de CPU, con colores por estado.
  - Ventiladores.
  - Disco, batería, red y tiempo encendido.
- Las temperaturas y los ventiladores vienen del servidor web de LibreHardwareMonitor.
- Ajustes en `Variables.inc`: ubicación, reloj de 12 o 24 h, colores, umbrales y opacidad.
