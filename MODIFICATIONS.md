# Modifications Notice (GPL-3.0 Section 5(a))

In accordance with **Section 5(a) of the GNU General Public License v3.0**, this file provides a prominent notice stating that the upstream works listed below have been modified for Android ARM64 support, along with the complete list of modified and newly added files.

- **Upstream Base**:
  - `Minecraft-Radiance/MCVR`: commit `6719d74e48e9073b5462a60b8779430150e36070` (`Release MCVR 0.1.6`)
  - `Minecraft-Radiance/Radiance`: `0.1.6-alpha` (Minecraft 1.21.4 Fabric)
- **Port Author / Modifier**: Llya (Bilibili: `海淀通史展` | Douyin: `小孙大王`)
- **Date of Modification**: `2026-12-10` (updated through `2026-12-22`, `v0.1.6-alpha+android.3`)

---

## Summary of Changes

1. **Android NDK ARM64 Build & Static Linking**: Added parameterized `mcvr/android_ndk.cmake`, Android platform stubs (`mcvr/android_stubs/`), and updated CMake configuration to cross-compile `libcore.so` for Android `arm64-v8a` statically linked with ARM64 builds of NRD (`reblur-sh`), AMD FidelityFX FSR 3 (`fsr3-linux-lj`), and Google `shaderc` (`v2025.3`).
2. **Vulkan Mobile Adaptation & RayQuery Path Tracing**: Replaced desktop `VK_KHR_ray_tracing_pipeline` with compute-shader `VK_KHR_ray_query` paths (both `advanced` shim path and `vanilla-pt` compute path), mapped ray-tracing barrier/descriptor/push-constant stages to compute, removed `Float64` / DLSS / desktop-only Vulkan requirements, adapted `ANativeWindow` surface creation, and fixed stained-glass horizon blur in NRD `prepare.comp` / `compose.comp`.
3. **Fabric Mod Packaging & Native Loader**: Updated `RadianceClient.java` with a 3-tier native library loader (`System.loadLibrary("core")` -> extract `libcore.so` from JAR root to temp dir -> game dir fallback), updated `fabric.mod.json` metadata/contacts to this fork, configured `radianceUiBackend=vulkan` default in `gradle.properties` with `-PradianceTarget=android` ARM64 packaging support in `radiance-mod/build.gradle`, and added reproducible dependency fetch, runtime shader compilation (`scripts/build_android_shader_resources.py`), and embedded shader regeneration scripts in `scripts/`.

---

## Complete File-by-File Inventory

### 1. Modified Files in `mcvr/` (37 files vs. upstream `6719d74`)

- **Build & Common Headers**
  - `mcvr/CMakeLists.txt`
  - `mcvr/src/CMakeLists.txt`
  - `mcvr/src/core/CMakeLists.txt`
  - `mcvr/src/core/all_extern.hpp`
  - `mcvr/src/common/mapping.hpp`
- **GLFW / JNI Middleware**
  - `mcvr/src/core/glfw_bind.cpp`
  - `mcvr/src/core/middleware/com_radiance_client_proxy_vulkan_PipelineStateProxy_ViewportState.cpp`
  - `mcvr/src/core/middleware/com_radiance_client_proxy_vulkan_RendererProxy.cpp`
- **Vulkan Core Layer**
  - `mcvr/src/core/vulkan/command.cpp`
  - `mcvr/src/core/vulkan/descriptor.cpp`
  - `mcvr/src/core/vulkan/device.cpp`
  - `mcvr/src/core/vulkan/device.hpp`
  - `mcvr/src/core/vulkan/dynamic_pipeline.cpp`
  - `mcvr/src/core/vulkan/physical_device.cpp`
  - `mcvr/src/core/vulkan/physical_device.hpp`
  - `mcvr/src/core/vulkan/pipeline.cpp`
  - `mcvr/src/core/vulkan/shader.cpp`
  - `mcvr/src/core/vulkan/shader.hpp`
  - `mcvr/src/core/vulkan/swapchain.cpp`
  - `mcvr/src/core/vulkan/window.cpp`
  - `mcvr/src/core/vulkan/window_surface.cpp`
- **Renderer, UI, Upscaler, Denoiser & Shader Pack Modules**
  - `mcvr/src/core/render/entities.cpp`
  - `mcvr/src/core/render/fsr_frame_generation.cpp`
  - `mcvr/src/core/render/render_framework.cpp`
  - `mcvr/src/core/render/modules/ui_module.cpp`
  - `mcvr/src/core/render/modules/world/fsr_upscaler/fsr_upscaler_module.cpp`
  - `mcvr/src/core/render/modules/world/main_render/main_render_module.cpp`
  - `mcvr/src/core/render/modules/world/main_render/main_render_module.hpp`
  - `mcvr/src/core/render/modules/world/main_render/submodules/world_prepare.cpp`
  - `mcvr/src/core/render/modules/world/main_render/submodules/world_prepare.hpp`
  - `mcvr/src/core/render/modules/world/nrd/nrd_module.cpp`
  - `mcvr/src/core/render/modules/world/nrd/nrd_wrapper.cpp`
  - `mcvr/src/core/render/modules/world/shader_pack/shader_pack.cpp`
  - `mcvr/src/core/render/modules/world/shader_pack/shader_pack.hpp`
- **Upstream Shaders**
  - `mcvr/src/shader/world/nrd/compose.comp`
  - `mcvr/src/shader/world/nrd/prepare.comp`
  - `mcvr/src/shader/world/ray_tracing/internal/advanced/lighting/restir/visibility.rgen`

