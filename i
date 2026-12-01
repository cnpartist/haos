#!/bin/bash
# Writes Home Assistant OS (generic x86-64) to this computer's internal disk.
# Run from an Ubuntu live USB:   wget -qO- cnpartist.github.io/haos/i | sudo bash
set -euo pipefail

FALLBACK_VER=18.4
DRY_RUN=${DRY_RUN:-0}

if [ "$(id -u)" -ne 0 ] && [ "$DRY_RUN" != 1 ]; then
  echo "Bitte mit sudo starten:  wget -qO- cnpartist.github.io/haos/i | sudo bash"
  exit 1
fi

ask() { local a; read -r -p "$1" a </dev/tty; echo "$a"; }

echo "=== Home Assistant OS Installer ==="
echo

# Newest release that has a generic x86-64 image (some releases are Raspberry-Pi-only)
VER=$(wget -qO- https://api.github.com/repos/home-assistant/operating-system/releases 2>/dev/null | python3 -c '
import json, sys
try:
    for r in json.load(sys.stdin):
        if r.get("prerelease") or r.get("draft"):
            continue
        if any("generic-x86-64" in a["name"] and a["name"].endswith(".img.xz") for a in r["assets"]):
            print(r["tag_name"]); break
except Exception:
    pass
' || true)
VER=${VER:-$FALLBACK_VER}
URL="https://github.com/home-assistant/operating-system/releases/download/$VER/haos_generic-x86-64-$VER.img.xz"
echo "Version: Home Assistant OS $VER"
echo

echo "Laufwerke / disks:"
lsblk -d -e7,11 -o NAME,SIZE,TRAN,MODEL
echo

# Internal disks = real disks not connected over USB (the live stick is USB)
CANDS=()
while read -r line; do
  eval "$line"
  if [ "$TYPE" = disk ] && [ "$TRAN" != usb ]; then CANDS+=("$NAME"); fi
done < <(lsblk -dnP -e7,11 -o NAME,TYPE,TRAN)

if [ ${#CANDS[@]} -eq 1 ]; then
  DISK=${CANDS[0]}
  echo "Interne Festplatte gefunden: /dev/$DISK ($(lsblk -dn -o SIZE,MODEL /dev/$DISK | xargs))"
else
  echo "Konnte die interne Festplatte nicht eindeutig erkennen (${#CANDS[@]} Kandidaten)."
  DISK=$(ask "Name der Ziel-Festplatte eingeben (z.B. sda): ")
  DISK=${DISK#/dev/}
  [ -b "/dev/$DISK" ] || { echo "/dev/$DISK gibt es nicht. Abbruch."; exit 1; }
fi

echo
echo "ACHTUNG: Alles auf /dev/$DISK wird geloescht (Windows, Dateien, alles)."
CONFIRM=$(ask "Zum Fortfahren JA eingeben: ")
[ "$CONFIRM" = JA ] || { echo "Abgebrochen, nichts wurde veraendert."; exit 1; }

if [ "$DRY_RUN" = 1 ]; then
  echo "[DRY_RUN] would run: wget $URL | xzcat | dd of=/dev/$DISK"
  exit 0
fi

# Unmount anything mounted from the target disk
for p in $(lsblk -ln -o NAME "/dev/$DISK" | tail -n +2); do umount "/dev/$p" 2>/dev/null || true; done

echo
echo "Lade herunter und schreibe auf /dev/$DISK (ca. 5-15 Minuten) ..."
wget -qO- --show-progress "$URL" | xzcat | dd of="/dev/$DISK" bs=4M conv=fsync status=none
sync

echo
echo "=== FERTIG ==="
echo "1. Rechner herunterfahren"
echo "2. USB-Stick abziehen"
echo "3. Wieder einschalten. Erster Start dauert 10-20 Minuten."
echo "4. Dann im Browser: http://homeassistant.local:8123"
