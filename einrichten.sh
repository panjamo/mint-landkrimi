# Gemeinsame Funktionen für install.sh. Wird eingebunden, nicht direkt aufgerufen.
# Dieselbe Datei liegt in allen Repos; Änderungen bitte überall übernehmen.
#
# Läuft als normaler Benutzer und ist beliebig oft ausführbar. Vorhandene andere Dateien
# werden nie überschrieben, sondern als DATEI.vorher beiseitegelegt.

BIN="$HOME/.local/bin"
MENUE="$HOME/.local/share/applications"
UNITS="$HOME/.config/systemd/user"
PRUEFEN='' JA='' OFFEN=0 UNITS_NEU=''
REST=() HAND=()

optionen() {   # wertet --pruefen/--ja aus, alles andere landet in REST
    local a
    for a in "$@"; do
        case $a in
            --pruefen) PRUEFEN=1 ;;
            --ja) JA=1 ;;
            -h|--help) hilfe; exit 0 ;;
            -*) echo "Unbekannte Option: $a" >&2; hilfe >&2; exit 2 ;;
            *) REST+=("$a") ;;
        esac
    done
    [ "$(id -u)" != 0 ] || { echo "Bitte ohne sudo starten. Wo es nötig ist, wird einzeln gefragt." >&2; exit 1; }
}

hilfe() {
    echo "Aufruf: ./install.sh [--pruefen] [--ja]${THEMEN_HILFE:-}"
    echo "  --pruefen  nur zeigen, was fehlt oder geändert würde"
    echo "  --ja       alle Rückfragen mit Ja beantworten"
}

frage() {
    [ -n "$JA" ] && return 0
    [ -t 0 ] || { echo "  übersprungen (keine Rückfrage möglich, sonst --ja): $1"; return 1; }
    local a; read -rp "$1 [j/N] " a; [[ $a == [jJyY]* ]]
}

offen() { OFFEN=$((OFFEN + 1)); echo "  $*"; }
von_hand() { HAND+=("$*"); }

beiseite() {   # legt $1 weg, ohne eine ältere Sicherung zu überschreiben
    local z="$1.vorher" n=1
    while [ -e "$z" ] || [ -L "$z" ]; do n=$((n + 1)); z="$1.vorher$n"; done
    mv -T -- "$1" "$z"; echo "  vorhandene Datei liegt jetzt in $z"
}

verknuepfe() {   # QUELLE ZIEL
    [ -L "$2" ] && [ "$(readlink -- "$2")" = "$1" ] && return
    offen "Verknüpfung: $2"
    [ -n "$PRUEFEN" ] && return
    mkdir -p -- "$(dirname -- "$2")"
    if [ -e "$2" ] || [ -L "$2" ]; then beiseite "$2"; fi
    ln -s -- "$1" "$2"
}

erzeuge() {   # VORLAGE ZIEL: @HOME@ und @REPO@ einsetzen (.desktop-Dateien brauchen absolute Pfade)
    local text; text=$(cat -- "$1"; echo x); text=${text%x}
    text=${text//@HOME@/"$HOME"}; text=${text//@REPO@/"$REPO"}
    [ -f "$2" ] && printf %s "$text" | cmp -s - "$2" && return
    offen "Datei: $2"
    [ -n "$PRUEFEN" ] && return
    mkdir -p -- "$(dirname -- "$2")"
    if [ -e "$2" ] || [ -L "$2" ]; then beiseite "$2"; fi
    printf %s "$text" > "$2"
}

ordner() {   # richtet einen Ordner mit bin/, systemd/, desktop/, icons/ ein
    local f
    for f in "$1"/bin/*;     do [ -f "$f" ] && verknuepfe "$f" "$BIN/${f##*/}"; done
    for f in "$1"/systemd/*; do [ -f "$f" ] && { verknuepfe "$f" "$UNITS/${f##*/}"; UNITS_NEU=1; }; done
    for f in "$1"/icons/*;   do [ -f "$f" ] && verknuepfe "$f" "$HOME/.local/share/icons/${f##*/}"; done
    for f in "$1"/desktop/*.desktop; do [ -f "$f" ] && erzeuge "$f" "$MENUE/${f##*/}"; done
    if [ -d "$1/desktop" ] && [ -z "$PRUEFEN" ] && command -v update-desktop-database >/dev/null; then
        update-desktop-database "$MENUE" 2>/dev/null
    fi
    return 0
}

lokal() {   # ZIEL; Inhalt (Erklärung und Beispiel) über stdin. Für Persönliches, das nie ins Repo gehört.
    local text; text=$(cat)
    [ -e "$1" ] && return
    offen "Einstellungsdatei: $1"
    [ -n "$PRUEFEN" ] && return
    mkdir -p -- "$(dirname -- "$1")"
    (umask 077; printf '%s\n' "$text" > "$1")
    von_hand "Eigene Werte eintragen: $1"
}