### 2. Newly Added Files in `mcvr/` (14 files)

- `mcvr/android_ndk.cmake`
- `mcvr/android_stubs/include/spirv-headers/GLSL.std.450.h`
- `mcvr/android_stubs/include/spirv-headers/spirv.hpp`
- `mcvr/android_stubs/src/ngx_android_stub.cpp`
- `mcvr/src/core/vulkan/android_spv_overrides.hpp`
- `mcvr/src/core/render/modules/world/main_render/advanced_rq_overrides.hpp`
- `mcvr/src/core/render/modules/world/main_render/vanilla_pt_rayquery_spv.hpp`
- `mcvr/src/shader/world/ray_tracing/internal/advanced_rq_override/adv_rayquery_shim.glsl`
- `mcvr/src/shader/world/ray_tracing/internal/advanced_rq_override/lighting/cache/sharc.glsl`
- `mcvr/src/shader/world/ray_tracing/internal/advanced_rq_override/lighting/restir/neighborhoods.comp`
- `mcvr/src/shader/world/ray_tracing/internal/advanced_rq_override/scene/materials/any_hit.glsl`
- `mcvr/src/shader/world/ray_tracing/internal/advanced_rq_override/util/vista.glsl`
- `mcvr/src/shader/world/ray_tracing/internal/vanilla-pt/sharc_resolve_ssbo.comp`
- `mcvr/src/shader/world/ray_tracing/internal/vanilla-pt/world/vanilla_pt_rayquery.comp`

### 3. Modified Files in `radiance-mod/` (4 files vs. upstream `0.1.6-alpha`)

- `radiance-mod/build.gradle`
- `radiance-mod/gradle.properties`
- `radiance-mod/src/main/java/com/radiance/client/RadianceClient.java`
- `radiance-mod/src/main/resources/fabric.mod.json`

### 4. Repository Root, Helper Scripts & Documentation Added

- `.gitignore`
- `LICENSE`
- `MODIFICATIONS.md`
- `README.md`
- `THIRD-PARTY-LICENSES.md`
- `docs/screenshots/01_stained_glass_corridor.jpg`
- `docs/screenshots/02_emissive_ores_reflections.jpg`
- `docs/screenshots/03_lava_cave_gi.jpg`
- `docs/screenshots/04_lava_corridor_bounce_gi.jpg`
- `docs/screenshots/05_metallic_blocks_pbr_reflections.jpg`
- `docs/screenshots/06_torch_tunnel_restir_lighting.jpg`
- `scripts/build_android_shader_resources.py`
- `scripts/fetch_extern.sh`
- `scripts/regen_android_shaders.py`

---

## License

All new and modified files above are licensed under the **GNU General Public License v3.0 (GPL-3.0)** in accordance with upstream Radiance and MCVR. See [LICENSE](./LICENSE) and [THIRD-PARTY-LICENSES.md](./THIRD-PARTY-LICENSES.md).


### Update 2026-12-21 (`v0.1.6-alpha+android.2`)

- **Fixed Adreno 750 torch / ReSTIR direct-light dark halo**: Rewrote `mcvr/src/shader/world/ray_tracing/internal/advanced/lighting/restir/visibility.rgen` `main()` control flow from multi-exit early `return` + ternary `?:` to equivalent single-exit `if/else` (and `float32` output arithmetic clamped to `ADV_FP16_MAX`), resolving an Adreno 750 `-O0` shader miscompilation while preserving 100% of upstream Radiance lighting math (`restirSpatialOutlierScale` intact).
- **Restored PC-parity NRD & glass sky-refraction**: Reverted `fireflySuppressorMinRelativeScale` from `2.5f` back to upstream `1.0f` in `mcvr/src/core/render/modules/world/nrd/nrd_module.cpp`, and removed the `output/pixel.glsl` override from `mcvr/src/core/render/modules/world/main_render/advanced_rq_overrides.hpp`, `mcvr/src/shader/world/ray_tracing/internal/advanced_rq_override/`, and `scripts/regen_android_shaders.py`.
- **Fixed Android `dlopen` symbol stub**: Added `glslang::TShader::setHlslIoMapping(bool) {}` stub in `mcvr/android_stubs/src/ngx_android_stub.cpp`.
- **Version bump**: Updated `radiance-mod/gradle.properties` to `mod_version=0.1.6-alpha+android.2`.


### Update 2026-12-22 (`v0.1.6-alpha+android.3`)

- **Auto-clean stale `cache/advanced_rq` overrides on upgrade**: Updated `ensureAdvancedRqOverrideDir()` in `mcvr/src/core/render/modules/world/main_render/main_render_module.cpp` to remove stale files left over from older releases (such as `output/pixel.glsl` from `android.1`) and prune empty subdirectories while preserving active `kOverrideFiles` and runtime-generated top-level `gen_*.comp` shaders.
- **Removed `setHlslIoMapping` stub & linked full HLSL `shaderc`**: Deleted the `glslang::TShader::setHlslIoMapping(bool)` empty stub from `mcvr/android_stubs/src/ngx_android_stub.cpp` and linked `libcore.so` against a complete HLSL-enabled Android ARM64 `shaderc` `v2025.3` `libshaderc_combined.a`.
- **Stripped `libcore.so` & version bump**: Stripped `.symtab` / unneeded symbols from `libcore.so` via `llvm-strip --strip-unneeded` (~29 MB), bumped `radiance-mod/gradle.properties` to `mod_version=0.1.6-alpha+android.3`, and updated release filenames in `README.md`.
