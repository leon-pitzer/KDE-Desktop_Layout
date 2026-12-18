#!/usr/bin/env bash
set -u

REPO="leon-pitzer/KDE-Desktop_Layout"
BRANCH="main"
BEZUGSHOEHE=1080

OHNE_KUERZEL=0
FENSTERREGELN=0
TROCKENLAUF=0
JA=0

hilfe() {
    cat <<'EOF'
KDE-Desktop-Layout installieren

Aufruf: bash install.sh [Optionen]

  --trockenlauf     Nur anzeigen, was erkannt und angepasst würde. Ändert nichts.
  --fensterregeln   Zusätzlich die KWin-Fensterregeln (optional/fensterregeln) installieren.
  --ohne-kuerzel    Tastenkürzel (kglobalshortcutsrc) nicht übernehmen.
  --ja              Rückfragen automatisch mit "ja" beantworten.
  --hilfe           Diese Hilfe anzeigen.
EOF
}

for arg in "$@"; do
    case "$arg" in
        --trockenlauf) TROCKENLAUF=1 ;;
        --fensterregeln) FENSTERREGELN=1 ;;
        --ohne-kuerzel) OHNE_KUERZEL=1 ;;
        --ja) JA=1 ;;
        --hilfe|-h) hilfe; exit 0 ;;
        *) echo "Unbekannte Option: $arg"; hilfe; exit 1 ;;
    esac
done

fehler() { echo "FEHLER: $*" >&2; exit 1; }
info() { echo "==> $*"; }

frage() {
    [ "$JA" -eq 1 ] && return 0
    local antwort
    read -r -p "$1 [j/N] " antwort </dev/tty || return 1
    case "$antwort" in j|J|ja|Ja|JA) return 0 ;; *) return 1 ;; esac
}

for befehl in kwriteconfig6 kreadconfig6 python3 tar; do
    command -v "$befehl" >/dev/null 2>&1 || fehler "Benötigtes Programm fehlt: $befehl (KDE Plasma 6 erforderlich)"
done

case "${XDG_CURRENT_DESKTOP:-}" in
    *KDE*) ;;
    *) fehler "Dieses Skript muss in einer laufenden KDE-Plasma-Sitzung gestartet werden." ;;
esac

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

SKRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"
if [ -n "$SKRIPT_DIR" ] && [ -d "$SKRIPT_DIR/files" ]; then
    QUELLE="$SKRIPT_DIR/files"
else
    command -v curl >/dev/null 2>&1 || fehler "curl wird zum Herunterladen benötigt."
    info "Lade Layout von GitHub ($REPO)"
    curl -fsSL "https://github.com/$REPO/archive/refs/heads/$BRANCH.tar.gz" | tar xz -C "$TMP" || fehler "Download fehlgeschlagen."
    QUELLE="$(find "$TMP" -maxdepth 2 -type d -name files | head -n 1)"
    [ -n "$QUELLE" ] && [ -d "$QUELLE" ] || fehler "Im Download wurde kein Ordner 'files' gefunden."
fi

ermittle_bildschirm() {
    kscreen-doctor -j 2>/dev/null | python3 -c '
import sys, json
try:
    daten = json.load(sys.stdin)
    aktiv = [o for o in daten["outputs"] if o.get("enabled")]
    aktiv.sort(key=lambda o: (o.get("priority") or 99))
    o = aktiv[0]
    b, h = o["size"]["width"], o["size"]["height"]
    if o.get("rotation") in (2, 8):
        b, h = h, b
    print(b, h, o.get("scale") or 1, o.get("name", "?"))
except Exception:
    sys.exit(1)
'
}

BILDSCHIRM="$(ermittle_bildschirm)" || BILDSCHIRM=""
if [ -n "$BILDSCHIRM" ]; then
    read -r BREITE HOEHE SKALIERUNG BS_NAME <<<"$BILDSCHIRM"
else
    BREITE=1920; HOEHE=1080; SKALIERUNG=1; BS_NAME="unbekannt"
    echo "Hinweis: Bildschirm konnte nicht erkannt werden, es werden Standardwerte (1920x1080) genutzt."
fi

FAKTOR="$(python3 -c "
h = $HOEHE / $SKALIERUNG
f = h / $BEZUGSHOEHE
if abs(f - 1) < 0.08:
    f = 1.0
f = max(0.85, min(1.6, f))
print(round(f, 3))
")"

LOG_B="$(python3 -c "print(round($BREITE / $SKALIERUNG))")"
LOG_H="$(python3 -c "print(round($HOEHE / $SKALIERUNG))")"

info "Erkannter Hauptbildschirm: $BS_NAME, ${BREITE}x${HOEHE}, Skalierung $SKALIERUNG"
info "Leistenfaktor gegenüber 1920x1080 (Skalierung 1): $FAKTOR"

PAKET_PAPIRUS="papirus-icon-theme"
PAKET_COLORIZER="plasma6-applets-panel-colorizer"
FEHLENDE=()
if command -v pacman >/dev/null 2>&1; then
    pacman -Q "$PAKET_PAPIRUS" >/dev/null 2>&1 || FEHLENDE+=("$PAKET_PAPIRUS")
    pacman -Q "$PAKET_COLORIZER" >/dev/null 2>&1 || FEHLENDE+=("$PAKET_COLORIZER")
