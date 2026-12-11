# TempoForge 0.4 Lite · Instrument Rack

Base: 0.3 + 0.3.1 + 0.3.2, sin modificar las dependencias ni carpetas nativas generadas por Flutter. Windows primero.

## Instalación
Cerrar la aplicación. Guardar cambios con Git o copiar lib, native y test. Extraer este ZIP en la raíz del proyecto. Ejecutar:

```
python tool/install_lite.py
flutter clean
flutter pub get
flutter analyze
flutter test
flutter run -d windows
```

Se presupone que `python tool/setup_audio.py` se ejecutó en 0.3. Si no, ejecútalo antes de compilar (script original de 0.3). Esperar 26 pruebas Dart: 25 existentes y una nueva; no se ejecutaron aquí. El motor comprueba versión de la DLL; una DLL vieja activa respaldo WAV. Para escuchar las muestras selecciona motor nativo, detén/reinicia la sesión. Si instalas sonidos con la app abierta, ciérrala y vuelve a abrirla para invalidar la caché.

## Instrument Rack
Cinco canales con volumen y mute propios; selección de instrumento y guardado local. Guitarra con rasgueo sincopado de notas del acorde, ambientación con acordes sostenidos. Batería Acoustic Studio, Vintage, Electronic (mismo kit GM básico con intensidades distintas de momento); bajo Fingered/Picked, teclado Grand/Electric Piano, guitarra Clean/Muted, ambientación Warm Pad/Strings. La salida nativa conserva el mezclador con limitador de 0.3.2. La interfaz muestra porcentajes y tarjetas compactas. Los cambios de instrumento se aplican al reconstruir el plan; notas que ya suenan pueden terminar su cola. Los cambios de volumen y mute no requieren regenerar el plan.

El banco incluido no es GeneralUser GS, Versilian ni DRSKit: se generó desde TimGM6mb.sf2 disponible localmente, usando FluidSynth offline. No se necesita instalar FluidSynth para tocar. Las muestras están a 22050 Hz mono PCM16, con varias notas de referencia por timbre. El motor las transpone a las notas próximas y las remuestrea a 44100 Hz. El SF2 fuente y GPL-2 se incluyen aparte dentro del ZIP para conservación de licencia y reproducibilidad, no se copian al directorio de ejecución. No subir las muestras de terceros a GitHub sin preservar las atribuciones y licencias correspondientes.

## DRSKit (opcional, aún no incluido)
Descargar la versión original XML/WAV de DrumGizmo DRSKit desde https://www.drumgizmo.org/ (sección Drumkits), no la variante SFZ/FLAC. Extraer la biblioteca si se ofrece como .tar.gz/.7z; el importador acepta carpeta o ZIP. No es necesario copiar manualmente las muestras. Con TempoForge cerrado:

```
python tool/import_drsgizmo.py "C:\ruta\DRSKit"
```

El script usa el mapa MIDI y los XML de cada instrumento para seleccionar un golpe por pieza (bombo, caja, hi-hat cerrado y abierto, tom), mezcla micrófono cercano con una pequeña cantidad de ambiente si está disponible en el mismo archivo, convierte a mono PCM16 22050 Hz y guarda en %LOCALAPPDATA%\TempoForge\samples\studio. Clap queda del banco Lite. Conserva el archivo de créditos CC BY 4.0. El kit original puede pesar mucho durante la descarga; únicamente los golpes convertidos se conservan para la app. No se implementa todavía el motor DrumGizmo completo, capas de velocidad ni round robin. Se probó la estructura XML/WAV con una biblioteca de prueba artificial, no con el DRSKit real (red del entorno no disponible). Si no reconoce el XML o el mapeo, no sustituye los golpes de la biblioteca Lite.

## Límites
- Windows nativo: muestras reales del banco GM y archivos personalizados. Android y otros destinos: síntesis WAV de respaldo, no se integró el nuevo banco en los assets móviles.
- Audio mono y WinMM. No incorpora todavía FluidSynth como motor en vivo, estéreo ni FX. Las muestras son compactas, no una emulación de guitarra o batería de estudio completa.
- Las pruebas C++ y del banco WAV se ejecutaron en Linux; compilación Dart/DLL y prueba auditiva Windows pendientes.
- Los sonidos personalizados instalados antes se mantienen y tienen prioridad sobre el banco Lite. Para comparar sin ellos, renombra temporalmente los WAV personalizados con la app cerrada.
