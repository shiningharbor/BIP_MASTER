add_library(tempo_audio SHARED audio_windows.cpp)
target_compile_features(tempo_audio PRIVATE cxx_std_17)
target_link_libraries(tempo_audio PRIVATE winmm)
# Only the native audio library is installed; Flutter's normal bundle is untouched.
install(TARGETS tempo_audio RUNTIME DESTINATION "${INSTALL_BUNDLE_LIB_DIR}" COMPONENT Runtime)
add_dependencies(${BINARY_NAME} tempo_audio)
