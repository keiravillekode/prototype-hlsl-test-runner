# Test runner image for the Exercism HLSL track.
#
# Compiles HLSL to SPIR-V with Microsoft's DirectX Shader Compiler and executes
# it as a Vulkan compute shader on Mesa's lavapipe, a CPU implementation of
# Vulkan. Nothing here needs a GPU, which is what makes the track runnable on
# Exercism's infrastructure at all.
#
# Trixie rather than Bookworm: the published DXC binaries are linked against
# GLIBC 2.38, which Bookworm (2.36) does not provide.
ARG BASE=debian:trixie-slim@sha256:3a39a0592364683e6bab97937b72cad5a8fa6dcbbee90edb3bb48c7f8e94f258


# --- DXC -------------------------------------------------------------------
# Pinned so a rebuild cannot silently change the compiler students are graded
# against. v1.9.2607 is the July 2026 release; bump deliberately.
#
# The published archive is ~500 MB and almost all of it is static libraries and
# developer tooling. Only the driver binary and its shared library are needed to
# compile a shader. This happens in its own stage because ADD commits the
# downloaded archive to a layer of its own: deleting it later in the same stage
# would shrink the tree without shrinking the image.
FROM ${BASE} AS dxc

ARG DXC_VERSION=v1.9.2607
ARG DXC_ASSET=linux_dxc_2026_07_29.x86_x64.tar.gz
ADD https://github.com/microsoft/DirectXShaderCompiler/releases/download/${DXC_VERSION}/${DXC_ASSET} /tmp/dxc.tar.gz

RUN apt-get update && apt-get install -y --no-install-recommends binutils

# The release binaries ship unstripped: the debug symbols are 92% of
# libdxcompiler.so (300.6 MB down to 23.5 MB) and 97% of the driver itself.
# Nothing in the runner reads a DXC stack trace, so they go.
RUN set -eux; \
    mkdir -p /tmp/dxc /opt/dxc/bin /opt/dxc/lib; \
    tar xzf /tmp/dxc.tar.gz -C /tmp/dxc; \
    inner="$(find /tmp/dxc -maxdepth 1 -mindepth 1 -type d | head -1)"; \
    cp "${inner}/bin/dxc" /opt/dxc/bin/dxc; \
    cp "${inner}/lib/libdxcompiler.so" /opt/dxc/lib/; \
    strip --strip-unneeded /opt/dxc/bin/dxc /opt/dxc/lib/libdxcompiler.so; \
    chmod 755 /opt/dxc/bin/dxc


# --- Vulkan host -----------------------------------------------------------
FROM ${BASE} AS build

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential cmake libvulkan-dev

COPY host/ /src/host/
RUN cmake -S /src/host -B /src/build -DCMAKE_BUILD_TYPE=Release \
    && cmake --build /src/build \
    && strip /src/build/hlsl-runner


# --- Runtime ---------------------------------------------------------------
FROM ${BASE}

# bash, gawk and jq are what bin/run.sh and bin/report.awk are written against:
# gawk for its bitwise operators, which decode the shader's raw result words,
# and jq for every byte of JSON the runner emits. Debian's default awk is mawk,
# which has neither and(), rshift() nor multibyte %c.
# mesa-vulkan-drivers supplies lavapipe.
RUN apt-get update && apt-get install -y --no-install-recommends \
        bash gawk jq libvulkan1 mesa-vulkan-drivers \
    && rm -rf /var/lib/apt/lists/*

COPY --from=dxc /opt/dxc/ /opt/dxc/
COPY --from=build /src/build/hlsl-runner /opt/test-runner/bin/hlsl-runner
COPY bin/ /opt/test-runner/bin/
COPY include/ /opt/test-runner/include/

ENV DXC=/opt/dxc/bin/dxc \
    LD_LIBRARY_PATH=/opt/dxc/lib \
    HLSL_RUNNER=/opt/test-runner/bin/hlsl-runner \
    TESTING_INCLUDE=/opt/test-runner/include \
    REPORT_AWK=/opt/test-runner/bin/report.awk \
    LC_ALL=C.UTF-8

# Pin execution to lavapipe. Without this the loader would happily bind to a GPU
# if one ever appeared in the runtime environment, and results would stop being
# reproducible with what CI verified.
#
# The manifest is rewritten to a fixed path with an absolute library_path,
# because its real name is architecture-suffixed and has varied between Mesa
# packages. Resolving both once at build time keeps the environment below stable
# and makes the build fail loudly if the driver is missing, rather than
# producing an image that only fails when a student submits a solution.
#
# Note there is deliberately no VK_LOADER_DRIVERS_SELECT here: that variable
# glob-matches manifest *filenames*, so a bare "lvp" matches nothing and filters
# out every driver. VK_DRIVER_FILES already pins the loader to this one file.
#
# mesa-vulkan-drivers also carries the Intel, AMD, nouveau, virtio and gfxstream
# drivers, about 70 MB of hardware support for hardware that is not there. They
# are removed in the same layer that resolves lavapipe, both to save the space
# and so that no manifest but this one can ever be picked up. libLLVM and libz3
# stay: lavapipe JITs through them.
RUN set -eux; \
    icd="$(find /usr/share/vulkan/icd.d -name 'lvp_icd*.json' | head -1)"; \
    lib="$(find /usr/lib -name 'libvulkan_lvp.so' | head -1)"; \
    test -n "${icd}"; test -n "${lib}"; \
    jq --arg lib "${lib}" '.ICD.library_path = $lib' "${icd}" > /opt/test-runner/lvp_icd.json; \
    cat /opt/test-runner/lvp_icd.json; \
    find /usr/share/vulkan/icd.d -name '*.json' ! -name 'lvp_icd*.json' -delete; \
    find /usr/lib -name 'libvulkan_*.so' ! -name 'libvulkan_lvp.so' -delete

ENV VK_ICD_FILENAMES=/opt/test-runner/lvp_icd.json \
    VK_DRIVER_FILES=/opt/test-runner/lvp_icd.json

WORKDIR /opt/test-runner
ENTRYPOINT ["/opt/test-runner/bin/run.sh"]
