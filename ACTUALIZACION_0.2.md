# TempoForge — actualización 0.2 (parche de código)

Aplicar sobre TempoForge 0.1.2, que ya compila en Windows. Este ZIP contiene solamente `lib/main.dart`, `lib/music.dart`, `test/music_test.dart` y este documento. No sobrescribe `pubspec.yaml`, `pubspec.lock`, `windows/`, `android/`, las dependencias ni los presets locales. La versión de empaquetado de pubspec sigue siendo la instalada.

## Instalación

Cerrar la app y detener `flutter run` (q en la terminal). Desde la raíz del proyecto, hacer copia de los tres archivos antes de aplicar el ZIP. Después ejecutar `flutter analyze`, `flutter test` y `flutter run -d windows`.

## Cambios

- Actualización automática del audio: al editar los controles de metrónomo, entrenador, ritmo o Jam, se toma una copia de los ajustes; tras 180 ms sin cambios se calcula el audio en un isolate, se descartan resultados obsoletos y se reemplaza el WAV conservando el compás y la posición relativa. Pausar o detener no debe reactivar la reproducción por sí solo. No es aún un motor nativo en tiempo real sin cortes: la regeneración y recarga pueden tardar y causar una breve pausa. Las sesiones de duración larga aumentan el tiempo de procesamiento. El límite de 6 minutos por sesión sigue vigente.
- Tres ritmos originales de post-punk: Motorik, Darkwave y Driving; bajo en corcheas cuando se usa uno de esos estilos en Jam, y plantilla menor i–bVI–bIII–bVII.
- Tarjetas de inicio con alturas mínimas uniformes, cuadrícula adaptable de hasta tres columnas, bordes y espaciados consistentes; editor de progresiones a ancho completo. Los paneles de configuración con distinto contenido conservan alturas naturales para evitar huecos grandes.
- Pistas: cuenta de entrada de 0–8 compases, 10–400 BPM, numerador 1–12 y denominador 2/4/8/16, botón para importar tempo/compás del metrónomo y botón Desde el inicio. Se genera un WAV de clicks acentuados y se coloca antes de la pista en una playlist; la velocidad de la cuenta se compensa respecto a la velocidad de reproducción. Al pasar a la canción, la repetición apunta únicamente a la canción. Al pausar y reanudar no se repite la cuenta. La sincronización de la transición depende del backend de audio; debe validarse en cada plataforma. El BPM se configura manualmente. Si se hace seek antes de empezar, se reanuda desde esa posición sin cuenta; Desde el inicio fuerza una nueva cuenta. El WAV de cuenta tiene un límite de 3 minutos de audio generado.

## Validación

Se conservaron las 10 pruebas originales y se añadieron 7 pruebas de patrones, remapeo de posición y cuenta de entrada (17 esperadas). La versión anterior pasó las 10 pruebas en la computadora del usuario. En el entorno de creación del parche no hay SDK Flutter/Dart, por lo que no se ha compilado ni ejecutado esta actualización. Se hizo revisión estática y verificación de delimitadores y del archivo ZIP, no pruebas de audio reales.

Pruebas manuales recomendadas:
1. Metrónomo: reproducir a 120 BPM; mover a 140, cambiar subdivisión y acentos sin pulsar de nuevo Reproducir. Comprobar si hay cortes audibles.
2. Jam: seleccionar Post-punk Motorik, alternar Darkwave/Driving y ajustar niveles del mezclador. Cambiar tonalidad y acordes; comprobar que continúa en una posición musical equivalente.
3. Editor: añadir o quitar un golpe mientras suena; pausar y editar; verificar que no arranca hasta reanudar. Detener mientras actualiza y verificar que no vuelve a arrancar.
4. Pistas: cargar un MP3/WAV, seleccionar 2 compases a 120 BPM 4/4. Deben sonar ocho clicks en cuatro segundos antes de la pista. Probar 0 compases, pausa/reanudación, Desde el inicio y repetición sin cuenta adicional. Probar velocidad distinta a 1×.
5. Interfaz: ajustar el tamaño de ventana y comprobar tarjetas, navegación y editor. Comprobar luego Android.