pakete() {   # apt-Pakete; "a|b" = eines davon reicht
    local p a fehlt=() da
    if ! command -v dpkg-query >/dev/null; then
        echo "  Kein apt/dpkg. Bitte sinngemäß installieren: $*"; return
    fi
    for p in "$@"; do
        da=
        for a in ${p//|/ }; do
            [[ $(dpkg-query -W -f '${Status}' "$a" 2>/dev/null) == *" installed" ]] && da=1
        done
        [ -n "$da" ] && continue
        for a in ${p//|/ }; do apt-cache show "$a" >/dev/null 2>&1 && break; done
        fehlt+=("$a")
    done
    [ ${#fehlt[@]} = 0 ] && return
    offen "Pakete fehlen: ${fehlt[*]}"
    [ -n "$PRUEFEN" ] && return
    frage "  Mit 'sudo apt install' holen?" && sudo apt install "${fehlt[@]}"
    return 0
}

programm() {   # NAME HINWEIS: Programme ohne apt-Paket nur prüfen
    command -v "$1" >/dev/null || [ -x "$BIN/$1" ] || { offen "Programm fehlt: $1 ($2)"; }
}

timer() {   # UNIT.timer BESCHREIBUNG
    systemctl --user is-enabled -q "$1" 2>/dev/null && return
    offen "Timer nicht aktiv: $1 ($2)"
    [ -n "$PRUEFEN" ] && return
    systemctl --user daemon-reload
    if frage "  $1 einschalten?"; then systemctl --user enable --now "$1"; fi
}

KB=org.cinnamon.desktop.keybindings
KBP=/org/cinnamon/desktop/keybindings/custom-keybindings
kuerzel() {   # NAME BEFEHL KOMBINATION... (nur Cinnamon)
    local name=$1 befehl=$2 liste c n k werte; shift 2
    if ! command -v gsettings >/dev/null || ! liste=$(gsettings get $KB custom-list 2>/dev/null); then
        von_hand "Tastenkürzel „$name“: $* → $befehl (kein Cinnamon gefunden)"; return
    fi
    for c in $(grep -o "custom[0-9]*" <<<"$liste"); do
        [ "$(gsettings get "$KB.custom-keybinding:$KBP/$c/" command)" = "'$befehl'" ] && return
    done
    offen "Tastenkürzel: $* → $name"
    [ -n "$PRUEFEN" ] && return
    for k in "$@"; do
        for c in $(grep -o "custom[0-9]*" <<<"$liste"); do
            if gsettings get "$KB.custom-keybinding:$KBP/$c/" binding | grep -qiF "'$k'"; then
                echo "  $k ist schon belegt ($c), Kürzel nicht angelegt"; von_hand "Tastenkürzel „$name“ → $befehl"; return
            fi
        done
        if werte=$(gsettings list-recursively $KB | grep -iF "'$k'"); then
            echo "  $k ist in Cinnamon belegt: $werte"
            von_hand "Tastenkürzel „$name“ → $befehl (vorher $k in Cinnamon freigeben)"; return
        fi
    done
    n=0; while grep -q "'custom$n'" <<<"$liste"; do n=$((n + 1)); done
    werte=$(printf "'%s', " "$@"); c="$KB.custom-keybinding:$KBP/custom$n/"
    gsettings set "$c" name "$name"
    gsettings set "$c" command "$befehl"
    gsettings set "$c" binding "[${werte%, }]"
    # Cinnamon liest Kürzel neu ein, wenn sich custom-list ändert
    if [[ $liste == *custom* ]]; then liste="${liste%]}, 'custom$n']"; else liste="['custom$n']"; fi
    gsettings set $KB custom-list "$liste"
}

fertig() {
    local h
    [ -n "$UNITS_NEU" ] && [ -z "$PRUEFEN" ] && [ "$OFFEN" -gt 0 ] && systemctl --user daemon-reload
    echo
    if [ "$OFFEN" = 0 ]; then echo "Alles eingerichtet."
    elif [ -n "$PRUEFEN" ]; then echo "$OFFEN Punkt(e) offen. Einrichten mit ./install.sh"
    else echo "Fertig. Zur Kontrolle: ./install.sh --pruefen"; fi
    if [ ${#HAND[@]} -gt 0 ]; then
        echo; echo "Von Hand nötig, falls noch nicht geschehen:"
        for h in "${HAND[@]}"; do echo "  - $h"; done
    fi
    [[ ":$PATH:" == *":$BIN:"* ]] || echo "Hinweis: $BIN ist nicht im PATH (neu anmelden genügt meist)."
    return 0
}
