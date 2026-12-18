#!/usr/bin/env bash
# Samples memory every 10 s into ~/Zomboid/memwatch.csv while you play/stream. Stop: pkill -f memwatch.sh
# Columns: time, MemAvailable MB, swap used MB, then RSS MB of the main consumers (summed over all their processes).
out=~/Zomboid/memwatch.csv
[ -f "$out" ] || echo "time,avail_MB,swap_used_MB,java_server_MB,java_client_MB,discord_MB,obs_MB,steam_MB,claude_MB,telegram_MB,browser_MB,other_top" > "$out"
while true; do
  avail=$(awk '/MemAvailable/{printf "%d",$2/1024}' /proc/meminfo)
  swap=$(awk '/SwapTotal/{t=$2}/SwapFree/{f=$2}END{printf "%d",(t-f)/1024}' /proc/meminfo)
  ps -eo rss,args > /tmp/memwatch.$$ 2>/dev/null
  sum(){ awk -v pat="$1" '$0 ~ pat {s+=$1} END{printf "%d", s/1024}' /tmp/memwatch.$$; }
  srv=$(sum "GameServer"); cli=$(sum "MainScreenState"); dis=$(sum "[Dd]iscord"); obs=$(sum "[Oo]bs"); ste=$(sum "[Ss]team"); cla=$(sum "[Cc]laude"); tel=$(sum "telegram"); brw=$(sum "firefox|chrom")
  top=$(sort -rn /tmp/memwatch.$$ | head -3 | awk '{printf "%dMB:%s ", $1/1024, substr($2,1,24)}')
  echo "$(date +%H:%M:%S),$avail,$swap,$srv,$cli,$dis,$obs,$ste,$cla,$tel,$brw,\"$top\"" >> "$out"
  rm -f /tmp/memwatch.$$
  sleep 10
done
