#!/usr/bin/env python3
"""
Regenerate the three embedded Android shader headers in mcvr/ from GLSL source:
  1. mcvr/src/core/vulkan/android_spv_overrides.hpp
  2. mcvr/src/core/render/modules/world/main_render/vanilla_pt_rayquery_spv.hpp
  3. mcvr/src/core/render/modules/world/main_render/advanced_rq_overrides.hpp

Why these headers exist:
  Android mobile GPUs (e.g. Adreno 750) lack `shaderFloat64` and desktop
  `VK_KHR_ray_tracing_pipeline`. All Android SPIR-V binaries are compiled from
  the GLSL sources in `mcvr/src/shader/` with `-DANDROID_NO_FP64` so no
  `OpCapability Float64` is emitted and `WorldUBO` matches C++ `glm::vec4` layout.

Usage:
  python3 scripts/regen_android_shaders.py [--mcvr-dir mcvr] [--check-only]

Requirements:
  - glslangValidator on PATH
  - spirv-val on PATH (optional; validates all generated SPIR-V if available)
  - mcvr/extern/nrd and mcvr/extern/sharc populated (run ./scripts/fetch_extern.sh first)
"""

import argparse
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile

# (suffix, rel_glsl_path, vulkan_target_env, extra_defines)
ANDROID_SPV_OVERRIDES = [
    ("world/nrd/compose_comp.spv", "world/nrd/compose.comp", "vulkan1.2", []),
    ("world/nrd/compose_half_rate_comp.spv", "world/nrd/compose.comp", "vulkan1.2", ["-DMCVR_NRD_HALF_RATE_RESOLVE=1"]),
    ("world/nrd/prepare_comp.spv", "world/nrd/prepare.comp", "vulkan1.2", []),
    ("world/post_render/world_post_frag.spv", "world/post_render/world_post.frag", "vulkan1.3", []),
    ("world/post_render/world_post_star_frag.spv", "world/post_render/world_post_star.frag", "vulkan1.3", []),
    ("world/post_render/world_post_star_vert.spv", "world/post_render/world_post_star.vert", "vulkan1.3", []),
    ("world/post_render/world_post_text_frag.spv", "world/post_render/world_post_text.frag", "vulkan1.3", []),
    ("world/post_render/world_post_text_vert.spv", "world/post_render/world_post_text.vert", "vulkan1.3", []),
    ("world/post_render/world_post_vert.spv", "world/post_render/world_post.vert", "vulkan1.3", []),
    ("world/ray_tracing/chunk_render_state_comp.spv", "world/ray_tracing/chunk_render_state.comp", "vulkan1.3", []),
    ("world/ray_tracing/world_prepare/primary_surface_indirect_comp.spv", "world/ray_tracing/world_prepare/primary_surface_indirect.comp", "vulkan1.3", []),
    ("world/ray_tracing/world_prepare/primary_surface_visibility_comp.spv", "world/ray_tracing/world_prepare/primary_surface_visibility.comp", "vulkan1.3", []),
    ("world/svgf/direct_reproject_comp.spv", "world/svgf/direct_reproject.comp", "vulkan1.3", []),
    ("world/svgf/gi_combine_comp.spv", "world/svgf/gi_combine.comp", "vulkan1.3", []),
    ("world/svgf/gi_reproject_comp.spv", "world/svgf/gi_reproject.comp", "vulkan1.3", []),
    ("world/svgf/gi_temporal_comp.spv", "world/svgf/gi_temporal.comp", "vulkan1.3", []),
    ("world/svgf/spec_reproject_comp.spv", "world/svgf/spec_reproject.comp", "vulkan1.3", []),
    ("world/upscaler/fsr_reactive_mask_comp.spv", "world/upscaler/fsr_reactive_mask.comp", "vulkan1.3", []),
    ("world/nrd/final_resolve_comp.spv", "world/nrd/final_resolve.comp", "vulkan1.2", []),
]

ADVANCED_RQ_FILES = [
    "adv_rayquery_shim.glsl",
    "lighting/cache/sharc.glsl",
    "lighting/restir/neighborhoods.comp",
    "output/pixel.glsl",
    "scene/materials/any_hit.glsl",
    "util/vista.glsl",
]


