#!/bin/sh
# Installeert de browserterminal: ttyd, de eigen pagina (viewport-tag + webapp uit pwa.html), de
# ttyd-wrapper en het projectmenu. Gebruikt door claude-web/Dockerfile en, in één container
# (docker-compose.single.yml), door claude-code/Dockerfile. Argument: map met pwa.html, icon.png
# en claude-menu.sh (mag alleen-lezen zijn).
set -eu
src=${1:?gebruik: install-ttyd.sh <map>}

# fzf voor het menu, git voor 'Nieuw project aanmaken', perl om de pagina samen te voegen
need=""
for p in fzf git perl curl; do command -v "$p" >/dev/null || need="$need $p"; done
if [ -n "$need" ]; then
  apt-get update && apt-get install -y --no-install-recommends ca-certificates $need
  rm -rf /var/lib/apt/lists/*
fi

# ttyd: terminal in de browser
curl -fsSL https://github.com/tsl0922/ttyd/releases/download/1.7.7/ttyd.x86_64 -o /usr/local/lib/ttyd
chmod +x /usr/local/lib/ttyd

# De ingebouwde pagina van ttyd mist een viewport-tag. Een telefoon toont hem dan als verkleinde
# desktoppagina: piepkleine tekst en evenveel kolommen als op een laptop. Haal die pagina op,
# voeg de tag toe en daarnaast pwa.html: icoon, app-modus voor het beginscherm, toetsenbalk en
# opnieuw verbinden.
tmp=$(mktemp -d)
cp "$src/pwa.html" "$tmp/pwa.html"
/usr/local/lib/ttyd -p 7999 -i lo true & P=$!
curl -fsS --compressed --retry 10 --retry-connrefused --retry-delay 1 \
  http://127.0.0.1:7999/ -o /usr/local/share/ttyd-index.html
kill $P
sed -i 's|<head>|<head><meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">|' \
  /usr/local/share/ttyd-index.html
sed -i "s|__ICON__|$(base64 -w0 "$src/icon.png")|" "$tmp/pwa.html"
PWA="$tmp/pwa.html" perl -0pi -e 'BEGIN { local $/; open F, "<", $ENV{PWA} or die; $p = <F> } s|</head>|$p</head>|' \
  /usr/local/share/ttyd-index.html
grep -q 'name="viewport"' /usr/local/share/ttyd-index.html
grep -q 'id = "keybar"' /usr/local/share/ttyd-index.html
rm -rf "$tmp"

# Laat 'ttyd' (een wrapper) die pagina altijd gebruiken. Zo werkt ook een eigen 'command:' in
# docker-compose zonder aanpassing. De wrapper zet ook -a aan, zodat de pagina na het opnieuw
# verbinden de open sessie aan het menu kan meegeven (?arg=<sessie>), en een vaste titel
# (titleFixed). disableLeaveAlert haalt de vraag "Close terminal?" weg bij herladen of sluiten:
# tmux draait door, er gaat niets verloren.
printf '#!/bin/sh\nexec /usr/local/lib/ttyd -I /usr/local/share/ttyd-index.html -a -t titleFixed=Claude -t disableLeaveAlert=true "$@"\n' \
  > /usr/local/bin/ttyd
chmod +x /usr/local/bin/ttyd

cp "$src/claude-menu.sh" /usr/local/bin/claude-menu.sh
chmod +x /usr/local/bin/claude-menu.sh
