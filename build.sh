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
ROCM_PATH=${THEROCK_BINARY_DIR}/dist/rocm
THEROCK_AMDGPU_TARGETS="gfx1100;gfx1101;gfx1102;gfx1103"
GPU_TARGETS_COMMAS="gfx1100,gfx1101,gfx1102,gfx1103"

## therock-jax
# cd ${CMAKE_SOURCE_DIR}/ml-libs/jax
# mkdir -p ${THEROCK_BINARY_DIR}/jax.build
# python3 "${CMAKE_SOURCE_DIR}/ml-libs/jax/build/build.py" build --wheels=jax,jaxlib,jax-rocm-plugin,jax-rocm-pjrt --rocm_amdgpu_targets="${GPU_TARGETS_COMMAS}" --rocm_path="${ROCM_PATH}" --rocm_version="${ROCM_VERSION}" --local_xla_path="${CMAKE_SOURCE_DIR}/ml-libs/xla" --bazel_startup_options="--bazelrc=build/rocm/rocm.bazelrc" --bazel_options=--config=rocm_release_wheel --bazel_options=--repo_env=ML_WHEEL_TYPE=release --python_version=${Python3_VERSION_MAJOR}.${Python3_VERSION_MINOR} --output_path="${THEROCK_BINARY_DIR}/jax.build" 
# touch ${THEROCK_BINARY_DIR}/jax.state

## therock-torch
# cd ${CMAKE_SOURCE_DIR}/ml-libs/pytorch
# python3 tools/amd_build/build_amd.py
# CMAKE_CUDA_COMPILER_LAUNCHER=ccache NUMA_DIR=${CMAKE_SOURCE_DIR}/cmake/finders ROCM_PATH=${ROCM_PATH} PYTORCH_ROCM_ARCH="${THEROCK_AMDGPU_TARGETS}" USE_ROCM=ON USE_VULKAN=ON USE_CUDA=0 python3 -m build --wheel --no-isolation
# touch ${THEROCK_BINARY_DIR}/pytorch.state

## Adaptive C++
#cd ${CMAKE_SOURCE_DIR}/compiler/AdaptiveCpp
#if [ ! -d ${THEROCK_BINARY_DIR}/acpp.build ]; then
#    cmake -B${THEROCK_BINARY_DIR}/acpp.build -DCMAKE_INSTALL_PREFIX=/opt/acpp -DROCM_PATH=${THEROCK_BINARY_DIR}/dist/rocm -DCPACK_GENERATOR=DEB -DGPU_TARGETS=${GPU_TARGETS_COMMAS} -DCMAKE_CXX_COMPILER=clang++-18 -DWITH_OPENCL_BACKEND=OFF
#fi
#cmake --build ${THEROCK_BINARY_DIR}/acpp.build --target package

