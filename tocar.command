#!/bin/bash
# Orquesta de Laptops: doble clic en Mac para abrir la app.
cd "$(dirname "$0")"

CHUCK="$(command -v chuck)"
[ -z "$CHUCK" ] && [ -x /usr/local/bin/chuck ] && CHUCK=/usr/local/bin/chuck
[ -z "$CHUCK" ] && [ -x /opt/homebrew/bin/chuck ] && CHUCK=/opt/homebrew/bin/chuck
if [ -z "$CHUCK" ]; then
  echo "No encontre ChucK. Instalalo desde https://chuck.stanford.edu/release/ y vuelve a abrir este archivo."
  read -n 1 -s -r -p "Presiona una tecla para cerrar"
  exit 1
fi

# IP de este Mac en la red (Wi-Fi o cable)
MIIP="$(ipconfig getifaddr en0 2>/dev/null)"
[ -z "$MIIP" ] && MIIP="$(ipconfig getifaddr en1 2>/dev/null)"
[ -z "$MIIP" ] && MIIP="127.0.0.1"
echo "Tu IP en la red: $MIIP"

# --bufsize:512 (2026-12-09): con 256 los Mac más lentos no alcanzaban (estática). Son ~5 ms más; los bloques suenan igual en su segundo exacto.
"$CHUCK" --bufsize:512 "app.ck:$MIIP" || read -n 1 -s -r -p "Hubo un error. Presiona una tecla para cerrar"
