![GameBoost Universal](portada.png)

# GameBoost Universal

Módulo para Android con root, creado por **Martin28_tech**. Ayuda a mantener estables los juegos: refuerza el procesador mientras juegas y lo devuelve todo a la normalidad al salir.

[Descargar GameBoost Universal v1.2](https://github.com/martin28jb-bit/gameboost-universal/raw/main/GameBoost_Universal_v1.2.zip)

Es una versión experimental.

## Qué hace

- Detecta los juegos por su cuenta. Los que no reconozca se pueden agregar a mano.
- Evita que el procesador baje demasiado mientras juegas: mantiene un mínimo del 55 % de su velocidad máxima.
- Le da más prioridad al juego que está en pantalla.
- Libera memoria RAM al abrir el juego, cerrando aplicaciones en segundo plano.
- Pide al WiFi el modo de baja latencia, si el teléfono lo admite.
- Vigila la temperatura de la batería: a los 43 °C quita el refuerzo del procesador y lo recupera al bajar a 41 °C.
- Permite bajar la resolución del juego en Android 13 o superior. Viene apagado y algunos juegos lo ignoran.

## Requisitos

- Root con Magisk, KernelSU o APatch.
- Android 10 o superior.
- Un kernel que permita controlar el procesador. El instalador lo comprueba y se detiene si no es compatible.

No se puede usar a la vez que Selene GameBoost.

## Instalación

1. Descarga el archivo .zip y no lo descomprimas.
2. En Magisk u otra app de root, entra a Módulos y elige instalar desde el almacenamiento.
3. Selecciona el archivo y reinicia el teléfono.
4. Espera un minuto y toca **Acción** en el módulo para ver si el servicio está activo.

No hay que abrir nada más: los ajustes se aplican solos al entrar a un juego.

## Configuración

El archivo está en `/data/adb/gameboost/config.conf`. Ahí se cambian el mínimo del procesador, las temperaturas, la resolución y la lista de juegos.

## Probado en

- Poco X7 Pro
- Redmi 10 (Selene)

## Antes de usarlo

- El teléfono puede calentarse más y gastar más batería mientras juegas.
- No desbloquea FPS. Para eso está [Kamaleón FPS](https://github.com/martin28jb-bit/kamaleon-fps).
- El resultado depende del teléfono y del juego.

Para quitarlo, desinstálalo desde tu app de root y reinicia. Los ajustes vuelven a su valor original.

## Contenido del repositorio

- `GameBoost_Universal_v1.2.zip`: el módulo listo para instalar.
- `module/`: los mismos archivos, para ver el código.

## Canales

[YouTube](https://youtube.com/@martin28_tech) · [Telegram](https://t.me/+h6CACVPbhrxmMzYx)
