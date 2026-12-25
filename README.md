# mint-landkrimi

Hält eine Playlist der österreichischen Filmreihe „Landkrimi“ aktuell und lädt fehlende Filme in 720p in einen Ordner.

## So funktioniert es

1. `landkrimi-neu.py` holt die Folgenlisten von Wikipedia und fernsehserien.de und sucht jede Folge in den Mediatheken (MediathekViewWeb).
2. Tote Links fliegen aus der Playlist. Claude entscheidet, welche Treffer wirklich neue Folgen sind.
3. `landkrimi-laden.sh` lädt, was im Zielordner fehlt. Vorhandene Filme werden nie verändert oder gelöscht.
4. Am Ende kommt eine Benachrichtigung.

Ein Timer erledigt das samstags um 11 Uhr. Protokoll: `journalctl --user -u landkrimi-neu`

```bash
landkrimi-neu.py --fehlt     # nur zeigen, welche Filme fehlen
landkrimi-laden.sh -n        # nur anzeigen, nichts laden
landkrimi-laden.sh 3 7       # nur diese Nummern der Playlist
```

## Einrichten

Für Linux Mint / Ubuntu. Als normaler Benutzer, ohne sudo:

```bash
git clone https://github.com/panjamo/mint-landkrimi.git
cd mint-landkrimi
./install.sh --pruefen   # zeigt nur, was fehlt
./install.sh             # richtet ein
```

Das Skript fragt, bevor es Pakete installiert oder den Timer einschaltet, und lässt sich beliebig oft ausführen. Vorhandene andere Dateien
legt es als `.vorher` beiseite. Was von Hand zu tun bleibt, steht am Ende der Ausgabe.

Außerdem nötig: Claude Code, eine Playlist `~/Videos/Landkrimi.m3u` und der Zielordner `/mnt/nas/video/Landkrimi`.
Andere Orte stehen oben in beiden Skripten (`STANDARD`, `NAS`, `LISTE`, `ZIEL`). Die Dateinamen im Zielordner müssen zu den
Titeln der Playlist passen, sonst wird doppelt geladen.

Installiert werden Verknüpfungen in dieses Repo: Den Ordner also behalten und Änderungen hier machen, sie wirken sofort.

## Lizenz

[MIT](LICENSE)

---

Entstanden mit [Claude Code](https://claude.com/claude-code). `einrichten.sh` enthält die Funktionen von `install.sh` und ist in allen
meinen Repos gleich.
