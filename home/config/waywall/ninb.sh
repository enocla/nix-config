#!/bin/sh
# Start Ninjabrain Bot inside waywall (so it sees F3+C clipboard updates while
# the game has focus). No-op if one is already running on this waywall's X
# display, so config hot reloads don't spawn duplicates. A copy running on the
# normal desktop (different DISPLAY) is ignored.
for pid in $(pgrep -f ninjabrain-bot.jar); do
    tr '\0' '\n' <"/proc/$pid/environ" 2>/dev/null | grep -qx "DISPLAY=$DISPLAY" && exit 0
done
exec /run/current-system/sw/bin/ninjabrain-bot
