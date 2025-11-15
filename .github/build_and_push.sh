#!/bin/bash
# shellcheck disable=SC2086,SC2181
set -eou pipefail

# take ROS_DISTROS from the environment variable or default to "rolling"
ROS_DISTROS=${ROS_DISTROS:-"jazzy"}
# if ROS_DISTROS contains a " " (space), split it into an array
IFS=' ' read -r -a ROS_DISTROS <<< "$ROS_DISTROS"

BASE_DIR=$(git rev-parse --show-toplevel)
if [ $? -ne 0 ]; then
    echo "Error: Could not find base directory of repository."
    exit 1
fi

cd $BASE_DIR/.devcontainer || exit

for ROS_DISTRO in "${ROS_DISTROS[@]}"; do
    echo "Building and pushing chinouplus/ros2-${ROS_DISTRO} images..."
    
    # ----------------------------------------------------
    # Use docker buildx build for advanced caching and multi-arch support
    # ----------------------------------------------------

    # 1. Build and Push :base image
    CACHE_SCOPE_BASE="ros2-${ROS_DISTRO}-base"
    echo "--> Building :base image with cache scope: ${CACHE_SCOPE_BASE}"
    docker buildx build \
        --platform linux/amd64 \
        --build-arg=ROS_DISTRO="${ROS_DISTRO}" \
        --tag chinouplus/ros2-"${ROS_DISTRO}":base \
        -f Dockerfile.base \
        --cache-from type=gha,scope="${CACHE_SCOPE_BASE}" \
        --cache-to type=gha,mode=max,scope="${CACHE_SCOPE_BASE}" \
        --push .

    if [ $? -ne 0 ]; then
        echo "Error: Failed to build and push :base for ${ROS_DISTRO}"
        exit 1
    fi

    # 2. Build and Push :full image
    CACHE_SCOPE_FULL="ros2-${ROS_DISTRO}-full"
    echo "--> Building :full image with cache scope: ${CACHE_SCOPE_FULL}"
    # The :full image benefits from the :base image being pushed/cached if Dockerfile.full uses it
    docker buildx build \
        --platform linux/amd64 \
        --build-arg=ROS_DISTRO="${ROS_DISTRO}" \
        --tag chinouplus/ros2-"${ROS_DISTRO}":full \
        -f Dockerfile.full \
        --cache-from type=gha,scope="${CACHE_SCOPE_FULL}" \
        --cache-to type=gha,mode=max,scope="${CACHE_SCOPE_FULL}" \
        --push .
        
    if [ $? -ne 0 ]; then
        echo "Error: Failed to build and push :full for ${ROS_DISTRO}"
        exit 1
    fi
    # echo "Building and pushing ${ROS_DISTRO}..."
    # docker build --build-arg=ROS_DISTRO=${ROS_DISTRO} --tag chinouplus/ros2-${ROS_DISTRO}:base -f Dockerfile.base .
    # docker push chinouplus/ros2-${ROS_DISTRO}:base
    # docker build --build-arg=ROS_DISTRO=${ROS_DISTRO} --tag chinouplus/ros2-${ROS_DISTRO}:full -f Dockerfile.full .
    # docker push chinouplus/ros2-${ROS_DISTRO}:full
done