fi
if [ "${#FEHLENDE[@]}" -gt 0 ]; then
    info "Fehlende Pakete: ${FEHLENDE[*]}"
else
    info "Alle benötigten Pakete sind installiert."
fi

if [ "$TROCKENLAUF" -eq 1 ]; then
    info "Trockenlauf beendet, es wurde nichts geändert."
    exit 0
fi

echo
echo "Dieses Skript ersetzt deine aktuellen Plasma-Einstellungen (Leisten, Farben, Design)."
echo "Vorher wird ein Backup in ~/plasma-backup-<Datum> angelegt."
frage "Fortfahren?" || { echo "Abgebrochen."; exit 0; }

NOCONFIRM=()
[ "$JA" -eq 1 ] && NOCONFIRM=(--noconfirm)

installiere_aus_aur() {
    local paket="$1"
    local ziel="$TMP/aur-$paket"
    command -v git >/dev/null 2>&1 && command -v makepkg >/dev/null 2>&1 || return 1
    git clone --depth 1 "https://aur.archlinux.org/$paket.git" "$ziel" >/dev/null 2>&1 || return 1
    ( cd "$ziel" && makepkg -si --needed "${NOCONFIRM[@]}" )
}

if [ "${#FEHLENDE[@]}" -gt 0 ]; then
    for paket in "${FEHLENDE[@]}"; do
        if pacman -Si "$paket" >/dev/null 2>&1; then
            info "Installiere $paket"
            sudo pacman -S --needed "${NOCONFIRM[@]}" "$paket" || echo "Warnung: $paket konnte nicht installiert werden."
        elif command -v paru >/dev/null 2>&1; then
            info "Installiere $paket aus dem AUR (paru)"
            paru -S --needed "${NOCONFIRM[@]}" "$paket" || echo "Warnung: $paket konnte nicht installiert werden."
        elif command -v yay >/dev/null 2>&1; then
            info "Installiere $paket aus dem AUR (yay)"
            yay -S --needed "${NOCONFIRM[@]}" "$paket" || echo "Warnung: $paket konnte nicht installiert werden."
        else
            info "Installiere $paket aus dem AUR (makepkg)"
            installiere_aus_aur "$paket" || echo "Warnung: $paket konnte nicht installiert werden. Manuell: https://aur.archlinux.org/packages/$paket"
        fi
    done
fi

BACKUP="$HOME/plasma-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP"

SKAL_FAKTOREN="$(kreadconfig6 --file kdeglobals --group KScreen --key ScreenScaleFactors)"
XWAYLAND_SKAL="$(kreadconfig6 --file kdeglobals --group KScreen --key XwaylandClientsScale)"

info "Beende Plasma-Shell"
kquitapp6 plasmashell >/dev/null 2>&1 || true
for _ in $(seq 1 20); do
    pgrep -x plasmashell >/dev/null 2>&1 || break
    sleep 0.5
done
pgrep -x plasmashell >/dev/null 2>&1 && pkill -x plasmashell && sleep 1

info "Sichere vorhandene Dateien nach $BACKUP"
( cd "$QUELLE" && find . -type f ) | while IFS= read -r datei; do
    if [ -e "$HOME/$datei" ]; then
        mkdir -p "$BACKUP/$(dirname "$datei")"
        cp -a "$HOME/$datei" "$BACKUP/$datei"
    fi
done

info "Kopiere Einstellungen"
AUSSCHLUSS=()
[ "$OHNE_KUERZEL" -eq 1 ] && AUSSCHLUSS+=(--exclude=kglobalshortcutsrc)
( cd "$QUELLE" && tar cf - "${AUSSCHLUSS[@]}" . ) | tar xf - -C "$HOME" || fehler "Kopieren fehlgeschlagen."

if [ "$FENSTERREGELN" -eq 1 ]; then
    OPTIONAL="$(dirname "$QUELLE")/optional/fensterregeln"
    if [ -d "$OPTIONAL" ]; then
        info "Installiere Fensterregeln"
        ( cd "$OPTIONAL" && find . -type f ) | while IFS= read -r datei; do
            if [ -e "$HOME/$datei" ]; then
                mkdir -p "$BACKUP/$(dirname "$datei")"
                cp -a "$HOME/$datei" "$BACKUP/$datei"
            fi
        done
        ( cd "$OPTIONAL" && tar cf - . ) | tar xf - -C "$HOME" || fehler "Fensterregeln konnten nicht kopiert werden."
    else
        echo "Warnung: Ordner optional/fensterregeln nicht gefunden."
    fi
fi

info "Stelle Bildschirmeinstellungen dieses PCs wieder her"
[ -n "$SKAL_FAKTOREN" ] && kwriteconfig6 --file kdeglobals --group KScreen --key ScreenScaleFactors "$SKAL_FAKTOREN"
[ -n "$XWAYLAND_SKAL" ] && kwriteconfig6 --file kdeglobals --group KScreen --key XwaylandClientsScale "$XWAYLAND_SKAL"

