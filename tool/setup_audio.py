from pathlib import Path
import shutil
root = Path(__file__).resolve().parents[1]
cmake = root / 'windows' / 'CMakeLists.txt'
if not cmake.is_file():
    raise SystemExit('No existe windows/CMakeLists.txt. Abre el proyecto Flutter existente.')
marker = '# TempoForge audio 0.3'
text = cmake.read_text(encoding='utf-8-sig')
if marker not in text:
    if 'INSTALL_BUNDLE_LIB_DIR' not in text:
        raise SystemExit('CMake de Windows no tiene INSTALL_BUNDLE_LIB_DIR; no se modificó.')
    backup = cmake.with_name('CMakeLists.txt.pre_audio03.bak')
    if not backup.exists(): shutil.copy2(cmake, backup)
    text += '\n' + marker + '\nadd_subdirectory("${CMAKE_CURRENT_SOURCE_DIR}/../native" "${CMAKE_CURRENT_BINARY_DIR}/tempo_audio")\n'
    cmake.write_text(text, encoding='utf-8')
print('TempoForge Audio: CMake configurado.')
