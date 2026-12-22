# RodriPort

Un widget de escritorio para Windows, liviano y siempre visible. Muestra la hora, el clima del día, la salud del equipo y la luz del día de un vistazo, sobre un panel translúcido que deja ver el fondo de pantalla.

*A light, always-on desktop widget for Windows 10/11: clock, today's weather, CPU/GPU temperature, memory, load, fans and a daylight curve with golden and blue hours. It is built as a [Rainmeter](https://www.rainmeter.net) skin.*

| Desktop con ventiladores y GPU dedicada | Laptop sin ventiladores visibles y con gráficos integrados |
|---|---|
| ![RodriPort en un desktop](docs/preview-desktop.png) | ![RodriPort en una laptop](docs/preview-laptop.png) |

*Versión actual: 1.9. Las imágenes son de muestra, con la fuente Barlow en lugar de Bahnschrift.*

## Qué muestra

| Sección | Contenido |
|---|---|
| **Encabezado** | Nombre y versión, ciudad del clima, botón de Administrador de tareas (ícono de monitor con pulso) y botón × para cerrar el widget (se vuelve a abrir con el ícono de RodriPort) |
| **Hora** | Reloj grande (12 o 24 h), fecha y una línea fina que avanza con los segundos |
| **Clima** | Temperatura actual, condición, máxima y mínima, probabilidad de lluvia, sensación térmica, humedad, índice UV y atardecer |
| **System** | Arriba CPU temp y CPU load; abajo memoria y GPU temp (o uso de GPU si no reporta temperatura). Cada uno con su barra |
| **Processes** | Los 5 programas más activos con su % de CPU y de RAM, y el total de los cinco. Se puede ocultar desde el menú |
| **Fans** | Hasta 3 ventiladores con sus RPM. Oculta los conectores que nunca giran, y toda la sección si el equipo no reporta ventiladores |
| **Pie** | Disco C:, batería, red (bajada y subida) y tiempo encendido |
| **Daylight** | Curva del sol de hoy, el próximo momento de luz ("Golden hour in 43 min") y los horarios de hora azul, hora dorada, amanecer y atardecer, de mañana y de tarde |

**Colores:** verde = bien, ámbar = atención, coral = alto o caliente, celeste = información. En la curva del sol, dorado = hora dorada (sol entre 6° y −4°) e índigo = hora azul (entre −4° y −6°).

**Tipografía:** Bahnschrift, que viene con Windows 10 y 11.

## Se adapta a cada equipo

Hay una sola versión del widget para desktop y laptop. Cada pocos segundos revisa qué sensores reporta el equipo y ajusta lo que muestra:

- **Ventiladores:** muestra solo tantas filas como ventiladores reales haya (hasta 3). Si el equipo no reporta ninguno, la sección Fans desaparece y el widget se acorta. Pasa en muchas laptops, por ejemplo la HP Laptop 15-dw3xxx.
- **GPU:** con tarjeta dedicada (NVIDIA o AMD) muestra su temperatura. Con gráficos integrados que no tienen sensor de temperatura, como Intel UHD o Iris Xe, la ficha cambia a **GPU load**. El calor de esos gráficos ya está incluido en la CPU temp.
- **CPU:** reconoce los nombres de sensores de AMD ("Core (Tctl/Tdie)") y de Intel ("CPU Package", "CPU Core #1"), tanto para la temperatura como para la potencia y los GHz.
- **Pantalla:** se queda siempre en el espacio libre, sin meterse debajo de la barra de tareas. Si la barra tapa una parte, el widget se mueve; si no cabe entero, se encoge en proporción (hasta 60%). Se ajusta solo al cambiar de monitor, de resolución o de barra. Se apaga con `FitToScreen=0` en `Variables.inc`.
- **Batería:** en un desktop sin batería muestra "AC".

![RodriPort en una pantalla de 1080 de alto y en una de 768](docs/preview-ajuste.png)

## Cómo funciona

- **Rainmeter** dibuja el widget. Consume pocos MB de memoria y casi nada de CPU.
- **LibreHardwareMonitor** lee las temperaturas y los ventiladores y los publica en `http://localhost:8085/data.json`. Windows no da estas lecturas directamente.
- **Open-Meteo** da el clima. Es gratis y no necesita cuenta ni clave. Se actualiza cada 15 minutos.
- Memoria, carga, disco, batería, red y tiempo encendido vienen de Rainmeter.
- La curva del sol se calcula en el propio widget, con la latitud y longitud configuradas. No usa internet.

## Instalación

### Opción 1: instalador automático (recomendado)

1. Descarga [`dist/RodriPort-Instalador-1.9.zip`](dist/RodriPort-Instalador-1.9.zip) y descomprímelo.
2. Haz doble clic en **Instalar-RodriPort.cmd** y acepta el permiso de administrador.