info "Richte Desktop ein (Hintergrundbild, Symbole)"
AKTIVITAET="$(qdbus6 org.kde.ActivityManager /ActivityManager/Activities CurrentActivity 2>/dev/null)"
[ -z "$AKTIVITAET" ] && AKTIVITAET="$(kreadconfig6 --file kactivitymanagerdrc --group main --key currentActivity)"
sed -i -e "s#@HOME@#$HOME#g" -e "s#@AKTIVITAET@#$AKTIVITAET#g" "$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
python3 - "$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc" "$LOG_B" "$LOG_H" <<'EOF'
import json, re, sys

pfad, breite, hoehe = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
ziel = "%dx%d" % (breite, hoehe)
zeilen = open(pfad, encoding="utf-8").read().split("\n")
abschnitt = ""
angepasst = 0
for i, z in enumerate(zeilen):
    if z.startswith("["):
        abschnitt = z
    if not re.match(r"^\[Containments\]\[\d+\]\[General\]$", abschnitt):
        continue
    m = re.match(r"^positions=(.*)$", z)
    if m:
        daten = json.loads(m.group(1))
        if daten and ziel not in daten:
            quelle = next(iter(daten))
            qb, qh = (int(x) for x in quelle.split("x"))
            werte = daten[quelle]
            reihen_alt, spalten_alt = int(werte[0]), int(werte[1])
            reihen_neu = max(1, round(reihen_alt * hoehe / qh))
            spalten_neu = max(1, round(spalten_alt * breite / qb))
            neu = [str(reihen_neu), str(spalten_neu)]
            rest = werte[2:]
            for k in range(0, len(rest) - 2, 3):
                name, r, c = rest[k], int(rest[k + 1]), int(rest[k + 2])
                if r >= reihen_alt / 2:
                    r += reihen_neu - reihen_alt
                if c >= spalten_alt / 2:
                    c += spalten_neu - spalten_alt
                r = min(max(r, 0), reihen_neu - 1)
                c = min(max(c, 0), spalten_neu - 1)
                neu += [name, str(r), str(c)]
            daten[ziel] = neu
            zeilen[i] = "positions=" + json.dumps(daten, separators=(",", ":"), ensure_ascii=False)
            angepasst += 1
    if z.startswith("lastResolution="):
        zeilen[i] = "lastResolution=" + ziel
open(pfad, "w", encoding="utf-8").write("\n".join(zeilen))
if angepasst:
    print("    Symbolpositionen auf %s umgerechnet." % ziel)
else:
    print("    Symbolpositionen passen bereits zu %s." % ziel)
EOF

info "Passe Leistenhöhe an die Auflösung an"
python3 - "$HOME/.config/plasmashellrc" "$FAKTOR" <<'EOF'
import re, sys
pfad, faktor = sys.argv[1], float(sys.argv[2])
if faktor == 1.0:
    print("    Keine Anpassung nötig.")
    sys.exit(0)
zeilen = open(pfad, encoding="utf-8").read().split("\n")
abschnitt = ""
for i, z in enumerate(zeilen):
    if z.startswith("["):
        abschnitt = z
    m = re.match(r"^thickness=(\d+)$", z)
    if m and re.match(r"^\[PlasmaViews\]\[Panel \d+\]\[Defaults\]$", abschnitt):
        alt = int(m.group(1))
        neu = max(24, round(alt * faktor))
        zeilen[i] = "thickness=%d" % neu
        print("    %s: %d -> %d" % (abschnitt, alt, neu))
open(pfad, "w", encoding="utf-8").write("\n".join(zeilen))
EOF

info "Prüfe Starter in der Taskleiste"
LAUNCHER="$(sed -n 's/^launchers=//p' "$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc" | tr ',' '\n' | sed 's/^applications://' | grep '\.desktop$' | sort -u)"
for l in $LAUNCHER; do
    gefunden=0
    for d in "$HOME/.local/share/applications" /usr/share/applications /var/lib/flatpak/exports/share/applications "$HOME/.local/share/flatpak/exports/share/applications"; do
        [ -e "$d/$l" ] && gefunden=1 && break
    done
    [ "$gefunden" -eq 0 ] && echo "    Hinweis: $l ist auf diesem PC nicht installiert und erscheint nicht in der Taskleiste."
done

info "Starte Plasma-Shell neu"
nohup setsid plasmashell --replace >/dev/null 2>&1 &
sleep 3

info "Lade Farben und Fensterverhalten neu"
SCHEMA="$(kreadconfig6 --file kdeglobals --group General --key ColorScheme)"
[ -n "$SCHEMA" ] && command -v plasma-apply-colorscheme >/dev/null 2>&1 && plasma-apply-colorscheme "$SCHEMA" >/dev/null 2>&1
qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
dbus-send --session --type=signal /KGlobalSettings org.kde.KGlobalSettings.notifyChange int32:0 int32:0 >/dev/null 2>&1 || true

echo
info "Fertig. Backup der alten Einstellungen: $BACKUP"
echo "    Falls Fensterrahmen oder Symbole noch nicht passen: einmal ab- und wieder anmelden."
exit 0
