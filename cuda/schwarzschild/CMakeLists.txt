cmake_minimum_required(VERSION 3.18)
project(schwarzschild_render LANGUAGES CXX CUDA)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CUDA_STANDARD 17)
set(CMAKE_CUDA_ARCHITECTURES 89)

# Phase 1: Schwarzschild (non-rotating) black hole renderer.
# Build this first — it teaches all foundational CUDA patterns
# before the Kerr metric adds spin complexity.

add_executable(schwarzschild_render
    main.cu
)

target_include_directories(schwarzschild_render PRIVATE ${CMAKE_CURRENT_SOURCE_DIR})

set_target_properties(schwarzschild_render PROPERTIES
    CUDA_SEPARABLE_COMPILATION ON
)

target_compile_options(schwarzschild_render PRIVATE
    $<$<COMPILE_LANGUAGE:CUDA>:--use_fast_math -O3 --ptxas-options=-v>
)

target_link_libraries(schwarzschild_render PRIVATE m)
