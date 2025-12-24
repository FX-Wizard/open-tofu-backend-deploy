# Open Tofu Docker/Podman Instructions

*If using docker simply replace the `podman` with `docker` in the examples*

## Build

Build Dockerfile with Podman

```bash
podman build -t open-tofu:latest .
```

## Deploying IaC

### Run the container

**init**

```bash
podman run --rm -it \
  -v "$HOME/.aws:/root/.aws:ro" \
  -e AWS_PROFILE=default \
  -v "$(pwd):/workspace" \
  open-tofu:latest \
  tofu init
```

**plan**

```bash
podman run --rm -it \
  -v "$HOME/.aws:/root/.aws:ro" \
  -e AWS_PROFILE=default \
  -v "$(pwd):/workspace" \
  open-tofu:latest \
  tofu plan
```

**apply**

```bash
podman run --rm -it \
  -v "$HOME/.aws:/root/.aws:ro" \
  -e AWS_PROFILE=default \
  -v "$(pwd):/workspace" \
  open-tofu:latest \
  tofu apply -auto-approve
```

**destroy**

```bash
podman run --rm -it \
  -v "$HOME/.aws:/root/.aws:ro" \
  -e AWS_PROFILE=default \
  -v "$(pwd):/workspace" \
  open-tofu:latest \
  tofu destroy -auto-approve
```

