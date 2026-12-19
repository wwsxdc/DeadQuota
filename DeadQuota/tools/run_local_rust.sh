#!/usr/bin/env bash
# Local Linux dedicated server (PZ Dedicated Server 42.23) with the PZ-Rust agent and the DeadQuota mod, profile dq04.
# World and configs live in $BASE/data (your ~/Zomboid saves are not touched); the mod is copied from ~/Zomboid/mods/DeadQuota,
# it is copied on every start, so run tools/install.sh first to update it. Join from the game: Join -> 127.0.0.1:16261 (no Steam relay needed, it is the same PC).
#   tools/run_local_rust.sh            start (Ctrl+C = save + quit)
#   DRY=1 tools/run_local_rust.sh      only prepare files, do not start
# Env: PZ_SERVER_DIR, PZ_ACC (pz-rust-accelerator repo), PZ_RUST_ZIP (windows zip, only to take pz-rust-agent.jar from), PZ_RUST_DEV (work dir), PZ_ADMIN_PASSWORD
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ACC=${PZ_ACC:-$HOME/zomb/pz-rust-accelerator}
PZ_SERVER_DIR=${PZ_SERVER_DIR:-"$HOME/.steam/steam/steamapps/common/Project Zomboid Dedicated Server"}
BASE=${PZ_RUST_DEV:-$HOME/pz-rust-dev}
ZIP=${PZ_RUST_ZIP:-$HOME/Downloads/pz-rust-windows-0.1.0.zip}
STAGE=$BASE/dist/pz-rust
DATA=$BASE/data
NAME=dq04
MOD=${DQ_MOD:-$HOME/Zomboid/mods/DeadQuota}
say() { printf '[run-local] %s\n' "$*" >&2; }
die() { say "ERROR: $*"; exit 1; }
[[ -f "$PZ_SERVER_DIR/ProjectZomboid64.json" ]] || die "no dedicated server in $PZ_SERVER_DIR (set PZ_SERVER_DIR)"
[[ -f "$MOD/42/mod.info" ]] || die "mod not installed: $MOD (run tools/install.sh)"
[[ -x "$ACC/scripts/dev-server.sh" ]] || die "no $ACC/scripts/dev-server.sh (set PZ_ACC)"

mkdir -p "$STAGE" "$DATA/Server" "$DATA/mods"
# agent jar (platform independent) + config from the Windows zip, native lib built here for Linux
if [[ ! -f "$STAGE/pz-rust-agent.jar" ]]; then
  [[ -f "$ZIP" ]] || die "no $ZIP (set PZ_RUST_ZIP) and no $STAGE/pz-rust-agent.jar"
  unzip -oj "$ZIP" pz-rust/pz-rust-agent.jar pz-rust/pz-rust.toml -d "$STAGE" >/dev/null
fi
SO="$ACC/rust-core/target/release/libpz_rust_core.so"
[[ -f "$SO" ]] || { say "building libpz_rust_core.so (cargo)"; (cd "$ACC/rust-core" && cargo build --release); }
cp -u "$SO" "$STAGE/"
# server profile (never overwrite an existing one: it holds the world settings)
for f in "$HERE"/server_profile/${NAME}*.ini "$HERE"/server_profile/${NAME}*.lua; do
  [[ -f "$f" ]] || continue
  case "$f" in *_spawn*.lua) cp "$f" "$DATA/Server/";; *) [[ -e "$DATA/Server/$(basename "$f")" ]] || cp "$f" "$DATA/Server/";; esac   # spawn files always refreshed, world settings never overwritten
done
# A real copy, NOT a symlink: with -cachedir the server mangles the script paths of a symlinked mod
# ("data/mods/home/.../deadquota_items.txt not found"), so items/professions never load and CreatePlayer dies with an NPE.
rm -rf "$DATA/mods/DeadQuota"
cp -a "$MOD" "$DATA/mods/DeadQuota"
say "ready: agent $STAGE/pz-rust-agent.jar, data $DATA, mod copied from $MOD"
say "admin login for the game: user 'admin', password '${PZ_ADMIN_PASSWORD:-pzrust-dev}' (first start creates it)"
[[ "${DRY:-0}" = 1 ]] && exit 0
PZ_SERVER_DIR="$PZ_SERVER_DIR" PZ_RUST_DEV="$BASE" exec "$ACC/scripts/dev-server.sh" \
  --agent "$STAGE/pz-rust-agent.jar" --name "$NAME" --data "$DATA" --keep-running --pause-empty true "$@"
