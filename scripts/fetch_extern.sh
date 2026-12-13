#!/usr/bin/env bash
# Fetch all third-party dependencies for mcvr/extern/ at the exact upstream MCVR
# (commit 6719d74) submodule commits used by Radiance 0.1.6-alpha (Android ARM64 port).
#
# Usage:
#   ./scripts/fetch_extern.sh
#
# Notes:
# - Upstream MCVR uses author-maintained forks/branches for NRD (`reblur-sh`)
#   and FidelityFX-SDK (`fsr3-linux-lj`). All dependencies below are pinned to
#   the exact 40-character commits recorded in upstream MCVR `6719d74`.
# - `DLSS` is fetched by default because MCVR's C++ sources and Android NGX stub
#   include `nvsdk_ngx_vk.h` at compile time (no proprietary DLSS binary is linked
#   or packaged on Android).
# - `xess` is desktop-only and optional on Android (set FETCH_XESS=1 to include it).

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
EXTERN_DIR="${ROOT_DIR}/mcvr/extern"
mkdir -p "${EXTERN_DIR}"

clone_or_update() {
    local name="$1"
    local url="$2"
    local ref="$3"
    local dest="${EXTERN_DIR}/${name}"

    if [[ -d "${dest}/.git" ]]; then
        echo "[skip] ${name} already exists at ${dest}"
        return 0
    fi

    echo "[fetch] ${name} <- ${url} (${ref})"
    if [[ "${ref}" =~ ^[0-9a-f]{40}$ ]]; then
        git clone --filter=blob:none --no-checkout "${url}" "${dest}"
        git -C "${dest}" checkout "${ref}"
    else
        git clone --depth 1 --branch "${ref}" "${url}" "${dest}"
    fi
}

# Core headers & utilities (pinned to upstream MCVR 6719d74 submodule commits)
clone_or_update "vulkan_headers" "https://github.com/KhronosGroup/Vulkan-Headers.git"                  "29f979ee5aa58b7b005f805ea8df7a855c39ff37"
clone_or_update "volk"           "https://github.com/zeux/volk.git"                                    "59d26900f53c7621a8ba8ab0e3f18d3bd883fa9a"
clone_or_update "vma"            "https://github.com/GPUOpen-LibrariesAndSDKs/VulkanMemoryAllocator.git" "1d8f600fd424278486eade7ed3e877c99f0846b1"
clone_or_update "glm"            "https://github.com/g-truc/glm.git"                                   "2d4c4b4dd31fde06cfffad7915c2b3006402322f"
clone_or_update "glfw"           "https://github.com/glfw/glfw.git"                                    "7b6aead9fb88b3623e3b3725ebb42670cbe4c579"
clone_or_update "stb"            "https://github.com/nothings/stb.git"                                 "f58f558c120e9b32c217290b80bad1a0729fbb2c"
clone_or_update "minizip-ng"     "https://github.com/zlib-ng/minizip-ng.git"                           "1b2308b2320d599738d9a612f7426ef880dfe22d"
clone_or_update "json"           "https://github.com/nlohmann/json.git"                                "80af29a39a5646bb7bf9ed3867db3f5e957a5d22"
clone_or_update "tinyexpr"       "https://github.com/Ljiong201108/tinyexpr.git"                        "e9799be7497f5563899104d455f74325c25e2418"
clone_or_update "sharc"          "https://github.com/NVIDIA-RTX/SHARC.git"                             "0b9f58bbc8c41736042d4da964830a247e424a00"

# Header-only compile dependency for NGX stub (`nvsdk_ngx_vk.h`; no DLSS binaries linked on Android)
clone_or_update "DLSS"           "https://github.com/Ljiong201108/DLSS.git"                            "a37a8e482734f677b29f7234d06255abfd3436f2"

# MCVR-customized denoiser & upscaler forks (pinned to exact MCVR 6719d74 commits)
clone_or_update "nrd"            "https://github.com/Ljiong201108/NRD.git"                             "6829bdbca88c49244cb0cfa8950d28c0459eee22"
clone_or_update "FidelityFX-SDK" "https://github.com/Interstellarss/FidelityFX-SDK.git"                "8b9c2ace7eb2eb81100ed68700986fe487fdc35a"

if [[ "${FETCH_XESS:-0}" == "1" ]]; then
    clone_or_update "xess"       "https://github.com/intel/xess.git"                                   "main"
fi

echo ""
echo "All mcvr/extern dependencies are ready in: ${EXTERN_DIR}"
echo "Next steps:"
echo "  1. Generate JNI headers before compiling mcvr:"
echo "       (cd radiance-mod && ./gradlew compileJava)"
echo "  2. Build Android runtime shader resources (.spv + advanced.zip + vanilla-pt.zip):"
echo "       python3 scripts/build_android_shader_resources.py"
echo "     (Optional, only after editing GLSL embedded in libcore.so:"
echo "       python3 scripts/regen_android_shaders.py)"
echo "  3. Build Android ARM64 static libraries for NRD (mcvr/extern/nrd),"
echo "     FidelityFX-SDK (mcvr/extern/FidelityFX-SDK), and Google shaderc (v2025.3),"
echo "     then configure & build mcvr/ with android_ndk.cmake (see README.md)."
echo "  4. Copy stripped libcore.so into radiance-mod/src/main/resources/libcore.so"
echo "     and package the mod JAR:"
echo "       (cd radiance-mod && ./gradlew build -PradianceTarget=android)"