def compile_glsl(src_path, out_spv, includes, defines, target_env, glslang, spirv_val):
    cmd = [glslang, "-V", "--target-env", target_env, "-DANDROID_NO_FP64"]
    for inc in includes:
        cmd.append(f"-I{inc}")
    cmd.extend(defines)
    cmd.extend([src_path, "-o", out_spv])
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"glslangValidator failed for {src_path} ({target_env}, {defines}):\n{res.stdout}\n{res.stderr}")
    if spirv_val:
        vres = subprocess.run([spirv_val, "--target-env", target_env, out_spv], capture_output=True, text=True)
        if vres.returncode != 0:
            raise RuntimeError(f"spirv-val failed for {out_spv} ({target_env}):\n{vres.stdout}\n{vres.stderr}")
    data = open(out_spv, "rb").read()
    assert len(data) % 4 == 0, f"Invalid SPIR-V byte length: {len(data)}"
    return struct.unpack(f"<{len(data) // 4}I", data)


def format_u32_array(words, per_line=12):
    lines = []
    for i in range(0, len(words), per_line):
        chunk = ", ".join(f"0x{w:08x}u" for w in words[i : i + per_line])
        lines.append(f"    {chunk},")
    return "\n".join(lines)


def format_u8_array(raw_bytes, per_line=16, suffix="u"):
    lines = []
    for i in range(0, len(raw_bytes), per_line):
        chunk = ", ".join(f"0x{b:02x}{suffix}" for b in raw_bytes[i : i + per_line])
        lines.append(f"    {chunk},")
    return "\n".join(lines)


DEFAULT_NRD_CONFIG_HLSLI = """// Auto-generated fallback matching MCVR CMakeLists.txt NRD settings.
#define NRD_NORMAL_ENCODING 2
#define NRD_ROUGHNESS_ENCODING 1
#define NRD_SUPPORTS_VIEWPORT_OFFSET 0
#define NRD_SUPPORTS_CHECKERBOARD 1
#define NRD_SUPPORTS_HISTORY_CONFIDENCE 1
#define NRD_SUPPORTS_DISOCCLUSION_THRESHOLD_MIX 1
#define NRD_SUPPORTS_BASECOLOR_METALNESS 1
#define NRD_SUPPORTS_ANTIFIREFLY 1
#define REBLUR_PERFORMANCE_MODE 1
"""


def ensure_nrd_config_include(mcvr_dir, tmp_dir):
    """Provide NRDConfig.hlsli via a temp include dir when NRD CMake hasn't been run yet."""
    existing = os.path.join(mcvr_dir, "extern", "nrd", "Shaders", "Include", "NRDConfig.hlsli")
    if os.path.isfile(existing):
        return []
    nrd_cfg_dir = os.path.join(tmp_dir, "nrd_config")
    os.makedirs(nrd_cfg_dir, exist_ok=True)
    with open(os.path.join(nrd_cfg_dir, "NRDConfig.hlsli"), "w", encoding="utf-8", newline="\n") as f:
        f.write(DEFAULT_NRD_CONFIG_HLSLI)
    return [nrd_cfg_dir]


def generate_android_spv_overrides(mcvr_dir, tmp_dir, glslang, spirv_val):
    shader_root = os.path.join(mcvr_dir, "src", "shader")
    includes = [
        os.path.join(mcvr_dir, "src"),
        os.path.join(shader_root, "util"),
    ] + ensure_nrd_config_include(mcvr_dir, tmp_dir)
    out = [
        "#pragma once",
        "#include <cstddef>",
        "#include <cstdint>",
        "#include <string_view>",
        "",
        "namespace mcvr_android_spv {",
        "",
    ]
    table_entries = []
    for idx, (suffix, rel_src, target_env, defines) in enumerate(ANDROID_SPV_OVERRIDES):
        src_path = os.path.join(shader_root, rel_src)
        spv_path = os.path.join(tmp_dir, f"override_{idx}.spv")
        words = compile_glsl(src_path, spv_path, includes, defines, target_env, glslang, spirv_val)
        out.append(f"static const uint32_t kSpv_{idx}[{len(words)}] = {{")
        out.append(format_u32_array(words, per_line=12))
        out.append("};")
        out.append("")
        table_entries.append((suffix, idx, len(words)))

    out.append("struct SpvOverride { const char* suffix; const uint32_t* words; size_t wordCount; };")
    out.append("")
    out.append(f"static const SpvOverride kOverrides[{len(table_entries)}] = {{")
    for suffix, idx, count in table_entries:
        out.append(f'    {{"{suffix}", kSpv_{idx}, {count}u}},')
    out.append("};")
    out.append("")
    out.append("inline const SpvOverride* findOverride(std::string_view path) {")
    out.append("    for (const auto& entry : kOverrides) {")
    out.append("        std::string_view suffix(entry.suffix);")
    out.append("        if (path.size() >= suffix.size() &&")
    out.append("            path.substr(path.size() - suffix.size()) == suffix) {")
    out.append("            return &entry;")
    out.append("        }")
    out.append("    }")
    out.append("    return nullptr;")
    out.append("}")
    out.append("")
    out.append("} // namespace mcvr_android_spv")
    out.append("")
    return "\n".join(out)


