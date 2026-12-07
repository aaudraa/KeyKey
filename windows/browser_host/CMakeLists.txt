cmake_minimum_required(VERSION 3.14)
project(browser_host LANGUAGES CXX)

# Zen'in yerel mesajlaşma köprüsü: standart giriş ve çıkışı KeyKey'in
# borusuna aktarır. Tasarım: resources/docs/tarayici-eklentisi.md.
add_executable(keykey-tarayici "main.cpp" "../runner/browser_pipe_name.cpp")
apply_standard_settings(keykey-tarayici)
target_compile_definitions(keykey-tarayici PRIVATE "NOMINMAX")
target_include_directories(keykey-tarayici PRIVATE "${CMAKE_SOURCE_DIR}")
target_link_libraries(keykey-tarayici PRIVATE "advapi32.lib")

install(TARGETS keykey-tarayici RUNTIME DESTINATION "${CMAKE_INSTALL_PREFIX}"
  COMPONENT Runtime)
