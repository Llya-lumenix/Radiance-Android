#!/usr/bin/env python3
"""
Compile all Android runtime SPIR-V shaders (.spv) and package built-in ray-tracing
shaderpacks (advanced.zip, vanilla-pt.zip) into radiance-mod/src/main/resources/shaders/.

Because mcvr/src/CMakeLists.txt skips add_subdirectory(shader) when ANDROID is set,
this script reproduces the runtime shader resource tree required by RadianceClient.java
and libcore.so using Android-compatible GLSL flags (-DANDROID_NO_FP64).

Usage:
  python3 scripts/build_android_shader_resources.py [--mcvr-dir mcvr] [--out-dir radiance-mod/src/main/resources/shaders]

Requirements:
  - glslangValidator on PATH
  - spirv-val on PATH (optional; validates all generated SPIR-V if available)
  - mcvr/extern/nrd and mcvr/extern/sharc populated (run ./scripts/fetch_extern.sh first)
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHADER_EXTENSIONS = (".vert", ".frag", ".rgen", ".rmiss", ".rchit", ".rahit", ".comp")

VULKAN12_SHADERS = {
    "world/nrd/compose.comp",
    "world/nrd/prepare.comp",
    "world/nrd/final_resolve.comp",
}

VANILLA_PT_ANDROID_EXCLUDES = {
    "sharc_resolve_ssbo.comp",
    "world/vanilla_pt_rayquery.comp",
}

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


def prepare_patched_sharc(mcvr_dir, tmp_dir):
    """Apply the same GLSL uint64_t shift casts as mcvr/cmake/PrepareSharc.cmake."""
    src_inc = os.path.join(mcvr_dir, "extern", "sharc", "include")
    if not os.path.isfile(os.path.join(src_inc, "SharcCommon.h")):
        raise RuntimeError(f"Missing SHARC headers at {src_inc}. Run ./scripts/fetch_extern.sh first.")
    dst_inc = os.path.join(tmp_dir, "extern", "sharc", "include")
    os.makedirs(dst_inc, exist_ok=True)
    shift_count = r"HASH_GRID_POSITION_BIT_NUM \* [0-3]( \+ HASH_GRID_LEVEL_BIT_NUM)?"
    for name in sorted(os.listdir(src_inc)):
        if not name.endswith(".h"):
            continue
        with open(os.path.join(src_inc, name), "r", encoding="utf-8") as f:
            text = f.read().replace("\r\n", "\n")
        if name in ("HashGridCommon.h", "SharcCommon.h"):
            text = re.sub(rf"(hashKey >>) (0|32|{shift_count})", r"\1 uint64_t(\2)", text)
            text = re.sub(rf"(<<|>>) \(({shift_count})\)", r"\1 uint64_t(\2)", text)
        with open(os.path.join(dst_inc, name), "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
    return dst_inc


def compile_glsl(src_path, out_spv, includes, defines, target_env, glslang, spirv_val):
    os.makedirs(os.path.dirname(out_spv), exist_ok=True)
    cmd = [glslang, "-V", "--target-env", target_env, "-DANDROID_NO_FP64"]
    for inc in includes:
        cmd.append(f"-I{inc}")
    cmd.extend(defines)
    cmd.extend([src_path, "-o", out_spv])
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(
            f"glslangValidator failed for {src_path} ({target_env}, {defines}):\n{res.stdout}\n{res.stderr}"
        )
    if spirv_val:
        vres = subprocess.run([spirv_val, "--target-env", target_env, out_spv], capture_output=True, text=True)
        if vres.returncode != 0:
            raise RuntimeError(f"spirv-val failed for {out_spv} ({target_env}):\n{vres.stdout}\n{vres.stderr}")


def compile_runtime_spvs(mcvr_dir, out_dir, tmp_dir, glslang, spirv_val):
    nrd_hdr = os.path.join(mcvr_dir, "extern", "nrd", "Shaders", "Include", "NRD.hlsli")
    if not os.path.isfile(nrd_hdr):
        raise RuntimeError(f"Missing NRD shaders at {nrd_hdr}. Run ./scripts/fetch_extern.sh first.")

    shader_root = os.path.join(mcvr_dir, "src", "shader")
    includes = [
        os.path.join(mcvr_dir, "src"),
        os.path.join(shader_root, "util"),
    ] + ensure_nrd_config_include(mcvr_dir, tmp_dir)

    glsl_files = []
    for root, _, files in os.walk(shader_root):
        rel_root = os.path.relpath(root, shader_root).replace("\\", "/")
        if rel_root == "world/ray_tracing/internal" or rel_root.startswith("world/ray_tracing/internal/"):
            continue
        for fname in sorted(files):
            if fname.endswith(SHADER_EXTENSIONS):
                rel_src = fname if rel_root == "." else f"{rel_root}/{fname}"
                glsl_files.append(rel_src)
    glsl_files.sort()

    compiled_count = 0
    for rel_src in glsl_files:
        stem, ext = os.path.splitext(rel_src)
        out_spv = os.path.join(out_dir, f"{stem}_{ext[1:]}.spv")
        target_env = "vulkan1.2" if rel_src in VULKAN12_SHADERS else "vulkan1.3"
        compile_glsl(
            os.path.join(shader_root, rel_src),
            out_spv,
            includes,
            [],
            target_env,
            glslang,
            spirv_val,
        )
        compiled_count += 1

    # Also compile half-rate NRD resolve variant required by NRD module
    half_rate_spv = os.path.join(out_dir, "world", "nrd", "compose_half_rate_comp.spv")
    compile_glsl(
        os.path.join(shader_root, "world", "nrd", "compose.comp"),
        half_rate_spv,
        includes,
        ["-DMCVR_NRD_HALF_RATE_RESOLVE=1"],
        "vulkan1.2",
        glslang,
        spirv_val,
    )
    compiled_count += 1
    return compiled_count


def add_dir_to_zip(zf, src_dir, zip_prefix="", excludes=None):
    excludes = excludes or set()
    added = 0
    for root, dirs, files in os.walk(src_dir):
        dirs.sort()
        for fname in sorted(files):
            full_path = os.path.join(root, fname)
            rel_path = os.path.relpath(full_path, src_dir).replace("\\", "/")
            if rel_path in excludes:
                continue
            arcname = f"{zip_prefix}{rel_path}" if zip_prefix else rel_path
            zf.write(full_path, arcname)
            added += 1
    return added


def package_builtin_shaderpacks(mcvr_dir, out_dir, tmp_dir):
    shader_root = os.path.join(mcvr_dir, "src", "shader")
    rt_internal_root = os.path.join(shader_root, "world", "ray_tracing", "internal")
    rt_util_dir = os.path.join(shader_root, "util")
    rt_common_dir = os.path.join(mcvr_dir, "src", "common")
    patched_sharc_inc = prepare_patched_sharc(mcvr_dir, tmp_dir)

    zip_dest_dir = os.path.join(out_dir, "world", "ray_tracing")
    os.makedirs(zip_dest_dir, exist_ok=True)

    counts = {}
    for pack_name in ("advanced", "vanilla-pt"):
        pack_src_dir = os.path.join(rt_internal_root, pack_name)
        configs_path = os.path.join(pack_src_dir, "configs.json")
        if not os.path.isfile(configs_path):
            raise RuntimeError(f"Built-in shader pack is missing configs.json: {configs_path}")
        with open(configs_path, "r", encoding="utf-8") as f:
            configs_text = f.read()
        excludes = VANILLA_PT_ANDROID_EXCLUDES if pack_name == "vanilla-pt" else set()
        out_zip = os.path.join(zip_dest_dir, f"{pack_name}.zip")

        total = 0
        with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_DEFLATED) as zf:
            total += add_dir_to_zip(zf, pack_src_dir, "", excludes=excludes)
            total += add_dir_to_zip(zf, rt_util_dir, "util/")
            total += add_dir_to_zip(zf, rt_common_dir, "common/")
            if '"sharc"' in configs_text:
                total += add_dir_to_zip(zf, patched_sharc_inc, "extern/sharc/include/")
        counts[pack_name] = total
    return counts


def main():
    parser = argparse.ArgumentParser(
        description="Compile Android runtime .spv shaders and package built-in ray-tracing shaderpacks."
    )
    parser.add_argument(
        "--mcvr-dir",
        default=os.path.join(REPO_ROOT, "mcvr"),
        help="Path to mcvr directory (default: <repo>/mcvr)",
    )
    parser.add_argument(
        "--out-dir",
        default=os.path.join(REPO_ROOT, "radiance-mod", "src", "main", "resources", "shaders"),
        help="Output shader resources directory (default: <repo>/radiance-mod/src/main/resources/shaders)",
    )
    args = parser.parse_args()

    mcvr_dir = os.path.abspath(args.mcvr_dir)
    out_dir = os.path.abspath(args.out_dir)

    if os.path.exists(os.path.join(out_dir, ".git")) or os.path.isfile(os.path.join(out_dir, "fabric.mod.json")):
        sys.exit(f"Error: refusing to delete output directory containing repository/resources files: {out_dir}")

    glslang = shutil.which("glslangValidator")
    if not glslang:
        sys.exit("Error: glslangValidator not found on PATH.")
    spirv_val = shutil.which("spirv-val")

    if os.path.isdir(out_dir):
        shutil.rmtree(out_dir)
    os.makedirs(out_dir, exist_ok=True)

    with tempfile.TemporaryDirectory(prefix="mcvr_android_shader_res_") as tmp_dir:
        spv_count = compile_runtime_spvs(mcvr_dir, out_dir, tmp_dir, glslang, spirv_val)
        pack_counts = package_builtin_shaderpacks(mcvr_dir, out_dir, tmp_dir)

    val_note = "validated with spirv-val" if spirv_val else "spirv-val not found; skipped SPIR-V validation"
    print(f"[ok] Compiled {spv_count} runtime .spv shaders ({val_note}) into {out_dir}")
    for pack_name, count in pack_counts.items():
        print(f"[ok] Packaged {pack_name}.zip ({count} files)")


if __name__ == "__main__":
    main()
