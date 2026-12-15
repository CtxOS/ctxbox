# shellcheck shell=bash
# Installs the Docker Compose CLI plugin, pinned and checksum-verified.

DOCKER_COMPOSE_VERSION="2.27.0"
DOCKER_COMPOSE_SHA256="f3ba3bf1e4ab18e96c2d36526a075a02a78fb5f8e80d3e3ca9c5bf256d81d0a0"

sudo usermod -aG docker "$USER"

DOCKER_CONFIG="${DOCKER_CONFIG:-$HOME/.docker}"
mkdir -p "$DOCKER_CONFIG/cli-plugins"

compose_download="$(ctxbox_make_temp_dir)/docker-compose"
ctxbox_download \
	"https://github.com/docker/compose/releases/download/v${DOCKER_COMPOSE_VERSION}/docker-compose-linux-x86_64" \
	"$compose_download"
ctxbox_verify_sha256 "$compose_download" "$DOCKER_COMPOSE_SHA256"
install -m 0755 "$compose_download" "$DOCKER_CONFIG/cli-plugins/docker-compose"
