#!/bin/bash
# Lädt alle Filme aus Landkrimi.m3u in 720p herunter (Bildschirm: 1440x900).
#   landkrimi-laden.sh          alle Filme
#   landkrimi-laden.sh 3 7 12   nur diese Nummern der Playlist
#   landkrimi-laden.sh -n       nur anzeigen, nichts laden
# Abbrechen mit Strg+C; beim nächsten Start geht es an derselben Stelle weiter.

LISTE="$HOME/Videos/Landkrimi.m3u"
ZIEL="/mnt/nas/video/Landkrimi"
TEILE="$HOME/.cache/landkrimi-laden"   # hier wird geladen, fertige Filme wandern nach ZIEL
VERBINDUNGEN=4        # so viele Verbindungen gleichzeitig pro Film (höchstens 16)
RESERVE_GB=5          # so viel Platz soll auf der Platte frei bleiben

trap 'echo; echo "Abgebrochen. Einfach neu starten, dann geht es weiter."; exit 130' INT

NUR_ZEIGEN=; [ "$1" = "-n" ] && { NUR_ZEIGEN=1; shift; }
NUMMERN=" $* "
mkdir -p "$TEILE" || exit 1
if [ -z "$NUR_ZEIGEN" ]; then     # nie zwei Downloads gleichzeitig
    exec 9> "$TEILE/.sperre"
    flock -n 9 || { echo "Es läuft schon ein Download."; exit 1; }
fi
[ -t 1 ] && FORTSCHRITT=true || FORTSCHRITT=false     # Fortschrittsanzeige nur im Terminal
[ -d "$ZIEL" ] || { echo "$ZIEL ist nicht erreichbar. Ist das NAS an?"; exit 1; }

# HTTP-Code der Adresse; 000 = keine Verbindung
code() { curl -sIL -m 20 -o /dev/null -w '%{http_code}' "$1"; }

# wartet, bis Internet ($1 = Adresse) und NAS erreichbar sind, höchstens 1 Stunde
warte_auf_netz() {
    local i
    for ((i = 0; i < 120; i++)); do
        [ "$(code "$1")" != 000 ] && [ -d "$ZIEL" ] && return 0
        [ $i -eq 0 ] && echo "  Netz oder NAS nicht erreichbar, warte ..." >&2
        sleep 30
    done
    return 1
}

# Adresse der 720p-Fassung; gibt es keine, bleibt es bei der aus der Playlist
klein() {
    local u=$1 k
    k=$u
    case $u in
        *_6660k_p37v17.mp4)               k=${u/_6660k_p37v17/_3360k_p36v17} ;;
        *_1920x1080-50p-5000kbit.mp4)     k=${u/_1920x1080-50p-5000kbit/_1280x720-50p-3200kbit} ;;
        *.xxl.mp4)                        k=${u/.xxl.mp4/.xl.mp4} ;;
        *_v1080_*)                        k=${u/_v1080_/_v720_} ;;
    esac
    # nur wenn der Server die kleine Fassung wirklich nicht hat, die große nehmen
    case $(code "$k") in 403|404|410) echo "$u" ;; *) echo "$k" ;; esac
}

# lädt $1 in den Teile-Ordner, setzt angefangene Dateien fort
hole() {
    aria2c -c -x "$VERBINDUNGEN" -s "$VERBINDUNGEN" -k 5M \
        --file-allocation=none --auto-save-interval=10 --max-tries=10 --retry-wait=5 --timeout=30 \
        --auto-file-renaming=false --console-log-level=error --summary-interval=0 --show-console-readout=$FORTSCHRITT \
        --download-result=hide -d "$TEILE" -o "${1##*/}" "$1"
}

# verschiebt $1 aufs NAS; unter dem richtigen Namen erscheint der Film erst, wenn er vollständig ist
ablegen() {
    local i
    for ((i = 0; i < 120; i++)); do [ -d "$ZIEL" ] && break; sleep 30; done
    echo "  kopiere aufs NAS ..."
    cp "$1" "$2.teil" && [ "$(stat -c %s "$1")" = "$(stat -c %s "$2.teil")" ] \
        && mv "$2.teil" "$2" && rm "$1"
}

nr=0; titel=; fehler=()
while IFS= read -r zeile <&3; do
    zeile=${zeile%$'\r'}
    case $zeile in
        '#EXTINF:'*) titel=${zeile#*,}; continue ;;
        '#'*|'')     continue ;;
    esac
    nr=$((nr + 1))
    [ "$NUMMERN" != "  " ] && [[ $NUMMERN != *" $nr "* ]] && continue

    mapfile -t urls < <(grep -o 'https\?://[^;]*' <<< "$zeile")
    warte_auf_netz "${urls[0]}" || { echo "Seit einer Stunde kein Netz, höre auf."; exit 1; }

    datei="$ZIEL/${titel//\//-}.mp4"
    if [ -e "$datei" ]; then echo "✓ schon da: $titel"; continue; fi

    # Ein Eintrag hat eine Adresse, oder zwei (Bild und Ton getrennt, Arte)
    urls[0]=$(klein "${urls[0]}")

    echo "→ $titel"
    if [ -n "$NUR_ZEIGEN" ]; then printf '    %s\n' "${urls[@]##*/}"; continue; fi

    frei=$(df --output=avail -BG "$TEILE" | tail -1 | tr -dc 0-9)
    if [ "$frei" -lt $((RESERVE_GB + 4)) ]; then
        echo "Zu wenig Platz (nur noch $frei GB frei), höre auf."; exit 1
    fi

    ok=1
    for u in "${urls[@]}"; do
        for versuch in 1 2 3 4 5; do
            hole "$u" && continue 2
            warte_auf_netz "$u" || break
        done
        ok=; break
    done
    if [ -n "$ok" ]; then
        teil="$TEILE/${urls[0]##*/}"
        if [ ${#urls[@]} -eq 2 ]; then
            ton="$TEILE/${urls[1]##*/}"
            ffmpeg -nostdin -v error -y -i "$teil" -i "$ton" -map 0:v -map 1:a -c copy \
                "$TEILE/fertig.mp4" && ablegen "$TEILE/fertig.mp4" "$datei" \
                && rm "$teil" "$ton" || ok=
        else
            ablegen "$teil" "$datei" || ok=
        fi
    fi
    [ -z "$ok" ] && { echo "  ✗ Fehler bei: $titel"; fehler+=("$titel"); }
done 3< "$LISTE"

[ -n "$NUR_ZEIGEN" ] && exit
if [ ${#fehler[@]} -gt 0 ]; then
    echo; echo "Nicht geklappt (einfach noch einmal starten):"; printf '  %s\n' "${fehler[@]}"; exit 1
fi
echo; echo "Fertig. Die Filme liegen in $ZIEL"
