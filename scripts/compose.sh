#!/usr/bin/env bash
# The game in Docker Compose (P1-5, docker-compose.yml): http://localhost:8081.
#   scripts/compose.sh up     # make compose        build, start (or update), wait until healthy
#   scripts/compose.sh down   # make compose-down   remove the containers and their data volumes
# Images get the same tag as `make build` (image_tag in lib.sh), so the page shows the same
# version as the cluster; the build reuses Docker's cache, so it is quick after `make build`.
# Only the compose project "drawguess-compose" is touched (R5).
source "$(dirname "$0")/lib.sh"
require_tool docker git

compose=(docker compose -f "$REPO_ROOT/docker-compose.yml")
PORT=8081

ours_running() { "${compose[@]}" ps --status running -q 2>/dev/null | grep -q .; }
port_in_use() { ss -Hltn "sport = :$1" 2>/dev/null | grep -q .; }

case ${1:-up} in
  up)
    if ! ours_running && port_in_use "$PORT"; then
      die "port $PORT is already in use by something else (R3)"
    fi
    DRAWGUESS_TAG=$(image_tag services)
    export DRAWGUESS_TAG
    [[ $DRAWGUESS_TAG == *-dirty-* ]] && warn "uncommitted changes in services/: tagging $DRAWGUESS_TAG"
    info "building and starting drawguess-compose ($DRAWGUESS_TAG) ..."
    t0=$SECONDS
    "${compose[@]}" build -q || die "build failed"
    for name in frontend game-server ai-inference; do
      uid=$(docker run --rm --entrypoint id "drawguess/$name:$DRAWGUESS_TAG" -u)
      [[ $uid != 0 ]] || die "drawguess/$name:$DRAWGUESS_TAG runs as root (AGENTS.md rule 6)"
    done
    if ! "${compose[@]}" up -d --wait --remove-orphans >/dev/null 2>&1; then
      "${compose[@]}" ps
      die "the stack did not become healthy: ${compose[*]} logs <service>"
    fi
    docker ps --filter label=com.docker.compose.project=drawguess-compose \
      --format 'table {{.Label "com.docker.compose.service"}}\t{{.Status}}'
    ok "DrawGuess $DRAWGUESS_TAG on http://localhost:$PORT (healthy after $((SECONDS - t0)) s; stop with make compose-down)"
    ;;
  down)
    "${compose[@]}" down -v --remove-orphans >/dev/null 2>&1
    ok "drawguess-compose and its volumes removed"
    ;;
  *)
    die "usage: compose.sh up|down"
    ;;
esac
