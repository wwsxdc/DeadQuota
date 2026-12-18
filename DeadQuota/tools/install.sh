#!/usr/bin/env bash
# Build the mod and install it into ~/Zomboid/mods (the previous copy is saved in ~/Zomboid/backups).
set -euo pipefail
cd "$(dirname "$0")/.."
python3 build.py | tail -1
mkdir -p ~/Zomboid/backups
if [ -d ~/Zomboid/mods/DeadQuota ]; then cp -a ~/Zomboid/mods/DeadQuota ~/Zomboid/backups/DeadQuota-$(date +%Y%m%d-%H%M%S); rm -rf ~/Zomboid/mods/DeadQuota; fi
unzip -q ../outputs/DeadQuota-B42.zip -d ~/Zomboid/mods/
echo "installed: $(grep ^name ~/Zomboid/mods/DeadQuota/42/mod.info)"
