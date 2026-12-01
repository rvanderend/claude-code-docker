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

if [ "${REMOTE_CONTROL:-0}" = "1" ]; then
  tmux -u new-session -d -s rc -c "${REMOTE_CONTROL_DIR:-/workspace}" "$0 __rc" \
    || echo "Remote Control niet gestart: tmux-sessie 'rc' lukt niet" >&2
fi

exec sleep infinity
