FROM debian:forky-20261123 AS therock_forky

ENV OS_ID_VERSION=debian-forky
ENV DEBIAN_FRONTEND=noninteractive
ENV DEBCONF_NONINTERACTIVE_SEEN=true

ARG PKG_SYSDEPS="libdw-dev libbacktrace-dev python3-zstandard"
ARG PKG_JAX="bazel-bootstrap ca-certificates binutils-gold libxml2-dev patchelf clang lld"
ARG PKG_PYTORCH="python3-build python3-six libvulkan-dev glslc"
# pytorch requires a newer python3-scikit-build-core, use pip3 for that
ARG PKG_ACPP="llvm llvm-dev lld clang libclang-dev libclang-rt-dev libomp-dev libedit-dev spirv-tools opencl-c-headers opencl-clhpp-headers"

RUN sed -i 's/^Components: main$/& contrib non-free/' /etc/apt/sources.list.d/debian.sources && \
	apt update -qq

RUN apt install --no-upgrade --no-install-recommends -y -qq \
	apt-utils ca-certificates sed gnupg locales sudo unzip wget debhelper-compat llvm jq \
	curl git git-lfs file fakeroot rsync cpio build-essential cmake ninja-build ccache \
	rpm gfortran tcl libgtest-dev libgmock-dev \
	libboost-all-dev libgrpc-dev googletest ocaml-platform libfmt-dev nasm \
	libdwarf-dev libelf-dev libpci-dev libgmp-dev libmpfr-dev libsqlite3-dev \
	libbz2-dev nlohmann-json3-dev libfdeep-dev libeigen3-dev libfplus-dev \
	zlib1g-dev libhdf5-dev libblis-serial-dev libmsgpack-cxx-dev libblas-dev \
	libdrm-dev mesa-common-dev libva-dev libglew-dev libsystemd-dev libnuma-dev libomp-dev \
	libopenblas-dev libfftw3-dev libopencv-dev ocl-icd-opencl-dev libva-dev \
	libnl-genl-3-dev libmnl-dev libmount-dev libva-dev \
	mpich pigz re2c redis-tools xxd xsltproc \
	python3 python3-numpy python3-dev python3-pip python3-venv python3-wheel python3-barectf python3-yaml \
	python3-requests python3-setuptools python3-msgpack python3-lxml python3-pygit2 python3-tqdm \
	python3-sphinx python3-myst-parser python3-websockets python3-git python3-tqdm python3-joblib python3-boto3 \
	python3-pyelftools \
	ffmpeg libavcodec-dev libavformat-dev libavutil-dev libswscale-dev x265 fdkaac \
	doxygen texinfo texlive bison flex libtool gettext ${PKG_SYSDEPS} ${PKG_JAX} ${PKG_PYTORCH} ${PKG_ACPP}

RUN pip3 install --break-system-packages CppHeaderParser lit scikit-build-core

# Rock's Sysdeps and rocGDB requires patchelf
WORKDIR /tmp/install-patchelf
ENV PATCHELF_GIT_REF="d0f70eea5397606c486857e0a105e53ec123904a"
COPY install_patchelf.sh ./
RUN ./install_patchelf.sh "${PATCHELF_GIT_REF}" && cd /tmp && rm -rf /tmp/install-patchelf

# Mirage requires rust, HIPfire uses cargo-deb to make a package.
RUN apt install --no-upgrade --no-install-recommends -y -qq cargo rust-llvm && \
	cargo install cargo-deb

# Stop spawning processes until memory load is reasonable. install /usr/local/lib/memstop.so
COPY <<"EOT" /usr/bin/ninja_memstop
#!/bin/sh
MEMSTOP_PERCENT=20 LD_PRELOAD=/usr/local/lib/memstop.so /usr/bin/ninja "$@"
EOT
RUN git clone https://github.com/surban/memstop.git /tmp/memstop && \
	cd /tmp/memstop && make install && \
	chmod +x /usr/bin/ninja_memstop && \
	cd /tmp && rm -rf /tmp/memstop

# Some build steps/test are looking for ROCM
#RUN echo "/workspace/build/${OS_ID_VERSION}/dist/rocm/lib" >> /etc/ld.so.conf.d/rocm.conf && \
#	ldconfig

# '/usr/local/bin/ccache' is hardcoded in the build scripts, so symlink that:
RUN for p in amdclang amdclang++ hipcc ccache; do ln -sv /usr/bin/ccache /usr/local/bin/$p; done
RUN update-ccache-symlinks
ENV PATH="/usr/lib/ccache:$PATH:/workspace/build/${OS_ID_VERSION}/dist/rocm/bin"

# The build scripts use python in their shebang, instead of python3
RUN update-alternatives --install /usr/local/bin/python python /usr/bin/python3 3 && \
	update-alternatives --install /usr/local/bin/clang clang /usr/bin/clang-22 22 && \
	update-alternatives --install /usr/local/bin/clang++ clang++ /usr/bin/clang++-22 22

# Setup the user, with sudo rights
RUN echo "%sudo ALL=(ALL) NOPASSWD: ALL" >> /etc/sudoers
RUN groupadd -g 105 render && groupadd -g 1000 rocm
RUN useradd --system --create-home -u 1000 -g 1000 rocm && \
	usermod -aG sudo,video,render rocm && \
	mkdir -p /home/rocm/.cache/pip
USER rocm
WORKDIR /tmp
