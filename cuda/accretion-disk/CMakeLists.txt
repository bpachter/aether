cmake_minimum_required(VERSION 3.18)
project(accretion_render LANGUAGES CXX CUDA)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CUDA_STANDARD 17)

# Target RTX 4090 (Compute Capability 8.9)
set(CMAKE_CUDA_ARCHITECTURES 89)

add_executable(accretion_render
    main.cu
    ../kerr/geodesic.cu
    coloring.cu
)

# accretion-disk/params.h shadows kerr/params.h for the shared geodesic.cu
target_include_directories(accretion_render PRIVATE ${CMAKE_CURRENT_SOURCE_DIR})

set_target_properties(accretion_render PROPERTIES
    CUDA_SEPARABLE_COMPILATION ON
)

target_compile_options(accretion_render PRIVATE
    $<$<COMPILE_LANGUAGE:CUDA>:
        --use_fast_math
        -O3
        --ptxas-options=-v
    >
)

target_link_libraries(accretion_render PRIVATE m)
