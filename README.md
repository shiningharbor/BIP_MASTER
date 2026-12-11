# TempoForge · Estación de entrenamiento musical

**0.1.0 — código fuente de prototipo Flutter, no APK ni compilación verificada.** Nombre provisional. Español. Enfoque offline.

## Arrancar en Android o Windows

1. Instalar Flutter estable reciente (incluye Dart), Git y Python 3. Para Android, Android Studio + SDK; para Windows, Visual Studio con Desktop development with C++. Ejecutar `flutter doctor -v` y resolver los errores del destino. Para iOS/macOS usar un Mac con Xcode y revisar firma.
2. Descomprimir el ZIP y abrir terminal en la carpeta `tempo_forge` (la que contiene `pubspec.yaml`).
3. Generar **una sola vez** los archivos de plataforma. `flutter create` sin `--overwrite` conserva el código existente. Si una herramienta pide sobreescribir archivos de código, cancelar. En Windows o Linux, para Android/Windows:

```sh
flutter create --no-pub --project-name tempo_forge --org com.tempoforge --platforms=android,windows .
python tool/setup_platforms.py
flutter pub get
flutter analyze
flutter test
flutter devices
flutter run -d <ID_DEL_DISPOSITIVO>
```

En Mac puede agregarse iOS/macOS con `flutter create --no-pub --project-name tempo_forge --org com.tempoforge --platforms=android,ios,macos .` y repetir la configuración Python. La app no está validada en estas plataformas. Si Flutter crea un test de contador `test/widget_test.dart`, eliminar **solo ese test generado**; el test real es `test/music_test.dart`. Si el comando `python` no existe, usar `python3` o `py`.

Si las dependencias requieren una versión de Flutter superior al mínimo del pubspec, actualizar Flutter estable. Revisar `minSdk` Android (al menos 23 para record; usar el mayor exigido por las dependencias), iOS deployment target, y manifest resultante. El primer `pub get` y las compilaciones necesitan conexión; la ejecución de los módulos no requiere servidor. No se incluyen muestras externas.

### APK de prueba (Android)

```sh
flutter build apk --debug
```

Salida: `build/app/outputs/flutter-apk/app-debug.apk`. Instalar únicamente en tu propio dispositivo de prueba. Para publicación, configurar identidad, firma, permisos, política de privacidad, pruebas y build release. Para Windows: `flutter build windows` desde Windows; no se puede construir un ejecutable Windows desde cualquier sistema.

### Uso

- Metrónomo: elegir tempo, compás y subdivisión, pulsar los cuadros para cambiar acentos, generar y tocar. Los BPM se expresan en negras/minuto, también en 6/8. El numerador representa pulsos escritos (p.ej., seis corcheas). Cambios de controles requieren regenerar el audio.
- Entrenador: combinar gap, random mute, speed, ramp, compás alterno, count-in, swing, humanize, polirritmia y polimetría. Cero desactiva las opciones respectivas. El entrenador táctil mide estabilidad de intervalos, no sincronía contra un click de referencia.
- Ritmos: editar 16 pasos de seis instrumentos y reproducir con la configuración Jam. Los patrones se escalan a la duración de cada compás.
- Armonía: elegir tonalidad, plantilla, grados relativos a escala mayor, alteraciones, calidad y compases. Guardar el preset conserva BPM, compás, patrón y progresión. La notación enarmónica es simplificada.
- Jam: seleccionar modo armónico, número de compases, ritmo, volumen de instrumentos y generar. La banda está sintetizada (no muestras de batería real). El modo aleatorio usa una semilla; cambiarla para generar variaciones. La modulación alterna desplazamientos de cuarta/quinta con dominante preparatoria. Caos cambia tonalidad, acorde y tempo; no cambia ritmo o compás por sí solo (el compás alterno puede combinarse).
- Afinador: autorizar micrófono, tocar una nota aislada, ajustar A4 o reproducir referencia. El motor YIN simplificado busca aprox. 40–1500 Hz. Detiene el acompañamiento mientras escucha.
- Oído: identificar ocho intervalos ascendentes; resultados locales.
- Pistas: seleccionar un archivo de audio local, reproducir, cambiar velocidad y repetir. Formatos/velocidad dependen del backend. No hay loop A–B todavía.
- Progreso: tiempo aproximado de reproducción, sesiones generadas, aciertos de oído. Precisión táctil solo durante la ejecución actual.

### Arquitectura y límites

`lib/music.dart` es un núcleo Dart independiente de Flutter: teoría musical, timeline de muestras, WAV PCM16 mono a 44.1 kHz, sintetizador elemental y detección de frecuencia. `lib/main.dart` contiene pantallas Material 3, player compartido, almacenamiento y micrófono. La generación ocurre en un isolate y el motor escribe audio en un WAV temporal (máximo 6 minutos de audio por generación). No usa Timer para disparar eventos de audio. Las posiciones visuales provienen del reproductor y no son exactas a nivel de muestra. La vibración es aproximada y solo en primer plano. Los eventos dentro del WAV tienen precisión de muestra; los reinicios de loop, latencia física y sincronía visual **no están medidos**. Count-in se repite si se repite todo el WAV. Las rampas y aleatoriedad vuelven a comenzar en cada loop. No hay mezclador de voces en vivo ni audio dúplex profesional. Una pista local o un tono reemplaza la sesión actual.

`just_audio_background` se configura para Android/iOS/macOS y el script añade permisos y servicios. Windows utiliza `just_audio_windows`. El comportamiento con pantalla bloqueada, cambio de ruta Bluetooth, interrupciones, permisos de micrófono y ahorro de batería requiere pruebas reales. El código no garantiza segundo plano, loop sin cortes o precisión profesional en todos los dispositivos.

## Estado de verificación

El entorno donde se creó el ZIP no dispone del SDK Flutter/Dart ni acceso de red desde terminal. No se ha ejecutado `flutter pub get`, `flutter analyze`, `flutter test`, ni compilado o ejecutado la app. Se incluyen diez pruebas de núcleo musical para ejecutar localmente. Solo se verificó estructura del ZIP y balance léxico aproximado de delimitadores Dart, no la corrección semántica. Puede haber incompatibilidades de paquetes o ajustes necesarios. Las APIs de dependencias se contrastaron con documentación pública; el resultado no constituye una certificación de compatibilidad.

Documentación: https://docs.flutter.dev/get-started/install · https://pub.dev/packages/just_audio · https://pub.dev/packages/just_audio_background · https://pub.dev/packages/just_audio_windows · https://pub.dev/packages/record

Ver `ROADMAP.md` para los 20 requisitos y los criterios de aceptación.
