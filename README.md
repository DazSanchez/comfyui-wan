# Wan 2.2 I2V video generation, ComfyUI on RunPod (personal build)

Created by HearmemanAI. Something not working, or a question about a workflow? Ask in
help-and-support on [my Discord](https://discord.gg/ZVWVhT43GW). That is the only place I do
support, and it is also where new releases are announced.

## Personal build

This fork (`DazSanchez/comfyui-wan`, branch `hsanchez/wan22-i2v`) is cut down to one job:
**Wan 2.2 image to video**, on the NSFW-enhanced GGUF weights. The Runpod template "Wan 2.2 I2V
(personal)" already ships with `download_wan22=true`, so there is nothing to set before you deploy.

What changed against the upstream template:

- **One workflow** is installed: `Wan 2.2/Video Generation/E.json`, the sequential-extension Wan 2.2
  I2V graph built around the NSFW-enhanced GGUF weights. The Wan 2.1, Wan Animate, SCAIL-2 and Wan
  2.2 stock text-to-video workflows are not copied to the pod, and their flags are gone.
- **38.6 GB of models** download on the first boot (9 files) instead of 126.9 GB (19 files). The
  diffusion models are the NSFW Q8 GGUF high/low pair from
  [CivitAI 2053259](https://civitai.com/models/2053259) (mirrored on Hugging Face under the exact
  filenames the workflow uses), and the text encoder is `nsfw_wan_umt5-xxl_fp8_scaled.safetensors`.
- **Nine node packs** are baked into the image instead of 24: ComfyUI-KJNodes, rgthree-comfy,
  ComfyUI-VideoHelperSuite, ComfyUI-Frame-Interpolation, ComfyUI-GGUF, ComfyUI-PainterLongVideo,
  ComfyUI-PainterI2Vadvanced, ComfyUI_Fill-Nodes and comfyui-find-perfect-resolution. The rest of
  the graph is core ComfyUI.
- `cupy-cuda13x` is installed explicitly. The Frame-Interpolation pack pins `ops_backend:
  "cupy"` and imports it at load time, and its own installer cannot detect CUDA 13.

If you import any other Wan workflow by hand, its nodes will be red: the baked packs cover the
shipped Wan 2.2 I2V graph only.

## Before you deploy

Set all of this on the template before you click Deploy, not after.

Click Edit Template and open the environment variables tab. `download_wan22` is already true in
the personal template. The rest is optional.

If you want your own CivitAI LoRAs or checkpoints on the pod, set `civitai_token` and the ID
variables below. The steps are
[written up on my Discord](https://discord.com/channels/1359855405613715495/1536707221788950708),
and in
[this article](https://civitai.red/articles/12333/how-to-use-hearmemans-civitai-downloader-when-deploying-a-runpod-template).

Then deploy. The first boot takes 5 to 20 minutes depending on which flags you set. ComfyUI comes
up while the models are still downloading, so you can look around before it finishes. Later deploys
on the same network volume are much faster.

FYI: this template is built for CUDA 13.0 and above.

## Environment variables

| Variable | Shipped value | What it does |
|---|---|---|
| `download_wan22` | true | Wan 2.2 image to video: the workflow and its models (38.6 GB) |
| `civitai_token` | `REPLACE_WITH_YOUR_CIVITAI_TOKEN` | Your CivitAI API token. Needed for gated or private models; public models download without it. |
| `CIVITAI_LORAS` | `replace_with_ids` | Comma-separated CivitAI version IDs. They go to `models/loras`. |
| `CIVITAI_CHECKPOINTS` | `replace_with_ids` | Comma-separated CivitAI version IDs. They go to `models/checkpoints`. |
| `HF_TOKEN` | `hf_REPLACE_WITH_YOUR_HF_TOKEN` | Optional. Raises your Hugging Face rate limit, which makes a first boot less likely to stall. |

The two `replace_with_ids` values are the runtime's own "not set" sentinel: the pod ignores
them, so the template ships inert and no CivitAI download is attempted until you replace them
with real version IDs. The two token placeholders are ignored by Hugging Face and CivitAI for
public files, so they are safe to leave in place.

The upstream template also had `download_wan21`, `download_wan_animate` and `DOWNLOAD_SCAIL2`
(note the uppercase). This build ships Wan 2.2 I2V only, so they are gone.

`CIVITAI_CHECKPOINTS` is accepted but has no consumer in this build: the Wan 2.2 I2V workflow
loads its weights with `UNETLoader` from `models/diffusion_models` and contains no checkpoint
loader at all. Use `CIVITAI_LORAS` for custom LoRAs.

## Once it is up

Click Connect, then open port 8188 for ComfyUI or port 8888 for JupyterLab. The boot log is at
`/workspace/comfyui.log`.

Open the Workflows tab in ComfyUI. Every workflow carries notes in the graph telling you what it
does and which settings matter, which is a better place to read than this page. The pod also writes
three notes into the top of that same list on first boot: Welcome, Adding Models, and
Troubleshooting.

[My other templates](https://docs.google.com/spreadsheets/d/1NfbfZLzE9GIAD5B_y6xjK1IdW95c14oS1JuIG9QihL8/edit)
