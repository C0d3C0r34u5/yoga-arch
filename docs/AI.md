# AI containers helper (`yoga-ai`)

`yoga-arch` installs the **`yoga-ai`** helper at `/usr/bin/yoga-ai` (source:
`scripts/ai-helper.sh`). It keeps AI stacks out of the host image and runs them
rootless as your normal user with **Podman** or **Distrobox**.

The helper automatically passes your AMD GPU through (`/dev/kfd` and `/dev/dri`
with `--group-add keep-groups`) when present; on machines without those devices
it falls back to CPU-only mode.

> Run `yoga-ai` as your normal user, **not** with `sudo` (rootless Podman and
> Distrobox are per-user).

## Commands

```bash
yoga-ai help
yoga-ai status
```

`status` shows Podman/Distrobox versions, whether AMD GPU devices were found,
running containers, Distrobox containers, and whether the Ollama API is up.

### Distrobox AI toolbox

Creates/enters a Distrobox container named `ai` (default image
`docker.io/ubuntu:24.04`). Use it for Python/PyTorch/ROCm experiments with your
home directory available inside the container.

```bash
# Create (first run) and enter the toolbox
yoga-ai toolbox

# Use a ROCm development image instead
yoga-ai toolbox --rocm
# equivalent to:
yoga-ai toolbox --image docker.io/rocm/dev-ubuntu-24.04:latest

# Custom name/image
yoga-ai toolbox --name ai-rocm --image docker.io/rocm/pytorch:latest

# Run a one-off command inside it instead of an interactive shell
yoga-ai toolbox -- echo "hello from the toolbox"

# Recreate the container
yoga-ai toolbox --recreate
```

The ROCm images are large and download on first use; the default Ubuntu image
is small and works CPU-only. Inside the toolbox you can install Python packages
normally (e.g. `pip install ...`); the GPU device flags are already attached.

### Podman Ollama (local LLM API)

Manages a Podman container named `yoga-ollama` running
`docker.io/ollama/ollama:latest`, with models stored in the named volume
`yoga-ollama-data` and the API bound to `127.0.0.1:11434` (localhost only).

```bash
# Start/create the container (pulls the ollama image on first run)
yoga-ai ollama start

# Run a model interactively (default: llama3.2; downloads model if needed)
yoga-ai ollama run
yoga-ai ollama run qwen2.5-coder:7b

# Pull a model without running it
yoga-ai ollama pull llama3.2:3b

# Status / logs / stop / remove container (model volume kept)
yoga-ai ollama status
yoga-ai ollama logs
yoga-ai ollama stop
yoga-ai ollama rm
```

The API is then available at `http://127.0.0.1:11434` (for example
`curl http://127.0.0.1:11434/api/tags`), which local AI tools such as OpenCode
can use as an Ollama endpoint. List models with:

```bash
podman exec yoga-ollama ollama list
```

## Environment overrides

| Variable | Default |
| --- | --- |
| `YOGA_AI_TOOLBOX_NAME` | `ai` |
| `YOGA_AI_TOOLBOX_IMAGE` | `docker.io/ubuntu:24.04` |
| `YOGA_AI_OLLAMA_NAME` | `yoga-ollama` |
| `YOGA_AI_OLLAMA_IMAGE` | `docker.io/ollama/ollama:latest` |
| `YOGA_AI_OLLAMA_VOLUME` | `yoga-ollama-data` |
| `YOGA_AI_OLLAMA_PORT` | `11434` |
| `YOGA_AI_OLLAMA_MODEL` | `llama3.2` |

## Notes

- Models and images download on demand; the base installer does not bake in any
  AI image or model.
- On the Yoga Pro 14 ASP9 (Radeon 880M / Strix Point), GPU support depends on the
  container image's ROCm version supporting your GPU (gfx1150); CPU/Vulkan
  fallbacks work regardless.
- Podman containers are separate from the Arch host system, so removing them
  (`yoga-ai ollama rm`, `distrobox rm ai`) leaves the OS clean.
