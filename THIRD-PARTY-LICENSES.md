# Third-Party Licenses & Attribution

## Licensing Boundary Statement

This repository (`Radiance-Android`) is an **unofficial Android ARM64 community port** derived from [Minecraft-Radiance/Radiance](https://github.com/Minecraft-Radiance/Radiance) and [Minecraft-Radiance/MCVR](https://github.com/Minecraft-Radiance/MCVR) (`0.1.6-alpha`).

- **Port Source Code & Derived Modifications (`GPL-3.0`)**: Newly added or modified Android port source files in `mcvr/`, `radiance-mod/`, and `scripts/` are governed by and released under **GNU GPL v3.0** (see root [LICENSE](./LICENSE)).
- **Permissive Open-Source Third-Party Components**: MIT, Apache-2.0, and zlib components (AMD FidelityFX-SDK, Google shaderc, VMA, volk, GLM, Vulkan-Headers, GLFW, stb, minizip-ng, nlohmann/json, tinyexpr) retain their own permissive open-source licenses and copyright notices.
- **Upstream-Inherited Proprietary SDK Notice (`NVIDIA RTX SDKs LICENSE`)**: NVIDIA `NRD` and `SHARC` (as well as compile-time `DLSS` headers) are governed by NVIDIA's proprietary **`NVIDIA RTX SDKs LICENSE`** (not MIT, and **not GPL-3.0 compatible**, as it restricts redistribution to object code incorporated in an application, prohibits reverse engineering and sublicensing, and includes non-copyleft clauses). This dependency and linking model is inherited directly from upstream `Minecraft-Radiance/MCVR` (`6719d74`). This Git repository does **not** commit or redistribute any NVIDIA SDK source files or binaries (`scripts/fetch_extern.sh` fetches them separately from upstream under NVIDIA's own terms).

---

## 1. Upstream Projects

