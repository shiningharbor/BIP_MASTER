# Requisitos y estado 0.1.0

Implementado en código significa que existe una implementación inicial no ejecutada, no que se haya verificado su funcionamiento.

| Requisito | Implementación inicial | Siguiente hito |
|---|---|---|
| 1 Afinador | PCM mic + YIN, A4, notas y cents | Estroboscópico, calibración, pruebas de rango y afinaciones personalizadas |
| 2 Metrónomo | 10–400 BPM, tap, subdivisiones 1–8, compás 1–12 / 2,4,8,16, acentos, tres clicks, volúmenes | Unidad de tempo variable, agrupaciones 7/8, click en vivo y prueba de jitter |
| 3 Entrenamiento rítmico | Gap, mute, speed, ramp, count-in, swing, humanize, compás mixto, ejercicio táctil | Onset/mic/MIDI, ejercicios de lectura, compensación de latencia, métricas |
| 4 Polirritmias/polimetrías | Dos subdivisiones independientes por compás y acento cada N pulsos | Pistas de metrónomo independientes y ciclos múltiples |
| 5 Biblioteca | 12 patrones originales simplificados | 100+ grooves y kits con licencia, variaciones y fills |
| 6 Editor | 6 pistas × 16 pasos, edición y guardado | Multipatrón, intensidad, probabilidad, pasos variables, importar/exportar MIDI |
| 7 Banda/mezclador | Batería, bajo y teclado sintetizados; volumen por instrumento | Mezclador en tiempo real, mute/solo, timbres realistas, estilos de acompañamiento |
| 8 Progresiones | 7 plantillas, grados, alteraciones, calidades, duración en compases | Duración subcompás, inversiones, acordes libres, biblioteca y nombres de presets |
| 9 Teoría | Escalas, intervalos, 15 tipos de acordes y transposición | Ortografía diatónica, voicings, armonización por modo, reglas extensibles |
| 10 Generador aleatorio | Diatónico y funcional con semilla | Probabilidades por género, restricciones, dificultad y cadencias variadas |
| 11 Modulación | Cuarta/quinta con dominante objetivo | Acordes pivote, relativos, modulación cromática, planificación de voz |
| 12 Caos | Tonalidad, acorde y tempo aleatorio por compás | Cambios aleatorios de ritmo/compás, límites y preaviso ajustable |
| 13 Oído | Ocho intervalos melódicos ascendentes | Acordes, grados, escalas, dictado y dificultad adaptativa |
| 14 Diccionario | 12 escalas, acordes y tonos por nota | Digitaciones, teclado/diapasón y reproducción simultánea |
| 15 Reproductor | Archivo local, seek, velocidad y loop de pista | Loop A-B, pitch shift independiente, marcadores |
| 16 Estadísticas | Sesiones, tiempo de reproducción y aciertos persistidos | Historial por fecha, evolución y métricas calibradas |
| 17 Offline | Sin servidor ni cuenta; preferencias locales | Pruebas modo avión, biblioteca descargable y copia de seguridad |
| 18 Segundo plano | Plugin y configuración de servicio incluidos | Validar bloqueo de pantalla, interrupciones, batería y control desde notificación |
| 19 Interfaz | Material 3 oscuro, menú móvil y panel escritorio | Accesibilidad, pruebas de tamaño, temas, navegación/animaciones y diseño refinado |
| 20 Móvil/PC | Código Flutter y configuración Android/Windows, extensible iOS/macOS | Compilar, probar y distribuir cada plataforma; Linux no configurado |

## Hitos siguientes (orden propuesto)
1. Reproducir compilación y pruebas del núcleo; prueba física Android/Windows; validar permisos y errores.
2. Reemplazar render finito por motor nativo con reloj de muestras, cola de eventos, mixer y cambio de tempo en vivo. Medir latencia/jitter de salida, estabilidad 30 min y loops a 10/400 BPM. Separar audio de interfaz.
3. Biblioteca de ritmos, edición multipatrón y sonido realista; mantener registro de licencias.
4. Motor armónico extensible, modulaciones, acompañamientos, Chaos con restricciones y guardado completo de sesiones.
5. Captura de entrada calibrada, ejercicios y estadísticas; accesibilidad y pruebas de dispositivos; publicación.

### Criterios de aceptación prioritarios
- 120 BPM: separación programada de 22 050 muestras a 44.1 kHz para negras.
- 137 BPM durante 32 compases: sin deriva de redondeo acumulado.
- Pausar/reanudar sin desfase visual significativo; probar bloqueo 30 min, interrupciones y Bluetooth.
- Afinador: comparar tonos 55–1000 Hz con referencia calibrada; objetivo ±1 cent en señales estables, no garantizado.
- Cambiar tonalidad conserva los grados; ii–V–I y duración de acordes deben coincidir con el audio.
- Preset y estadísticas persisten tras reinicio, funcionamiento en modo avión.
- No se solicita micrófono hasta activar el afinador. El PCM no sale del dispositivo ni se guarda como grabación.