def prepare_patched_sharc(mcvr_dir, tmp_dir):
    """Apply the same GLSL uint64_t shift casts as mcvr/cmake/PrepareSharc.cmake."""
    src_inc = os.path.join(mcvr_dir, "extern", "sharc", "include")
    if not os.path.isfile(os.path.join(src_inc, "SharcCommon.h")):
        raise RuntimeError(f"Missing SHARC headers at {src_inc}. Run ./scripts/fetch_extern.sh first.")
    dst_inc = os.path.join(tmp_dir, "extern", "sharc", "include")
    os.makedirs(dst_inc, exist_ok=True)
    shift_count = r"HASH_GRID_POSITION_BIT_NUM \* [0-3]( \+ HASH_GRID_LEVEL_BIT_NUM)?"
    for name in os.listdir(src_inc):
        if not name.endswith(".h"):
            continue
        text = open(os.path.join(src_inc, name), "r", encoding="utf-8").read().replace("\r\n", "\n")
        if name in ("HashGridCommon.h", "SharcCommon.h"):
            text = re.sub(rf"(hashKey >>) (0|32|{shift_count})", r"\1 uint64_t(\2)", text)
            text = re.sub(rf"(<<|>>) \(({shift_count})\)", r"\1 uint64_t(\2)", text)
        open(os.path.join(dst_inc, name), "w", encoding="utf-8", newline="\n").write(text)
    return dst_inc


def generate_vanilla_pt_rayquery(mcvr_dir, tmp_dir, glslang, spirv_val):
    shader_root = os.path.join(mcvr_dir, "src", "shader")
    vpt_dir = os.path.join(shader_root, "world", "ray_tracing", "internal", "vanilla-pt")
    vpt_comp = os.path.join(vpt_dir, "world", "vanilla_pt_rayquery.comp")
    sharc_resolve_ssbo_comp = os.path.join(vpt_dir, "sharc_resolve_ssbo.comp")
    patched_sharc_inc = prepare_patched_sharc(mcvr_dir, tmp_dir)
    includes = [
        tmp_dir,
        patched_sharc_inc,
        os.path.join(mcvr_dir, "src"),
        shader_root,
        os.path.join(shader_root, "util"),
        vpt_dir,
    ]
    variants = [
        ("kVanillaPtRayQuerySpv", vpt_comp, []),
        ("kVanillaPtRayQuerySharcQuerySpv", vpt_comp, ["-DUSE_SHARC=1", "-DSHARC_QUERY=1"]),
        ("kVanillaPtRayQuerySharcUpdate64Spv", vpt_comp, ["-DUSE_SHARC=1", "-DSHARC_UPDATE=1", "-DSHARC_ENABLE_64_BIT_ATOMICS=1"]),
        ("kVanillaPtRayQuerySharcUpdate32Spv", vpt_comp, ["-DUSE_SHARC=1", "-DSHARC_UPDATE=1", "-DSHARC_ENABLE_64_BIT_ATOMICS=0"]),
        ("kVanillaPtSharcResolveSpv", sharc_resolve_ssbo_comp, ["-DUSE_SHARC=1"]),
    ]
    out = [
        "#pragma once",
        "#include <cstddef>",
        "#include <cstdint>",
        "",
        "namespace mcvr_rayquery {",
        "",
    ]
    for name, src, defines in variants:
        spv_path = os.path.join(tmp_dir, f"{name}.spv")
        words = compile_glsl(src, spv_path, includes, defines, "vulkan1.2", glslang, spirv_val)
        out.append(f"inline constexpr uint32_t {name}[] = {{")
        out.append(format_u32_array(words, per_line=8))
        out.append("};")
        out.append(f"inline constexpr size_t {name}Count = {len(words)};")

    raw_glsl = open(vpt_comp, "rb").read()
    out.append("inline constexpr unsigned char kVanillaPtRayQueryGlslBytes[] = {")
    out.append(format_u8_array(raw_glsl, per_line=16, suffix=""))
    out.append("};")
    out.append(f"inline constexpr size_t kVanillaPtRayQueryGlslSize = {len(raw_glsl)};")
    out.append("")
    out.append("} // namespace mcvr_rayquery")
    out.append("")
    return "\n".join(out)


