# landkrimi

Hält die Landkrimi-Playlist aktuell und lädt fehlende Filme in 720p aufs NAS.

- `landkrimi-neu.py`: Folgenlisten holen, Mediatheken durchsuchen, Claude wählt neue Folgen aus. `--fehlt` zeigt nur, was fehlt
- `landkrimi-laden.sh`: Filme der Playlist laden. `-n` zeigt nur an, Nummern wählen einzelne Filme
- Timer: samstags 11 Uhr, Protokoll mit `journalctl --user -u landkrimi-neu`

Feste Orte: Playlist `~/Videos/Landkrimi.m3u`, Ziel `/mnt/nas/video/Landkrimi`. Die Dateinamen auf dem NAS müssen zu den
Titeln der Playlist passen, sonst wird doppelt geladen.

## Einrichten

```
./install.sh --pruefen   # zeigt nur, was fehlt
./install.sh             # richtet ein, fragt vor sudo und vor dem Einschalten von Timern
```

Beliebig oft ausführbar. Vorhandene andere Dateien werden als `.vorher` beiseitegelegt. Passwörter und Schlüssel
sind nie im Repo; was von Hand nötig ist, steht am Ende der Ausgabe. `einrichten.sh` enthält die gemeinsamen
Funktionen und ist in allen Repos gleich.

## Aufbau

- `bin/` → `~/.local/bin/`
- `systemd/` → `~/.config/systemd/user/`

Änderungen immer hier machen, nicht die Verknüpfungen ersetzen (z. B. mit `sed -i`). Sie wirken sofort.
`.desktop`-Dateien sind Vorlagen (`@HOME@`): nach Änderungen `./install.sh` ausführen.

## Geschichte

Entstanden mit Claude Code. Die Commits vor dem 25.12.2026 sind nachträglich aus alten Sessions wiederhergestellt; Zwischenstände innerhalb weniger Minuten sind zusammengefasst.
