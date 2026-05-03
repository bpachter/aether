cmake_minimum_required(VERSION 3.18)
project(kerr_render LANGUAGES CXX CUDA)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CUDA_STANDARD 17)

# Target RTX 4090 (Compute Capability 8.9)
set(CMAKE_CUDA_ARCHITECTURES 89)

# stb_image_write (header-only — drop stb_image_write.h into this directory)
# Download from: https://github.com/nothings/stb/blob/master/stb_image_write.h

add_executable(kerr_render
    main.cu
    geodesic.cu
    coloring.cu
)

target_include_directories(kerr_render PRIVATE ${CMAKE_CURRENT_SOURCE_DIR})

set_target_properties(kerr_render PROPERTIES
    CUDA_SEPARABLE_COMPILATION ON
)

target_compile_options(kerr_render PRIVATE
    $<$<COMPILE_LANGUAGE:CUDA>:
        --use_fast_math
        -O3
        --ptxas-options=-v    # show register usage during compile
    >
)

# Link CUDA math library
target_link_libraries(kerr_render PRIVATE m)
