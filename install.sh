#!/bin/bash
# Richtet dieses Repo auf dem Rechner ein. --pruefen zeigt nur, was fehlt. Siehe README.md.
set -uo pipefail
REPO="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
. "$REPO/einrichten.sh"
optionen "$@"

pakete curl aria2 ffmpeg libnotify-bin python3
programm claude "https://claude.com/claude-code, entscheidet über neue Filme"
ordner "$REPO"
[ -f "$HOME/Videos/Landkrimi.m3u" ] || offen "Playlist fehlt: ~/Videos/Landkrimi.m3u (vom alten Rechner kopieren)"
[ -d /mnt/nas/video/Landkrimi ] || offen "Zielordner nicht erreichbar: /mnt/nas/video/Landkrimi (siehe nas-einbinden.sh in linux-werkzeuge)"
timer landkrimi-neu.timer "samstags neue Landkrimis suchen und aufs NAS laden"
fertig
