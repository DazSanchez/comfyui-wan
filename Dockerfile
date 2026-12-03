# syntax=docker/dockerfile:1
# ============================================================================
# comfyui-wan template image, built FROM the shared base
# (hearmeman/comfyui-base, comfyui-runtime/base/Dockerfile).
#
# The base owns: python 3.12 + /opt/venv (on PATH), the pinned torch trio +
# /torch-constraint.txt applied via ENV PIP_CONSTRAINT, pip tooling, pyyaml/
# gdown/triton/jupyterlab, huggingface_hub + hf_xet, opencv-python, ComfyUI
# pinned at the approved ComfyUI v0.42.1 release SHA (63be2f9b) with /comfyui-approved-ref, ComfyUI-Manager,
# both SageAttention wheels under /opt/sage/, the CivitAI downloader, and
# ENV ORT_INDEX_ARGS (the per-CUDA-variant onnxruntime index nuance).
#
# This layer adds ONLY the wan node set, the onnxruntime-gpu reassert, and
# the entrypoint. BASE_IMAGE is passed by CI from pins.json's "base_image";
# the default below mirrors that pin so a plain build stays coherent.
# cu130 only: the cu128 default and the -cuda13 sibling variant are gone
# (spec M-A), so the four CUDA override ARGs the old Dockerfile carried are
# gone with them.
# ============================================================================
ARG BASE_IMAGE=hearmeman/comfyui-base:cu130-comfy0.42.1-63be2f9b-torch2.11.0
FROM ${BASE_IMAGE}

# PyOpenGL, a ComfyUI_Fill-Nodes requirement, loads libOpenGL.so.0 when the
# pack imports. The base image ships libgl1 and libglx-mesa0 but not
# libopengl0, so every boot printed "Failed to load library
# ('libOpenGL.so.0')". Fill-Nodes swallows that and keeps working, but the
# pack's OpenGL-backed nodes would not. libopengl0 is the missing runtime
# library, and it is the only one: freeglut3 does not exist in this base's
# Ubuntu 24.04 repos (only the freeglut3-dev transitional package, whose own
# install script Fill-Nodes ships is written for older Ubuntu and names
# libgl1-mesa-glx, a package noble dropped).
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    apt-get update && \
    apt-get install -y --no-install-recommends libopengl0 && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

# The wan node set, culled 2026-08-13 to the packs the shipped workflows
# actually resolve nodes from, plus the Tier 1 packs kept on every template
# (rgthree-comfy for its UI layer). Removed from the old 30-pack loop, each
# verified unused by every workflow including subgraph definitions (spec
# grounding section 7): UltimateSDUpscale, Comfyroll, comfy-plasma,
# mikey_nodes, Florence2, LatentSyncWrapper, TeaCache, Detail-Daemon,
# cg-image-picker.
#
# PERSONAL BUILD (hsanchez/wan22-i2v branch, 2026-12-02): the node set is
# culled again, down to the packs the shipped workflows
# (workflows/Wan 2.2/Video Generation/E.json and the stock
# Wan2.2_I2V.json it replaced) resolve nodes from:
#
#   ComfyUI-KJNodes            PathchSageAttentionKJ
#   rgthree-comfy              Power Lora Loader (rgthree), GetNode, SetNode
#   ComfyUI-VideoHelperSuite   VHS_VideoCombine
#   ComfyUI-Frame-Interpolation  FrameInterpolate, FrameInterpolationModelLoader
#   ComfyUI-GGUF               UnetLoaderGGUF
#   ComfyUI-PainterLongVideo   PainterLongVideo
#   ComfyUI-PainterI2Vadvanced  PainterI2VAdvanced
#   ComfyUI_Fill-Nodes         FL_RIFE
#   comfyui-find-perfect-resolution  FindPerfectResolution
#
# The last five were added for E.json, the NSFW Wan 2.2 GGUF workflow this
# template now ships. Without them E.json loads with red nodes: the GGUF
# unet loader, the two painter nodes, the RIFE interpolator and the
# perfect-resolution helper have no pack behind them.
#
# Everything else the Wan 2.2 folder needed is core ComfyUI, which the base
# image already owns (UNETLoader, KSamplerAdvanced, ModelSamplingSD3,
# LoraLoaderModelOnly, VAELoader/VAEDecode, CLIPLoader, CLIPTextEncode,
# ConditioningZeroOut, ModelPassThrough, WanImageToVideo, LoadImage). The 20
# dropped packs belonged to the Wan 2.1 / Wan Animate / SCAIL-2 workflows this
# branch never installs.
#
# EVERY pack is baked here. template.json's custom_nodes.repos is empty and
# the runtime's clone loop is a no-op for wan, so a boot performs no network
# fetch for nodes at all. The tradeoff that buys: no upstream fix reaches a
# pod without a rebuild and a new vN tag, and in exchange a boot cannot lose a
# node pack to GitHub being unreachable.
#
# Nothing is pinned. KJNodes used to be held at 204f6d5 (2026-01-05) by the
# runtime clone loop; the pin was removed on 2026-08-14, so the image takes
# whatever kijai's main resolves to at build time.
#
# The ADD below is what makes "latest" true on more than the first build. CI
# runs with docker_layer_caching and --cache-from and never --no-cache
# (.circleci/config.yml:10,136), so an unchanged RUN line serves its cached
# layer forever and a rebuild would silently reship the KJNodes commit the
# FIRST build happened to resolve. The ADD re-reads the GitHub API every
# build, so the layer invalidates whenever kijai's main moves. All clones
# live in the one RUN below, so that invalidation
# re-resolves every pack, not only KJNodes. That is the intended shape here:
# with the boot-time clone loop gone, a rebuild is now the only way any pack
# moves at all.
#
# The ADD list is one line per pack, for the same reason: any single pack
# moving on its main branch has to invalidate the layer that clones it.
# PIP_CONSTRAINT (base-owned) applies to every requirements install below.
ADD https://api.github.com/repos/kijai/ComfyUI-KJNodes/git/refs/heads/main /pack-refs/ComfyUI-KJNodes.json
ADD https://api.github.com/repos/rgthree/rgthree-comfy/git/refs/heads/main /pack-refs/rgthree-comfy.json
ADD https://api.github.com/repos/Kosinkadink/ComfyUI-VideoHelperSuite/git/refs/heads/main /pack-refs/ComfyUI-VideoHelperSuite.json
ADD https://api.github.com/repos/Fannovel16/ComfyUI-Frame-Interpolation/git/refs/heads/main /pack-refs/ComfyUI-Frame-Interpolation.json
ADD https://api.github.com/repos/city96/ComfyUI-GGUF/git/refs/heads/main /pack-refs/ComfyUI-GGUF.json
ADD https://api.github.com/repos/princepainter/ComfyUI-PainterLongVideo/git/refs/heads/main /pack-refs/ComfyUI-PainterLongVideo.json
ADD https://api.github.com/repos/princepainter/ComfyUI-PainterI2Vadvanced/git/refs/heads/main /pack-refs/ComfyUI-PainterI2Vadvanced.json
ADD https://api.github.com/repos/filliptm/ComfyUI_Fill-Nodes/git/refs/heads/main /pack-refs/ComfyUI_Fill-Nodes.json
ADD https://api.github.com/repos/ashtar1984/comfyui-find-perfect-resolution/git/refs/heads/main /pack-refs/comfyui-find-perfect-resolution.json
RUN for repo in \
    https://github.com/kijai/ComfyUI-KJNodes.git \
    https://github.com/rgthree/rgthree-comfy.git \
    https://github.com/Kosinkadink/ComfyUI-VideoHelperSuite.git \
    https://github.com/Fannovel16/ComfyUI-Frame-Interpolation.git \
    https://github.com/city96/ComfyUI-GGUF.git \
    https://github.com/princepainter/ComfyUI-PainterLongVideo.git \
    https://github.com/princepainter/ComfyUI-PainterI2Vadvanced.git \
    https://github.com/filliptm/ComfyUI_Fill-Nodes.git \
    https://github.com/ashtar1984/comfyui-find-perfect-resolution.git; \
    do \
        cd /ComfyUI/custom_nodes; \
        repo_dir=$(basename "$repo" .git); \
        git clone "$repo"; \
        if [ -f "/ComfyUI/custom_nodes/$repo_dir/requirements.txt" ]; then \
            pip install -r "/ComfyUI/custom_nodes/$repo_dir/requirements.txt"; \
        fi; \
        if [ -f "/ComfyUI/custom_nodes/$repo_dir/install.py" ]; then \
            python "/ComfyUI/custom_nodes/$repo_dir/install.py"; \
        fi; \
    done