def generate_advanced_rq_overrides(mcvr_dir):
    base = os.path.join(mcvr_dir, "src", "shader", "world", "ray_tracing", "internal", "advanced_rq_override")
    out = [
        "#pragma once",
        "#include <cstddef>",
        "#include <cstdint>",
        "",
        "namespace mcvr_advanced_rq {",
        "",
        "struct OverrideFile {",
        "    const char *relativePath;",
        "    const uint8_t *bytes;",
        "    size_t size;",
        "};",
        "",
    ]
    entries = []
    for idx, rel in enumerate(ADVANCED_RQ_FILES):
        raw = open(os.path.join(base, rel), "rb").read()
        out.append(f"inline constexpr uint8_t kFileData_{idx}[] = {{")
        out.append(format_u8_array(raw, per_line=24, suffix="u"))
        out.append("};")
        out.append("")
        entries.append((rel, idx, len(raw)))

    out.append("inline constexpr OverrideFile kOverrideFiles[] = {")
    for rel, idx, size in entries:
        out.append(f'    {{"{rel}", kFileData_{idx}, {size}u}},')
    out.append("};")
    out.append("")
    out.append("} // namespace mcvr_advanced_rq")
    out.append("")
    return "\n".join(out)


def main():
    parser = argparse.ArgumentParser(description="Regenerate embedded Android shader headers from GLSL sources.")
    parser.add_argument("--mcvr-dir", default="mcvr", help="Path to mcvr directory (default: ./mcvr)")
    parser.add_argument("--check-only", action="store_true", help="Compile and validate without overwriting headers")
    parser.add_argument("--verify-match", action="store_true", help="Verify generated output matches existing headers byte-for-byte")
    args = parser.parse_args()

    mcvr_dir = os.path.abspath(args.mcvr_dir)
    glslang = shutil.which("glslangValidator")
    if not glslang:
        sys.exit("Error: glslangValidator not found on PATH.")
    spirv_val = shutil.which("spirv-val")

    with tempfile.TemporaryDirectory(prefix="mcvr_shader_regen_") as tmp_dir:
        print("[1/3] Compiling 19 shaders for android_spv_overrides.hpp ...")
        h1 = generate_android_spv_overrides(mcvr_dir, tmp_dir, glslang, spirv_val)
        print("[2/3] Compiling 5 RayQuery/SHARC variants for vanilla_pt_rayquery_spv.hpp ...")
        h2 = generate_vanilla_pt_rayquery(mcvr_dir, tmp_dir, glslang, spirv_val)
        print("[3/3] Packing 6 GLSL overrides for advanced_rq_overrides.hpp ...")
        h3 = generate_advanced_rq_overrides(mcvr_dir)

    targets = [
        (os.path.join(mcvr_dir, "src", "core", "vulkan", "android_spv_overrides.hpp"), h1),
        (os.path.join(mcvr_dir, "src", "core", "render", "modules", "world", "main_render", "vanilla_pt_rayquery_spv.hpp"), h2),
        (os.path.join(mcvr_dir, "src", "core", "render", "modules", "world", "main_render", "advanced_rq_overrides.hpp"), h3),
    ]
    mismatches = 0
    for path, content in targets:
        rel = os.path.relpath(path, mcvr_dir)
        if args.verify_match:
            existing = open(path, "r", encoding="utf-8").read()
            if existing == content:
                print(f"[EXACT MATCH] {rel} ({len(content)} chars)")
            else:
                mismatches += 1
                print(f"[DIFF] {rel}: existing={len(existing)} chars vs generated={len(content)} chars")
        elif args.check_only:
            print(f"[ok] {rel} ({len(content)} chars, check-only)")
        else:
            with open(path, "w", encoding="utf-8", newline="\n") as f:
                f.write(content)
            print(f"[wrote] {rel} ({len(content)} chars)")
    if mismatches:
        sys.exit(1)


if __name__ == "__main__":
    main()
