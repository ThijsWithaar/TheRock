#!/bin/sh

if [ ! -f /.dockerenv ]; then
    echo "Starting container..."
    ./build_tools/devcontainer.py debian-trixie ./build.sh
    exit 0
fi

CBD=`pwd`/build/${OS_ID_VERSION}
if [ ! -d ${CBD} ]; then
    cmake --preset linux-release-package
fi

cmake --build --verbose=1 --preset linux-release-package --target therock-deb

# The various intermediate targets of the build are:
# therock-dist therock-jax therock-torch therock-deb therock-ppa

CMAKE_SOURCE_DIR=/mnt/workspace
THEROCK_BINARY_DIR=${CMAKE_SOURCE_DIR}/build/${OS_ID_VERSION}
THEROCK_AMDGPU_TARGETS="gfx1100;gfx1101;gfx1102;gfx1103"
GPU_TARGETS_COMMAS="gfx1100,gfx1101,gfx1102,gfx1103"

## therock-torch
#cd ${CMAKE_SOURCE_DIR}/ml-libs/pytorch
#CMAKE_CUDA_COMPILER_LAUNCHER=ccache NUMA_DIR=${CMAKE_SOURCE_DIR}/cmake/finders ROCM_PATH=${THEROCK_BINARY_DIR}/dist/rocm PYTORCH_ROCM_ARCH="${THEROCK_AMDGPU_TARGETS}" USE_ROCM=ON USE_VULKAN=ON USE_CUDA=0 python3 -m build --wheel --no-isolation


## Adaptive C++
#cd ${CMAKE_SOURCE_DIR}/compiler/AdaptiveCpp
#if [ ! -d ${THEROCK_BINARY_DIR}/acpp.build ]; then
#    cmake -B${THEROCK_BINARY_DIR}/acpp.build -DCMAKE_INSTALL_PREFIX=/opt/acpp -DROCM_PATH=${THEROCK_BINARY_DIR}/dist/rocm -DCPACK_GENERATOR=DEB -DGPU_TARGETS=${GPU_TARGETS_COMMAS} -DCMAKE_CXX_COMPILER=clang++-18 -DWITH_OPENCL_BACKEND=OFF
#fi
#cmake --build ${THEROCK_BINARY_DIR}/acpp.build --target package