El instalador:
- Instala Rainmeter con `winget`, o desde su página de GitHub si no hay `winget`.
- Descarga la última versión de LibreHardwareMonitor en `C:\Program Files\RodriPort\LibreHardwareMonitor`.
- Instala el .NET Desktop Runtime solo si esa versión lo necesita.
- Configura LibreHardwareMonitor: servidor web en `0.0.0.0:8085`, minimizado en la bandeja y arranque con Windows mediante la tarea programada `LibreHardwareMonitor`.
- Copia el widget, lo carga y cierra los widgets de ejemplo de Rainmeter.
- Crea accesos directos con el ícono de RodriPort en el menú Inicio y en el escritorio, y lo deja arrancando con Windows.
- Instala en `C:\Program Files\RodriPort` dos ayudantes que mantiene la tarea programada (revisa cada 2 minutos):
  - `start-lhm.vbs` vuelve a abrir LibreHardwareMonitor si se cerró.
  - `top.ps1` mide los procesos cada 3 segundos para la sección Processes. Usa poca memoria y casi nada de CPU.

Se puede ejecutar varias veces sin problema, porque salta lo que ya está instalado. El registro queda en `%TEMP%\RodriPort-install.log`.

### Opción 2: solo el widget

Si ya tienes Rainmeter y LibreHardwareMonitor:

1. Haz doble clic en [`dist/RodriPort_1.9.rmskin`](dist/RodriPort_1.9.rmskin).
2. La sección Processes, el ícono y el arranque con Windows necesitan el instalador. Sin él, el widget funciona y la sección Processes avisa que falta.
3. En LibreHardwareMonitor, activa **Options → Remote Web Server → Run**. Si el servidor no responde, ve a **Options → Remote Web Server → Interface / Port**, elige `0.0.0.0` y vuelve a marcar **Run**.

## Menú de clic derecho

| Opción | Qué hace |
|---|---|
| **Start with Windows: on / off** | Arranca RodriPort, o no, al iniciar sesión |
| **Processes: shown / hidden** | Muestra u oculta la sección de procesos |
| **Refresh weather now** | Actualiza el clima ya |
| **Open sensor page** | Abre la página de LibreHardwareMonitor |
| **Edit settings** | Abre `Variables.inc` |
| **Open Task Manager** | Abre el Administrador de tareas de Windows |

## Configuración

Haz clic derecho en el widget → **Edit settings**. Eso abre `@Resources\Variables.inc`. Guarda los cambios y luego haz clic derecho → **Refresh skin**.

| Ajuste | Por defecto | Para qué sirve |
|---|---|---|
| `Lat`, `Lon`, `PlaceName` | Ciudad de Panamá | Ubicación del clima y de la curva del sol |
| `ClockHours` | `12` | Reloj de 12 o 24 horas |
| `BgColor` | `14,16,22,175` | Color del panel. El último número es la opacidad: 0 es transparente y 255 es sólido |
| `FontDisplay`, `FontText` | `Bahnschrift` | Tipografía |
| `CpuTempWarm` / `CpuTempHot` | `75` / `90` | Temperaturas en °C a las que la CPU pasa a ámbar y a coral |
| `GpuTempWarm` / `GpuTempHot` | `72` / `85` | Lo mismo para la GPU |
| `RamWarm`, `LoadWarm`, `DiskWarm`… | varios | Umbrales de color de memoria, carga y disco |
| `FanMaxRPM` | `5000` | RPM a las que la barra de un ventilador se llena |
| `LHMPort` | `8085` | Puerto del servidor de LibreHardwareMonitor |

Con clic derecho en el widget → **Settings** también puedes cambiar la posición ("On desktop" o "Topmost"), la transparencia general y hacer que los clics lo atraviesen.

## Estructura del repositorio

```
skin/RodriPort/            el widget (fuente)
  RodriPort.ini            diseño y medidas (UTF-16 LE)
  @Resources/Variables.inc ajustes del usuario (UTF-16 LE)
  @Resources/RodriPort.lua lógica: sensores, clima, colores, curva solar (ASCII)
installer/                 instalador para Windows (PowerShell 5.1)
tools/build.py             genera dist/*.rmskin y dist/*.zip
dist/                      archivos listos para descargar
docs/                      imágenes
```

Los archivos que se abren en Windows (`.ini`, `.inc`, `.lua`, `.ps1`, `.cmd`, `.txt`) usan saltos de línea de Windows (CRLF); `.gitattributes` los mantiene así. Para publicar una versión nueva, sube `AppVersion` en `RodriPort.ini`, ejecuta `python tools/build.py` y agrega la entrada en [CHANGELOG.md](CHANGELOG.md).

## Limitaciones conocidas

- Muchas laptops no reportan la velocidad de los ventiladores, y los gráficos integrados no reportan temperatura. El widget lo maneja solo (ver [Se adapta a cada equipo](#se-adapta-a-cada-equipo)), pero esos datos no se pueden obtener en esos equipos.
- LibreHardwareMonitor necesita permisos de administrador para leer temperaturas. El instalador lo deja arrancando así con cada inicio de sesión.
- Las etiquetas del widget están en inglés.

## Créditos

- [Rainmeter](https://github.com/rainmeter/rainmeter) (GPL-2.0)
- [LibreHardwareMonitor](https://github.com/LibreHardwareMonitor/LibreHardwareMonitor) (MPL-2.0). No viene incluido: el instalador lo descarga desde su página oficial.
- Datos del clima: [Open-Meteo](https://open-meteo.com) (CC BY 4.0)

## Licencia

RodriPort se publica bajo la [licencia MIT](LICENSE): puedes usarlo, modificarlo y compartirlo libremente, manteniendo el aviso de copyright.