| Project | Authors / Maintainers | Upstream Repository | License |
| :--- | :--- | :--- | :--- |
| **Radiance** (Fabric Mod) | LJIONG, Interstellarss | [https://github.com/Minecraft-Radiance/Radiance](https://github.com/Minecraft-Radiance/Radiance) | GNU GPL v3.0 |
| **MCVR** (Vulkan C++ Renderer) | Minecraft-Radiance Team | [https://github.com/Minecraft-Radiance/MCVR](https://github.com/Minecraft-Radiance/MCVR) | GNU GPL v3.0 (plus Apache-2.0 / MIT files listed in `mcvr/LICENSE.md`) |

---

## 2. Statically Linked Native Libraries (Bundled in Release `libcore.so`)

### NVIDIA Real-Time Denoisers (NRD)

- **Copyright**: Copyright (c) NVIDIA Corporation. All rights reserved.
- **Upstream Source**: [https://github.com/NVIDIA-RTX/NRD](https://github.com/NVIDIA-RTX/NRD) (built from upstream MCVR submodule fork [https://github.com/Ljiong201108/NRD](https://github.com/Ljiong201108/NRD), branch `reblur-sh`)
- **License**: **NVIDIA RTX SDKs LICENSE** (proprietary NVIDIA SDK terms, non-GPL-compatible; inherited from upstream MCVR's `extern/nrd` submodule `LICENSE.txt`).
- **Required Notice (Section 2(b))**: `"This software contains source code provided by NVIDIA Corporation."`

### AMD FidelityFX SDK (FSR 3)

- **Copyright**: `Copyright (C) 2024 Advanced Micro Devices, Inc.`
- **Upstream Source**: [https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK](https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK) (upstream MCVR submodule fork: [https://github.com/Interstellarss/FidelityFX-SDK](https://github.com/Interstellarss/FidelityFX-SDK), branch `fsr3-linux-lj`)
- **License**: MIT License
- **Required Notice**:

  > Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions: The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

### Google shaderc (`v2025.3`, `libshaderc_combined.a`)

- **Copyright**: Copyright The Shaderc Authors / Google LLC
- **Upstream Source**: [https://github.com/google/shaderc](https://github.com/google/shaderc)
- **License**: Apache License, Version 2.0 ([http://www.apache.org/licenses/LICENSE-2.0](http://www.apache.org/licenses/LICENSE-2.0))

---

## 3. Additional Upstream Submodules & Dependencies (`mcvr/.gitmodules`)

All external submodules referenced by `mcvr/.gitmodules` remain under their respective upstream licenses:

| Component | Upstream Repository | License |
| :--- | :--- | :--- |
| **NVIDIA SHARC** (Spatial Hash Radiance Cache) | [https://github.com/NVIDIA-RTX/SHARC](https://github.com/NVIDIA-RTX/SHARC) | **NVIDIA RTX SDKs LICENSE** (`License.md`; `"This software contains source code provided by NVIDIA Corporation."`) |
| **NVIDIA DLSS SDK Headers** (compile-time only) | [https://github.com/Ljiong201108/DLSS](https://github.com/Ljiong201108/DLSS) | **NVIDIA RTX SDKs LICENSE** (`LICENSE.txt`; header `nvsdk_ngx_vk.h` only — no DLSS binary linked or distributed on Android) |
| **Vulkan Memory Allocator (VMA)** | [https://github.com/GPUOpen-LibrariesAndSDKs/VulkanMemoryAllocator](https://github.com/GPUOpen-LibrariesAndSDKs/VulkanMemoryAllocator) | MIT License |
| **volk** (Vulkan meta-loader) | [https://github.com/zeux/volk](https://github.com/zeux/volk) | MIT License |
| **GLM** (OpenGL Mathematics) | [https://github.com/g-truc/glm](https://github.com/g-truc/glm) | MIT / Happy Bunny License |
| **Vulkan-Headers** | [https://github.com/KhronosGroup/Vulkan-Headers](https://github.com/KhronosGroup/Vulkan-Headers) | Apache-2.0 OR MIT |
| **GLFW** | [https://github.com/glfw/glfw](https://github.com/glfw/glfw) | zlib/libpng License |
| **stb** (`stb_image` etc.) | [https://github.com/nothings/stb](https://github.com/nothings/stb) | MIT / Public Domain |
| **minizip-ng** | [https://github.com/zlib-ng/minizip-ng](https://github.com/zlib-ng/minizip-ng) | zlib License |
| **nlohmann/json** | [https://github.com/nlohmann/json](https://github.com/nlohmann/json) | MIT License |
| **tinyexpr** | [https://github.com/Ljiong201108/tinyexpr](https://github.com/Ljiong201108/tinyexpr) | zlib License |

---

## 4. Specific Third-Party Source Files Inside `mcvr/` (Per Upstream `mcvr/LICENSE.md`)

- **Apache License 2.0**:
  - `mcvr/src/core/render/modules/world/nrd/nrd_wrapper.{hpp,cpp}` (based on [https://github.com/nvpro-samples/vk_denoise_nrd](https://github.com/nvpro-samples/vk_denoise_nrd))
  - `mcvr/src/core/render/modules/world/dlss/dlss_wrapper.{hpp,cpp}` (based on [https://github.com/nvpro-samples/vk_denoise_dlssrr](https://github.com/nvpro-samples/vk_denoise_dlssrr))
  - `mcvr/src/shader/util/random.glsl`
- **MIT License**:
  - `mcvr/src/core/render/modules/world/fsr_upscaler/fsr_setup.{hpp,cpp}` (from AMD FidelityFX-SDK)
  - `mcvr/src/shader/util/disney.glsl` (based on [https://github.com/knightcrawler25/GLSL-PathTracer](https://github.com/knightcrawler25/GLSL-PathTracer))

---

## 5. Trademark & Non-Affiliation Notice

- **NOT AN OFFICIAL MINECRAFT PRODUCT.** Minecraft and related names, logos, and assets are trademarks and/or intellectual property of Mojang Studios and/or Microsoft.
- This project is an **unofficial community port** and is **not affiliated with, sponsored by, or endorsed by** the official Minecraft-Radiance team, NVIDIA Corporation, Advanced Micro Devices (AMD), Qualcomm Incorporated, or Google LLC. All trademarks belong to their respective owners.
- No proprietary NVIDIA DLSS or Intel XeSS binary libraries are distributed in this repository or its Release JAR.
