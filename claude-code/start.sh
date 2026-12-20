#!/usr/bin/env bash
# Start van de container. Met REMOTE_CONTROL=1 draait 'claude remote-control' in tmux-sessie 'rc',
# zodat je vanaf claude.ai/code of de Claude-app gesprekken in deze container start en volgt.
# De sessie staat ook in het menu en de tabbalk van claude-web; daar zie je wat Remote Control doet.

# In tmux: Remote Control steeds opnieuw starten als het stopt (geen netwerk, nog niet ingelogd)
if [ "${1:-}" = "__rc" ]; then
  while :; do
    # REMOTE_CONTROL_ARGS bewust zonder aanhalingstekens: meerdere opties, bv. "--permission-mode auto"
    # shellcheck disable=SC2086
    claude remote-control --name "${REMOTE_CONTROL_NAME:-claude-code}" ${REMOTE_CONTROL_ARGS:-}
    rc=$?
    echo
    echo "Remote Control is gestopt (code $rc). Over 30 seconden start het opnieuw; Ctrl-c om te stoppen."
    sleep 30 || exit
  done
fi

# Eén container (docker-compose.single.yml, WEB=1): browserterminal met projectmenu op poort 7681.
# Zonder WEB_USER/WEB_PASSWORD start hij alleen met WEB_NO_LOGIN=1, voor achter een proxy die de
# login doet. WEB_ARGS gaat mee naar ttyd, bv. -O (alleen websockets van dezelfde origin).
if [ "${WEB:-0}" = "1" ]; then
  if ! command -v ttyd >/dev/null; then
    echo "WEB=1, maar ttyd zit niet in het image: bouw met docker-compose.single.yml" >&2
  elif [ -z "${WEB_USER:-}" ] && [ "${WEB_NO_LOGIN:-0}" != "1" ]; then
    echo "Browserterminal niet gestart: zet WEB_USER en WEB_PASSWORD, of WEB_NO_LOGIN=1 achter een proxy met login" >&2
  else
    login=()
    [ -n "${WEB_USER:-}" ] && login=(-c "$WEB_USER:${WEB_PASSWORD:?zet WEB_PASSWORD}")
    (
      # WEB_ARGS bewust zonder aanhalingstekens: meerdere opties
      # shellcheck disable=SC2086
      while :; do
        CLAUDE_CONTAINER="" ttyd -W -p 7681 "${login[@]}" ${WEB_ARGS:-} /usr/local/bin/claude-menu.sh
        echo "ttyd is gestopt (code $?), over 5 seconden opnieuw" >&2
        sleep 5
      done
    ) &
  fi
fi

if [ "${REMOTE_CONTROL:-0}" = "1" ]; then
  tmux -u new-session -d -s rc -c "${REMOTE_CONTROL_DIR:-/workspace}" "$0 __rc" \
    || echo "Remote Control niet gestart: tmux-sessie 'rc' lukt niet" >&2
fi

exec sleep infinity
