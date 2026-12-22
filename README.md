# Radiance (Android ARM64 Port)

> **非官方社区移植版 / Unofficial Community Android Port**  
> 本项目基于开源项目 [Minecraft-Radiance/Radiance](https://github.com/Minecraft-Radiance/Radiance) 与 [Minecraft-Radiance/MCVR](https://github.com/Minecraft-Radiance/MCVR)（0.1.6-alpha）移植至 Android ARM64。  
> **手机端问题请在[本仓库 Issues](https://github.com/Llya-lumenix/Radiance-Android/issues)提交，请勿向原版作者反馈手机端移植问题。**

- **原作者 / Upstream Authors**: LJIONG, Interstellarss ([Minecraft-Radiance](https://github.com/Minecraft-Radiance))
- **安卓移植 / Android Port**: **Llya**（B站：`海淀通史展` ｜ 抖音：`小孙大王`）
- **开源协议 / License**: GNU GPL v3.0（详见 [LICENSE](./LICENSE)、[THIRD-PARTY-LICENSES.md](./THIRD-PARTY-LICENSES.md) 与 [MODIFICATIONS.md](./MODIFICATIONS.md)）

---

## 简介 / Overview

将 Radiance 0.1.6-alpha 的纯 Vulkan 路径追踪渲染器（MCVR）移植到 Android ARM64（面向 0.1.6 的社区移植版本，包含移动端适配与降级策略）：

- **真·硬件光追（`VK_KHR_ray_query`）**：针对移动端 Vulkan 驱动普遍缺失 `VK_KHR_ray_tracing_pipeline` 的限制，使用计算着色器 + `VK_KHR_ray_query` 重写硬件光线追踪路径，直接调用移动端 GPU 硬件光追核心与标准 BLAS/TLAS 加速结构。
- **单 JAR 开箱即用**：将 ARM64 版的 **NRD 降噪**（上游 MCVR 定制分支 `Ljiong201108/NRD@reblur-sh`）、**AMD FidelityFX FSR 3 超分**（上游 MCVR 定制分支 `Interstellarss/FidelityFX-SDK@fsr3-linux-lj`）与 **Google shaderc**（`v2025.3`）全部静态编译进 `libcore.so` 并打入单个 Fabric Mod `.jar`，无需额外安装插件 APK。
- **移动端驱动适配与降级**：移除桌面端 `Float64` / DLSS 等手机不支持的扩展与指令；保留 SHARC 全局光照缓存、ReSTIR 直接光、体积雾与 PBR 材质管线，并针对移动端调整参数与降级策略：RayQuery SHARC 缓存容量上限设为 2^20（不支持 64-bit 原子操作时自动降级至 32-bit 锁或回退 `USE_SHARC=0`），NRD 降噪参数（`fireflySuppressorMinRelativeScale=1.0` 与 `REBLUR_PERFORMANCE_MODE`）均沿用上游 MCVR 默认设置。

### 实机截图 / Screenshots

> *Captured on Samsung Galaxy S24 Ultra (Snapdragon 8 Gen 3 / Adreno 750, ZalithLauncher v2, Vulkan `VK_KHR_ray_query`)*

| 染色玻璃透射与镜面反射 / Stained Glass & Reflections | 自发光矿石与光泽反射 / Emissive Ores & Specular Reflections |
| :---: | :---: |
| ![Stained glass corridor path tracing](./docs/screenshots/01_stained_glass_corridor.jpg) | ![Emissive ores glossy reflections](./docs/screenshots/02_emissive_ores_reflections.jpg) |
| **岩浆洞穴全局光照 / Lava Cave GI & Emissive Ores** | **岩浆走廊间接漫反射 / Lava Corridor Indirect Bounce Lighting** |
| ![Lava cave global illumination](./docs/screenshots/03_lava_cave_gi.jpg) | ![Lava corridor indirect bounce lighting](./docs/screenshots/04_lava_corridor_bounce_gi.jpg) |
| **金属矿块 PBR 镜面反射 / Metallic Blocks PBR & Specular Reflections** | **矿道火把 ReSTIR 直接光照 / Minecart Tunnel Torch ReSTIR Lighting** |
| ![Metallic blocks PBR specular reflections](./docs/screenshots/05_metallic_blocks_pbr_reflections.jpg) | ![Minecart tunnel torch ReSTIR direct lighting](./docs/screenshots/06_torch_tunnel_restir_lighting.jpg) |

---

## 硬件与环境要求 / Requirements

| 项目 | 要求 / 说明 |
| :---- | :---- |
| **Minecraft 版本** | Java Edition **1.21.4**（Fabric Loader `>= 0.16.9` + Fabric API） |
| **启动器要求** | 需支持原生 Vulkan 且以 `ANativeWindow*` 作为 GLFW 窗口句柄的 Pojav 系启动器（如 **ZalithLauncher v2**） |
| **硬件硬性要求** | 必须支持 **Vulkan 1.3**、**`VK_KHR_ray_query`** 与 **`VK_KHR_acceleration_structure`**（无硬件光追核心的旧处理器无法运行） |
| **内存建议** | **12 GB RAM 及以上**（路径追踪 + 降噪 + JVM 峰值内存占用较高，8 GB 机型极易因系统 OOM 闪退） |
| **实测通过设备** | Samsung Galaxy S24 Ultra（骁龙 8 Gen 3 / Adreno 750，Android 16，ZalithLauncher v2） |
| **未实测芯片说明** | 骁龙 8 Gen 2 / 8 Elite、天玑 9200 / 9300 / 9400 等具备硬光追的芯片理论上可行，但**作者无对应真机，未做实测，不保证兼容**；欢迎开发者直接拉取本仓库源码自行适配或根据 `latest_game.log` 修复驱动差异。 |

### 光影包兼容边界 / Shader Pack Scope

由于移动端 GPU 普遍不支持桌面端 `VK_KHR_ray_tracing_pipeline`，当前 RayQuery 移植路径对光影包采用两套处理策略：

1. **内置 `advanced` 路径追踪包（仅适配 0.1.6 内置结构）**（目录含 `scene/hit.glsl`）：通过 `generateAdvancedRayQueryComp()` + `adv_rayquery_shim.glsl` 将上游 **0.1.6 内置 `advanced` 光影包**的固定 pass 与 `rayPayloadEXT` 声明转换为 `VK_KHR_ray_query` 计算着色器（针对 0.1.6 内置 11 个 `.rgen` / 6 组 pass 名称与默认 `.rmiss` 逻辑定向适配，并非通用 PC `.rgen` 编译器；若修改光影结构导致编译失败，将沿用上游 `shader.cpp` 的退出行为）。
2. **内置 `vanilla-pt` 与其他光影包**：统一回退到内置的 `vanilla_pt_rayquery.comp` 计算路径追踪着色器（第三方 PC 光影包自定义的 `.rgen` / `.rchit` 暂不直接运行）。

---

## 安装方法 / Installation

1. 在支持原生 Vulkan 的安卓 MC 启动器（如 ZalithLauncher v2）中安装 **Minecraft 1.21.4 + Fabric** 与对应版本的 **Fabric API**。
2. 前往本仓库 [Releases](https://github.com/Llya-lumenix/Radiance-Android/releases) 下载 `radiance-0.1.6-alpha+android.3-fabric-1.21.4-arm64.jar`。
3. 将 `.jar` 放入游戏的 `mods` 文件夹即可启动（无需额外安装插件 APK；如使用移动端 OpenGL 转译渲染器，无需在渲染器内开启额外 FSR 选项）。
4. 首次进图或切换光影质量选项时，内置 `shaderc` 会现场编译 SPIR-V 并缓存，短暂卡顿属于正常现象。

---

## 仓库结构 / Repository Structure

- `mcvr/`：基于 MCVR 0.1.6 移植的 C++/Vulkan 渲染器源码、RayQuery 着色器与参数化 Android NDK 构建配置（`android_ndk.cmake`）。
- `radiance-mod/`：基于 Radiance 0.1.6 调整的 Fabric 1.21.4 Java 模组源码（包含 Android 原生库自动加载、Vulkan UI 默认配置及 `-PradianceTarget=android` 跨平台打包支持）。
- `docs/screenshots/`：README 中展示的 Samsung Galaxy S24 Ultra 实机截图（6 张 JPG）。
- `scripts/`：
  - `fetch_extern.sh`：一键拉取 `mcvr/extern/` 所需的全部第三方依赖（含上游 MCVR 指定的精确分支与提交）。
  - `build_android_shader_resources.py`：一键编译全部 **85** 个运行时 SPIR-V 着色器（`-DANDROID_NO_FP64`，可选 `spirv-val` 校验）并打包内置光追光影包 `advanced.zip` 与 `vanilla-pt.zip` 至 `radiance-mod/src/main/resources/shaders/`。
  - `regen_android_shaders.py`：一键从 `mcvr/src/shader/` 中的 GLSL 源码（加 `-DANDROID_NO_FP64`，按目标着色器自动匹配 `vulkan1.2` / `vulkan1.3`）重新编译并生成三个嵌入式 Android 着色器头文件（`android_spv_overrides.hpp`、`vanilla_pt_rayquery_spv.hpp`、`advanced_rq_overrides.hpp`）。

---

## 从源码编译 / Building from Source

交叉编译原生库推荐使用 **Linux** 或 **Windows + WSL 2 (Ubuntu)**，提前安装 **Android NDK（推荐 r26d+）**、**CMake**、**Ninja**、**Python 3**、**JDK 21**、**glslangValidator**（推荐同时安装 `spirv-val`）。（最后一步使用 `-PradianceTarget=android` 打包 `.jar` 支持 Linux / WSL 2 / Windows / macOS。）

### 1. 拉取 `mcvr/extern/` 第三方依赖

> **注意**：上游 MCVR 实际使用的 NRD 与 FSR 3 是作者维护的特定分支，而非官方主线默认分支：
>
> - NRD：`https://github.com/Ljiong201108/NRD.git`（分支 `reblur-sh`，提交 `6829bdbc`）
> - FidelityFX-SDK：`https://github.com/Interstellarss/FidelityFX-SDK.git`（分支 `fsr3-linux-lj`，提交 `8b9c2ace`）
> - Google shaderc：独立拉取 `https://github.com/google/shaderc`（`v2025.3`）并交叉编译为 Android `arm64-v8a` 静态库 `libshaderc_combined.a`

运行根目录脚本一键拉齐 `mcvr/extern/`：

```sh
./scripts/fetch_extern.sh
```

### 2. 生成 JNI 头文件（编译 `mcvr/` 前必做）

`mcvr/src/core/middleware/*.cpp` 依赖 `radiance-mod/src/main/native/include/` 下由 `javac -h` 生成的 JNI 头文件（该目录位于 `.gitignore` 中）；而在拥有 `libcore.so` 之前直接运行 `./gradlew build` 会因原生库检查而失败。请先单独执行 `compileJava` 生成 JNI 头文件：

```sh
cd radiance-mod
./gradlew compileJava
```

### 3. 生成 Android 运行时着色器资源

由于 `mcvr/src/CMakeLists.txt` 在 `ANDROID` 模式下跳过桌面端 `add_subdirectory(shader)` 构建，需要在打包 `.jar` 前运行以下脚本生成 `radiance-mod/src/main/resources/shaders/`（包含全部 85 个 `.spv` 与 `world/ray_tracing/{advanced,vanilla-pt}.zip`）：

```sh
python3 scripts/build_android_shader_resources.py
```

> 若你还修改了嵌入在 `libcore.so` 中的 GLSL 着色器源码（如 `prepare.comp`、`compose.comp`、`vanilla_pt_rayquery.comp` 或 `advanced_rq_override/`），可再运行以下命令重新生成三个嵌入式 `.hpp` 头文件：
>
> ```sh
> python3 scripts/regen_android_shaders.py
> ```

### 4. 交叉编译 Android ARM64 原生核心 `libcore.so`

先使用 Android NDK（`arm64-v8a`，API 29+）准备好以下三组第三方 ARM64 静态库，再配置并编译 `mcvr/`：

- **NRD（`mcvr/extern/nrd` -> `libNRD.a`）**：与 `mcvr/CMakeLists.txt` 一致，需启用 `NRD_STATIC_LIBRARY=ON`、`NRD_EMBEDS_SPIRV_SHADERS=ON`、`REBLUR_PERFORMANCE_MODE=ON`、`NRD_NORMAL_ENCODING=2`、`NRD_ROUGHNESS_ENCODING=1`。
- **FidelityFX-SDK（`mcvr/extern/FidelityFX-SDK` -> `MCVR_FFX_BUILD_DIR`）**：`mcvr/src/core/CMakeLists.txt` 会链接 `MCVR_FFX_BUILD_DIR/bin/libamd_fidelityfx_vk.a` 与 `MCVR_FFX_BUILD_DIR/ffx_sdk/` 下的 7 个静态库：`libffx_fsr3_x64.a`、`libffx_fsr3upscaler_x64.a`、`libffx_frameinterpolation_x64.a`、`libffx_opticalflow_x64.a`、`libffx_fsr2_x64.a`、`libffx_denoiser_x64.a`、`libffx_backend_vk_x64.a`（`_x64` 为上游 `FidelityFX-SDK` 的 `VK_X64` 后端目标命名）。
- **Google shaderc（`v2025.3`）**：提供包含 `shaderc/shaderc.hpp` 的 `MCVR_SHADERC_INCLUDE_DIR` 与静态库 `libshaderc_combined.a`（`MCVR_SHADERC_LIB`）。

配置并编译 `mcvr/`：

```sh
cd mcvr
cmake -B build_android -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE=android_ndk.cmake \
  -DANDROID_NDK_HOME=/path/to/android-ndk \
  -DANDROID_API_LEVEL=29 \
  -DCMAKE_BUILD_TYPE=Release \
  -DJAVA_PROJECT_ROOT_DIR="$(pwd)/../radiance-mod" \
  -DMCVR_UI_BACKEND=VULKAN \
  -DMCVR_ENABLE_NRD=OFF \
  -DMCVR_ENABLE_FFX_UPSCALER=OFF \
  -DMCVR_ENABLE_XESS=OFF \
  -DMCVR_NRD_LIB=/path/to/libNRD.a \
  -DMCVR_FFX_BUILD_DIR=/path/to/ffx_arm64_build \
  -DMCVR_FFX_SRC_DIR="$(pwd)/extern/FidelityFX-SDK" \
  -DMCVR_SHADERC_INCLUDE_DIR=/path/to/shaderc/libshaderc/include \
  -DMCVR_SHADERC_LIB=/path/to/libshaderc_combined.a
ninja -C build_android
```

> 说明：关闭顶层 `MCVR_ENABLE_NRD` / `MCVR_ENABLE_FFX_UPSCALER` / `MCVR_ENABLE_XESS` 是为了跳过桌面端子工程构建；`mcvr/src/core/CMakeLists.txt` 的 `if(ANDROID)` 分支会自动启用 NRD 与 FSR 3 宏定义并静态链接你传入的 ARM64 静态库。

### 5. 打包单文件 Fabric Mod `.jar`

确认第 3 步已生成 `radiance-mod/src/main/resources/shaders/`，将 strip 后的 `mcvr/build_android/src/core/libcore.so` 放到 **`radiance-mod/src/main/resources/libcore.so`**（对应 JAR 根目录，供 `RadianceClient.java` 自动解压加载），再使用 **JDK 21** 执行 Android 目标打包：

```sh
cd radiance-mod
./gradlew build -PradianceTarget=android
```

> 说明：`radiance-mod/gradle.properties` 已默认配置 `radianceUiBackend=vulkan`（与 `-DMCVR_UI_BACKEND=VULKAN` 一致）；构建产物位于 `radiance-mod/build/libs/Radiance-0.1.6-alpha+android.3-fabric-1.21.4-arm64.jar`（Releases 页面提供对应的小写文件名分发包）。

---

## 开源协议与第三方组件 / License & Third-Party Notices

- 本移植项目新增与修改的源码受 **GNU GPL v3.0** 约束（详见 [LICENSE](./LICENSE) 与 [MODIFICATIONS.md](./MODIFICATIONS.md)）。
- **宽松开源第三方组件**：AMD FidelityFX FSR 3（`Interstellarss/FidelityFX-SDK`）、Google shaderc、VMA、GLFW、GLM、volk、stb、minizip-ng、nlohmann/json、tinyexpr、Vulkan-Headers 等各自保留原 MIT / Apache-2.0 / zlib 许可证与版权声明。
- **NVIDIA 专有 SDK 组件**：NVIDIA NRD（`Ljiong201108/NRD`）与 NVIDIA SHARC（以及仅作编译期头文件的 DLSS `nvsdk_ngx_vk.h`）均受 **`NVIDIA RTX SDKs LICENSE`** 约束（非 MIT、与 GPL-3.0 存在许可冲突；本 Git 仓库不含其源码或二进制，详见 [THIRD-PARTY-LICENSES.md](./THIRD-PARTY-LICENSES.md)）。`"This software contains source code provided by NVIDIA Corporation."`

---

## 致谢与免责声明 / Credits & Disclaimer

- 衷心感谢 **LJIONG**、**Interstellarss** 及 [Minecraft-Radiance](https://github.com/Minecraft-Radiance) 团队开源如此优秀的 Vulkan 路径追踪渲染器。
- **NOT AN OFFICIAL MINECRAFT PRODUCT.** Minecraft 及相关名称、图标与资产均为 Mojang Studios / Microsoft 的商标或知识产权。
- 本项目为非官方社区移植作品，与原版 Minecraft-Radiance 团队、NVIDIA、AMD、Qualcomm、Google 均无任何隶属、赞助或官方背书关系。
- 手机端移植过程中部分适配工作借助 AI 工具辅助完成，按原样（AS-IS）提供；仅在骁龙 8 Gen 3（Adreno 750，12GB+ RAM）实机验证通过，其他芯片与机型未实测、不作兼容保证。
