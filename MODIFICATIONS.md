# Modifications Notice (GPL-3.0 Section 5(a))

In accordance with **Section 5(a) of the GNU General Public License v3.0**, this file states that the upstream works listed below have been modified for Android ARM64 support.

- **Upstream Base**:
  - `Minecraft-Radiance/MCVR`: commit `6719d74` (`Release MCVR 0.1.6`)
  - `Minecraft-Radiance/Radiance`: `0.1.6-alpha` (Minecraft 1.21.4 Fabric)
- **Port Author / Modifier**: Llya (Bilibili: `海淀通史展` | Douyin: `小孙大王`)
- **Date of Modification**: `2026-12-10`

## Summary of Modifications

### 1. C++ Vulkan Renderer (`mcvr/`)

- **Android NDK ARM64 Build System**: Added parameterized `android_ndk.cmake`, Android platform stubs (`android_stubs/`), and updated `CMakeLists.txt` / `src/core/CMakeLists.txt` to statically link ARM64 builds of NVIDIA NRD, AMD FidelityFX FSR 3, and Google `shaderc`.
- **Vulkan Surface, Device & Swapchain Adaptation**: Updated `src/core/vulkan/{physical_device,device,window,window_surface,swapchain,command,descriptor,pipeline,dynamic_pipeline,shader}.{hpp,cpp}` and `src/core/glfw_bind.cpp` for Android `ANativeWindow` surface creation, optional desktop extension skipping (`VK_KHR_ray_tracing_pipeline`, `VK_EXT_extended_dynamic_state3`, DLSS), and Vulkan 1.2/1.3 SPIR-V target compatibility.
- **Hardware `VK_KHR_ray_query` Compute Path**: Added `VK_KHR_ray_query` compute pipeline overrides (`src/shader/world/ray_tracing/internal/advanced_rq_override/`, `src/shader/world/ray_tracing/internal/vanilla-pt/world/vanilla_pt_rayquery.comp`, `sharc_resolve_ssbo.comp`) and corresponding dispatch/SHARC adaptation in `src/core/render/modules/world/main_render/main_render_module.{hpp,cpp}` and `submodules/world_prepare.{hpp,cpp}`.
- **Mobile Shader & NRD Compatibility**: Removed desktop `Float64` requirements on Android (`src/common/mapping.hpp` via `ANDROID_NO_FP64`), added Android format fallback and compute-stage barriers in `src/core/render/modules/world/nrd/{nrd_module,nrd_wrapper}.cpp`, and preserved stained-glass surface albedo demodulation/remodulation across sky-backed smooth transmission pixels in `src/shader/world/nrd/{prepare,compose}.comp`.

### 2. Fabric Java Mod (`radiance-mod/`)

- **Android Native Library Loader**: Updated `src/main/java/com/radiance/client/RadianceClient.java` to support standalone single-JAR extraction and loading of `libcore.so` on Android/Linux with automatic fallback.
- **Mod Metadata**: Updated `src/main/resources/fabric.mod.json` to clearly identify this release as an unofficial Android port (`Radiance (Android Port)`, version `0.1.6-alpha+android.1`), preserving upstream authors (`LJIONG`, `Interstellarss`), adding contributor `Llya`, and routing issue/source links to this fork so mobile bug reports do not burden the upstream PC issue tracker.
