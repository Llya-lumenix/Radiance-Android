# Radiance (Android ARM64 Port)

> **非官方社区移植版 / Unofficial Community Android Port**  
> 本项目基于开源项目 [Minecraft-Radiance/Radiance](https://github.com/Minecraft-Radiance/Radiance) 与 [Minecraft-Radiance/MCVR](https://github.com/Minecraft-Radiance/MCVR)（0.1.6-alpha）移植至 Android ARM64。  
> **手机端问题请在[本仓库 Issues](https://github.com/Llya-lumenix/Radiance-Android/issues)提交，请勿向原版作者反馈手机端移植问题。**

- **原作者 / Upstream Authors**: LJIONG, Interstellarss ([Minecraft-Radiance](https://github.com/Minecraft-Radiance))
- **安卓移植 / Android Port**: **Llya**（B站：`海淀通史展` ｜ 抖音：`小孙大王`）
- **开源协议 / License**: GNU GPL v3.0（详见 [LICENSE](./LICENSE)、[THIRD-PARTY-LICENSES.md](./THIRD-PARTY-LICENSES.md) 与 [MODIFICATIONS.md](./MODIFICATIONS.md)）

---

## 简介 / Overview

将 Radiance 0.1.6-alpha 的纯 Vulkan 路径追踪渲染器（MCVR）完整移植到 Android ARM64：

- **真·硬件光追（`VK_KHR_ray_query`）**：针对移动端 Vulkan 驱动普遍缺失 `VK_KHR_ray_tracing_pipeline` 的限制，使用计算着色器 + `VK_KHR_ray_query` 重写硬件光线追踪路径，直接调用移动端 GPU 硬件光追核心与标准 BLAS/TLAS 加速结构。
- **单 JAR 开箱即用**：将 ARM64 版的官方 **NVIDIA NRD 降噪**、**AMD FidelityFX FSR 3 超分** 与 **Google shaderc** 全部静态编译进 `libcore.so` 并打入单个 Fabric Mod `.jar`，无需额外安装插件 APK。
- **移动端驱动适配**：移除桌面端 `Float64` / DLSS 等手机不支持的扩展与指令，保留 SHARC 全局光照缓存、ReSTIR 直接光、体积雾与 PBR 材质管线。

---

## 硬件与环境要求 / Requirements

| 项目 | 要求 / 说明 |
| --- | --- |
| **Minecraft 版本** | Java Edition **1.21.4**（Fabric Loader `>= 0.16.9` + Fabric API） |
| **硬件硬性要求** | 必须支持 **Vulkan 1.3**、**`VK_KHR_ray_query`** 与 **`VK_KHR_acceleration_structure`**（无硬件光追核心的旧处理器无法运行） |
| **内存建议** | **12 GB RAM 及以上**（路径追踪 + 降噪 + JVM 峰值内存占用较高，8 GB 机型极易因系统 OOM 闪退） |
| **实测通过设备** | Samsung Galaxy S24 Ultra（骁龙 8 Gen 3 / Adreno 750，Android 16，ZalithLauncher v2） |
| **未实测芯片说明** | 骁龙 8 Gen 2 / 8 Elite、天玑 9200 / 9300 / 9400 等具备硬光追的芯片理论上可行，但**作者无对应真机，未做实测，不保证兼容**；欢迎开发者直接拉取本仓库源码自行适配或借助 AI 根据 `latest_game.log` 修复驱动差异。 |

---

## 安装方法 / Installation

1. 在支持原生 Vulkan 的安卓 MC 启动器（如 ZalithLauncher v2）中安装 **Minecraft 1.21.4 + Fabric** 与对应版本的 **Fabric API**。
2. 前往本仓库 [Releases](https://github.com/Llya-lumenix/Radiance-Android/releases) 下载 `radiance-0.1.6-alpha+android.1-fabric-1.21.4-arm64.jar`。
3. 将 `.jar` 放入游戏的 `mods` 文件夹即可启动（无需额外安装插件 APK；如使用移动端 OpenGL 转译渲染器，无需在渲染器内开启额外 FSR 选项）。
4. 首次进图或切换光影质量选项时，内置 `shaderc` 会现场编译 SPIR-V 并缓存，短暂卡顿属于正常现象。

---

## 仓库结构 / Repository Structure

- `mcvr/`：基于 MCVR 0.1.6 移植的 C++/Vulkan 渲染器源码、RayQuery 着色器与参数化 Android NDK 构建配置（`android_ndk.cmake`）。
- `radiance-mod/`：基于 Radiance 0.1.6 调整的 Fabric 1.21.4 Java 模组源码（包含 Android 原生库自动加载与回退逻辑）。

---

## 从源码编译 / Building from Source

需预先准备 Android NDK（推荐 r26d+）、CMake、Ninja、glslangValidator，以及为 Android `arm64-v8a` 编译好的静态库：
- `libNRD.a`（NVIDIA NRD）
- AMD FidelityFX FSR 3 ARM64 构建产物
- `libshaderc_combined.a`（Google shaderc）

```bash
cd mcvr
cmake -B build_android -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE=android_ndk.cmake \
  -DANDROID_NDK_HOME=/path/to/android-ndk \
  -DANDROID_API_LEVEL=29 \
  -DCMAKE_BUILD_TYPE=Release \
  -DMCVR_NRD_LIB=/path/to/libNRD.a \
  -DMCVR_FFX_BUILD_DIR=/path/to/ffx_arm64_build \
  -DMCVR_FFX_SRC_DIR=/path/to/ffx_src \
  -DMCVR_SHADERC_INCLUDE_DIR=/path/to/shaderc/libshaderc/include \
  -DMCVR_SHADERC_LIB=/path/to/libshaderc_combined.a
ninja -C build_android
```

将编译并 strip 后的 `build_android/src/core/libcore.so` 与编译后的着色器放入 `radiance-mod` 对应资源路径打包即可。

---

## 开源协议与第三方组件 / License & Third-Party Notices

- 本移植项目及组合分发产物整体受 **GNU GPL v3.0** 约束（详见 [LICENSE](./LICENSE) 与 [MODIFICATIONS.md](./MODIFICATIONS.md)）。
- **兼容 ≠ 变成 GPL**：静态链接或引用的第三方开源组件（NVIDIA NRD、AMD FidelityFX FSR 3、Google shaderc、VMA、SHARC、GLFW、GLM、volk、stb、minizip-ng、nlohmann/json、tinyexpr、nvpro-samples、Disney BSDF 等）各自保留原许可证与版权声明，源码均可在各自官方上游仓库获取（详见 [THIRD-PARTY-LICENSES.md](./THIRD-PARTY-LICENSES.md)）。

---

## 致谢与免责声明 / Credits & Disclaimer

- 衷心感谢 **LJIONG**、**Interstellarss** 及 [Minecraft-Radiance](https://github.com/Minecraft-Radiance) 团队开源如此优秀的 Vulkan 路径追踪渲染器。
- **NOT AN OFFICIAL MINECRAFT PRODUCT.** Minecraft 及相关名称、图标与资产均为 Mojang Studios / Microsoft 的商标或知识产权。
- 本项目为非官方社区移植作品，与原版 Minecraft-Radiance 团队、NVIDIA、AMD、Qualcomm、Google 均无任何隶属、赞助或官方背书关系。
- 手机端移植过程中部分适配工作借助 AI 工具辅助完成，按原样（AS-IS）提供；仅在骁龙 8 Gen 3（Adreno 750，12GB+ RAM）实机验证通过，其他芯片与机型未实测、不作兼容保证。
