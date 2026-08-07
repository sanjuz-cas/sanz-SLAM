# Photo-SLAM Dockerfile
# Based on the dependency table in HuajianUP/Photo-SLAM's README
# (Ubuntu 22.04 / CUDA 11.8 / cuDNN 8.7.0 / OpenCV 4.8.0 / LibTorch 2.0.1+cu118 column)
#
# NOTE: This is written from the documented dependency versions + build.sh steps,
# not copied from the community Docker example referenced in the repo (couldn't
# confirm its exact contents). Treat this as a solid starting point to debug from,
# not a guaranteed one-shot build. Expect to iterate.

FROM nvidia/cuda:11.8.0-cudnn8-devel-ubuntu22.04

ENV DEBIAN_FRONTEND=noninteractive
ENV TZ=UTC

# ---- System dependencies ----
# From README's apt install line + standard build tooling
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    cmake \
    git \
    wget \
    unzip \
    pkg-config \
    libeigen3-dev \
    libboost-all-dev \
    libjsoncpp-dev \
    libopengl-dev \
    mesa-utils \
    libglfw3-dev \
    libglm-dev \
    libgtk-3-dev \
    libavcodec-dev \
    libavformat-dev \
    libswscale-dev \
    python3 \
    python3-pip \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /workspace

# ---- OpenCV 4.8.0 built with CUDA + opencv_contrib ----
# The README specifies OpenCV must be built with CUDA support -- a stock
# `pip install opencv-python` or `apt install libopencv-dev` will NOT work,
# it needs WITH_CUDA=ON at compile time.
RUN git clone --branch 4.8.0 --depth 1 https://github.com/opencv/opencv.git && \
    git clone --branch 4.8.0 --depth 1 https://github.com/opencv/opencv_contrib.git

RUN mkdir -p opencv/build && cd opencv/build && \
    cmake -DCMAKE_BUILD_TYPE=RELEASE \
          -DWITH_CUDA=ON \
          -DWITH_CUDNN=ON \
          -DOPENCV_DNN_CUDA=ON \
          -DWITH_NVCUVID=ON \
          -DCUDA_TOOLKIT_ROOT_DIR=/usr/local/cuda \
          -DOPENCV_EXTRA_MODULES_PATH=/workspace/opencv_contrib/modules \
          -DBUILD_EXAMPLES=OFF \
          -DBUILD_TESTS=OFF \
          -DBUILD_PERF_TESTS=OFF \
          .. && \
    make -j"$(nproc)" && \
    make install && \
    ldconfig

# ---- LibTorch 2.0.1+cu118 (cxx11 ABI) ----
RUN wget -q https://download.pytorch.org/libtorch/cu118/libtorch-cxx11-abi-shared-with-deps-2.0.1%2Bcu118.zip \
    -O libtorch.zip && \
    unzip -q libtorch.zip -d /workspace/lib && \
    rm libtorch.zip

# ---- Clone your fork ----
# Swap this URL for your fork once you've created it
ARG REPO_URL=https://github.com/YOUR_USERNAME/Photo-SLAM.git
ARG REPO_BRANCH=main
RUN git clone --recursive --branch ${REPO_BRANCH} ${REPO_URL} Photo-SLAM

WORKDIR /workspace/Photo-SLAM

# Point build at the LibTorch we just downloaded
ENV Torch_DIR=/workspace/lib/libtorch/share/cmake/Torch

# ---- Build ----
# Mirrors build.sh: builds ORB-SLAM3 (+ DBoW2, g2o, Sophus, vocabulary), then Photo-SLAM itself
RUN chmod +x ./build.sh && \
    sed -i "s|cmake ..|cmake .. -DTorch_DIR=${Torch_DIR}|g" build.sh || true && \
    ./build.sh

CMD ["/bin/bash"]
