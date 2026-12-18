# KDE-Desktop_Layout

Mein KDE-Plasma-6-Desktop zum Übertragen auf andere PCs: Taskleiste (Dock unten), obere Leiste, Farbschema und Plasma-Design. Ein Befehl, danach sieht alles gleich aus.

## Vorschau

Obere Leiste (Systemabschnitt und Uhr, schwebend, blendet sich automatisch aus):

![Obere Leiste](docs/top-leiste.png)

Taskleiste unten (schwebendes Dock mit angepinnten Programmen, blendet sich automatisch aus):

![Dock](docs/dock.png)

Farbschema **Aurora Midnight**:

![Farbschema](docs/farben.png)

Die Bilder sind Ausschnitte der beiden Leisten. Im Dock sind nur die angepinnten Starter zu sehen, laufende Programme erscheinen dort zusätzlich mit Markierung.

## Installation

Voraussetzung: KDE Plasma 6 (getestet unter CachyOS, Wayland).

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/leon-pitzer/KDE-Desktop_Layout/main/install.sh)
```

Oder mit Klon des Repos:

```bash
git clone https://github.com/leon-pitzer/KDE-Desktop_Layout.git
cd KDE-Desktop_Layout
bash install.sh
```

Optionen:

| Option | Wirkung |
| --- | --- |
| `--trockenlauf` | Zeigt nur Bildschirm, Anpassungen und fehlende Pakete. Ändert nichts. |
| `--fensterregeln` | Installiert zusätzlich die KWin-Fensterregeln aus `optional/fensterregeln`. |
| `--ohne-kuerzel` | Übernimmt die Tastenkürzel nicht. |
| `--ja` | Beantwortet die Rückfrage automatisch mit "ja". |

## Was das Skript macht

1. Erkennt Auflösung und Skalierung des Hauptbildschirms und passt die Höhe der Leisten daran an (Bezug: 1920x1080 bei Skalierung 1).
2. Installiert fehlende Pakete automatisch: `papirus-icon-theme` und `plasma6-applets-panel-colorizer` (AUR, nötig für die Leistenfarben). Für das AUR-Paket nutzt es `paru`, `yay` oder zur Not `git` und `makepkg`.
3. Legt ein Backup aller überschriebenen Dateien in `~/plasma-backup-<Datum>` an.
4. Beendet Plasma, kopiert die Einstellungen aus [`files/`](files), startet Plasma neu und lädt Farben neu.
5. Setzt das Hintergrundbild (liegt danach in `~/.local/share/wallpapers`) und die Anordnung der Desktop-Symbole. Die Symbolpositionen werden auf die Auflösung des Ziel-PCs umgerechnet, Symbole am rechten oder unteren Rand bleiben dort.
6. Behält die Monitor-Skalierung des jeweiligen PCs bei.

## Enthalten

- Leisten und Widgets: `plasma-org.kde.plasma.desktop-appletsrc`, `plasmashellrc`
- Farben und Design: `kdeglobals`, `plasmarc`, Farbschema Aurora Midnight, Plasma-Design Aurora Glass
- GTK-Anwendungen im gleichen Stil: `gtk-3.0`, `gtk-4.0`
- Hintergrundbild und Desktop-Einstellungen (Symbolgröße, Sortierung, Positionen)
- Tastenkürzel: `kglobalshortcutsrc`
- Optional: KWin-Fensterregeln (`--fensterregeln`)

## Bewusst nicht enthalten

- Die Dateien und Ordner auf dem Desktop selbst. Übernommen wird nur, wo ihre Symbole liegen. Symbole erscheinen erst, wenn es die Einträge auch auf dem Ziel-PC gibt.
- Bildschirmauflösung, Skalierung, Kachel-Layouts und virtuelle Desktops (gerätespezifisch)

## Zurücksetzen

Das Backup liegt in `~/plasma-backup-<Datum>`. Zum Zurückspielen Plasma beenden (`kquitapp6 plasmashell`), die Dateien aus dem Backup nach `~` kopieren und `plasmashell --replace` starten.

## Hinweise

- Starter in der Taskleiste, die auf dem Ziel-PC nicht installiert sind, werden nicht angezeigt. Das Skript nennt sie am Ende.
- Fensterregeln: `optional/fensterregeln/.config/kwinrulesrc` ist aktuell leer, weil es keine eigenen Regeln gibt. Eigene Regeln einfach aus `~/.config/kwinrulesrc` dorthin kopieren.
- Nach der Installation einmal ab- und wieder anmelden, falls Fensterrahmen oder Symbole noch nicht passen.
- Das Plasma-Design Aurora Glass basiert auf dem Ant-Theme von EliverLara (GPLv3).