# CuPy for the Frame-Interpolation pack. Its config.yaml pins
# ops_backend: "cupy", so the pack's __init__ imports vfi_models.ops ->
# cupy_ops -> "import cupy" AT IMPORT TIME. Without cupy the WHOLE pack
# fails to load, and the shipped Wan 2.2 I2V workflow's FrameInterpolate and
# FrameInterpolationModelLoader nodes go red.
#
# The pack's own install.py cannot supply it on a cu130 base: cupy-wheel's
# CUDA autodetection only knows up to CUDA 12, so it aborts with
# "AutoDetectionFailed: Unable to detect NVIDIA CUDA or AMD ROCm
# installation" and installs nothing. cupy-cuda13x is the CUDA 13 line, so
# install it explicitly.
#
# This sits BEFORE the onnxruntime-gpu reassert on purpose. The base's
# invariant is that no pip install runs after that reassert (a later
# requirements file can pull plain onnxruntime and shadow the GPU build).
# cupy-cuda13x does not depend on onnxruntime, so it cannot break that.
RUN --mount=type=cache,target=/root/.cache/pip \
    pip install cupy-cuda13x

# Force GPU onnxruntime. A node requirements file can pull in plain
# `onnxruntime` (CPU), which shadows the GPU install because both provide the
# same `onnxruntime` module and last install wins. This reassert therefore
# comes AFTER the clone loop, and no later RUN may pip install anything
# (comfyui-runtime base Dockerfile, onnxruntime ordering trap). ORT_INDEX_ARGS
# is base-owned data: the Azure onnxruntime-cuda-12 index on cu128, empty on
# cu130 where PyPI's onnxruntime-gpu links CUDA 13.
RUN --mount=type=cache,target=/root/.cache/pip \
    pip uninstall -y onnxruntime onnxruntime-gpu 2>/dev/null || true; \
    pip install onnxruntime-gpu $ORT_INDEX_ARGS

# Build-time gate: the shipped image must expose the CUDA provider. Provider
# enumeration is import-only and works with no GPU present, so this fails the
# CI build, not a customer pod. CI greps this Dockerfile for the
# CUDAExecutionProvider assertion and for the no-pip-install-after-it rule.
RUN python3 -c "import onnxruntime; p = onnxruntime.get_available_providers(); assert 'CUDAExecutionProvider' in p, p; print('onnxruntime providers OK:', p)"

COPY src/start_script.sh /start_script.sh
RUN chmod +x /start_script.sh

CMD ["/start_script.sh"]
