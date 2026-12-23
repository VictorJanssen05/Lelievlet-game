cmake_minimum_required(VERSION 3.16)
project(vaarkern CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
  set(CMAKE_BUILD_TYPE Release)
endif()

add_library(vaarkern STATIC
  src/p4_math.cpp src/p4_constants.cpp src/p4_foil.cpp src/p4_hull.cpp src/p4_sails.cpp
  src/p4_stability.cpp src/p4_fleet_wind.cpp src/p4_controls.cpp src/p4_solver.cpp)
target_include_directories(vaarkern PUBLIC include PRIVATE src)
if(MSVC)
  target_compile_options(vaarkern PRIVATE /W4 /utf-8)
else()
  target_compile_options(vaarkern PRIVATE -Wall -Wextra -Wconversion -Wshadow)
endif()

enable_testing()
add_executable(test_vaarkern tests/test_vaarkern.cpp)
target_link_libraries(test_vaarkern PRIVATE vaarkern)
if(MSVC)
  target_compile_options(test_vaarkern PRIVATE /utf-8)
endif()
add_test(NAME vaarkern COMMAND test_vaarkern ${CMAKE_CURRENT_SOURCE_DIR}/referentie/physics4_golden.json)
