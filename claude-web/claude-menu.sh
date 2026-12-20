#!/usr/bin/env bash
# Projectmenu voor de browserterminal (ttyd). Draait in claude-web en start Claude in de
# claude-code-container, altijd binnen tmux: één tmux-sessie per project, één venster per gesprek.
# Browser dicht = alleen loskoppelen; Claude draait door en je koppelt later weer aan.
# In één container (docker-compose.single.yml) is CLAUDE_CONTAINER leeg: dan draait alles hier zelf.
set -uo pipefail
WS="/workspace"
CODE="${CLAUDE_CONTAINER-claude-code}"

if [ -n "$CODE" ]; then
  code()    { docker exec "$CODE" "$@"; }
  code_it() { docker exec -it "$CODE" "$@"; }
else
  code()    { "$@"; }
  code_it() { "$@"; }
fi

# tmux-sessienaam voor een projectmap (tmux staat geen . en : toe)
session_name() {
  local rel="${1#"$WS"}"; rel="${rel#/}"
  [ -z "$rel" ] && rel="root"
  printf '%s' "$rel" | tr '/.:' '___'
}
has_session()  { code tmux has-session -t "=$1" 2>/dev/null; }
running_list() { code tmux list-sessions -F '#{session_name}' 2>/dev/null; }

# Koppel aan sessie $1, optioneel met venster $2 (@<id>) vooraan. Elk tabblad krijgt een eigen
# sessie in de groep van het project ("<sessie>+<pid>"): die deelt de vensters, maar heeft een eigen
# actief venster. Zo staan in twee tabbladen twee gesprekken van hetzelfde project open, zonder dat
# wisselen in het ene tabblad ook het andere omzet. Bij loskoppelen verdwijnt die sessie weer.
# tmux zet de venstertitel op "tmux:<sessie>.<venster>". Zo weet de webapp (pwa.html) welk gesprek
# open is; na het opnieuw verbinden start die het menu daarmee (?arg=) en koppelt het direct aan.
attach() {
  local s="$1" w="${2:-}" sel=()
  VIEW="$1+$$"
  [ -n "$w" ] && sel=(\; select-window -t ":$w")
  printf '\033]0;tmux:%s\007' "$s${w:+.${w#@}}"
  code tmux kill-session -t "=$VIEW" 2>/dev/null
  code_it tmux -u new-session -t "=$s" -s "$VIEW" \
      \; set-option destroy-unattached on \
      \; set-option set-titles on \
      \; set-option set-titles-string "tmux:$s.#{s/@//:window_id}" \
      \; set-option status-left "" \
      \; set-option status-right "%H:%M" \
      "${sel[@]}" \
    || { echo "Sessie '$s' is al gestopt."; sleep 2; }
  VIEW=""
  printf '\033]0;menu\007'
}

# Tabblad dicht of verbinding weg: ttyd stuurt het menu SIGHUP. De tmux-client in claude-code stopt
# dan niet vanzelf (docker exec laat hem doorlopen), dus ruim de sessie van dit tabblad zelf op.
VIEW="" POLLER=""
cleanup() {
  [ -n "$POLLER" ] && kill "$POLLER" 2>/dev/null
  [ -n "$VIEW" ] && code tmux kill-session -t "=$VIEW" 2>/dev/null
  VIEW=""
}
trap cleanup EXIT
trap 'exit 0' HUP TERM

# Start claude (met extra argumenten) in een nieuw venster van de projectsessie en koppel aan
launch() {
  local dir="$1" args="${2:-}" s w=""
  s="$(session_name "$dir")"
  if has_session "$s"; then
    # -d: andere tabbladen blijven bij hun eigen gesprek
    w=$(code tmux new-window -d -P -F '#{window_id}' -t "=$s:" -c "$dir" bash -lc "claude $args")
  else
    code tmux new-session -d -s "$s" -c "$dir" bash -lc "claude $args"
  fi
  attach "$s" "$w"
}

open_shell() {
  has_session main || code tmux new-session -d -s main -c "$1"
  attach main
}

# Smal scherm (telefoon): genummerde lijst in plaats van fzf, want op een telefoon-
# toetsenbord ontbreken de pijltjes. MENU_STYLE=nummers of fzf dwingt een van beide af.
use_numbers() {
  case "${MENU_STYLE:-auto}" in
    nummers) return 0 ;;
    fzf)     return 1 ;;
  esac
  local cols
  cols=$(stty size 2>/dev/null | cut -d' ' -f2)
  [ "${cols:-80}" -lt 60 ]
}

# Laat een keuze maken uit de items en geef het gekozen item terug (leeg = niets gekozen,
# status 2 = verbinding weg). Gebruik: pick <prompt> <fzf-hoogte> <fzf-kopregel> <item>...
pick() {
  local prompt="$1" height="$2" header="$3" i=1 item n
  shift 3
  if use_numbers; then
    clear >&2
    printf '%s\n%s\n\n' "Tik op een keuze, of typ een nummer en Enter" \
      "Terug naar dit menu: ☰ onderin of pagina herladen" >&2
    for item in "$@"; do
      # Diep pad inkorten tot de laatste map, anders loopt de regel door op een telefoon
      local icon="${item%% *}" rest="${item#* }"
      [[ "$rest" == */* && "$rest" != *" "* ]] && item="$icon …/${rest##*/}"
      printf '%2d  %s\n' "$i" "$item" >&2
      i=$((i + 1))
    done
    printf '\n' >&2
    read -rp "$prompt" n || return 2
    [[ "$n" =~ ^[0-9]+$ ]] && [ "$n" -ge 1 ] && [ "$n" -le $# ] && printf '%s' "${!n}"
    return 0
  fi
  local opts=(--prompt "$prompt" --height="$height" --reverse --border)
  [ -n "$header" ] && opts+=(--header "$header")
  printf '%s\n' "$@" | fzf "${opts[@]}"
}

find_repos() {
  find "$WS" -type d -name node_modules -prune -o \
             -type d -name vendor -prune -o \
             -type d -name .git -print 2>/dev/null \
    | sed 's:/\.git$::' | sort
}

new_project() {
  local name dir
  printf '\n'
  read -rp "Naam nieuw project (a-z, 0-9, - _): " name
  name="$(printf '%s' "$name" | tr -cd 'A-Za-z0-9._-')"
  [ -z "$name" ] && { echo "Ongeldige naam."; sleep 1; return; }
  dir="$WS/$name"
  [ -e "$dir" ] && { echo "Bestaat al: $dir"; sleep 1; return; }
  mkdir -p "$dir" && git -C "$dir" init -q
  echo "Aangemaakt: $dir"; sleep 1
  launch "$dir" ""
}

action_menu() {
  local dir="$1" s act items=()
  s="$(session_name "$dir")"
  if has_session "$s"; then
    items+=("🔗 Open lopende sessie" "✨ Extra gesprek (nieuw venster)" "📜 Kies een eerder gesprek (nieuw venster)")
  else
    items+=("▶ Verdergaan (laatste gesprek)" "✨ Nieuwe sessie" "📜 Kies een eerder gesprek")
  fi
  items+=("↩ Terug")
  act=$(pick "Actie voor $(basename "$dir") > " 45% "" "${items[@]}") || { [ $? -eq 2 ] && exit 0; }
  case "$act" in
    "🔗"*) attach "$s" ;;
    "▶"*)  launch "$dir" "--continue" ;;
    "✨"*) launch "$dir" "" ;;
    "📜"*) launch "$dir" "--resume" ;;
    *) : ;;
  esac
}

# Lijstmodus voor de tabbalk van de webapp (pwa.html opent een tweede verbinding met ?arg=__lijst).
# Stuurt de open gesprekken als regels "<sessie>\t<venster>\t<project>\t<titel>", afgesloten met
# ".", en opnieuw zodra er iets verandert. De sessies per tabblad (<sessie>+<pid>) tellen niet
# mee: die tonen dezelfde vensters. Leest opdrachten van de pagina: "sluit <sessie> <venster>".
lijst_modus() {
  stty -echo 2>/dev/null
  (
    prev="-"
    while :; do
      cur=$(code tmux list-windows -a \
              -F "#{session_name}"$'\t'"#{window_id}"$'\t'"#{b:session_path}"$'\t'"#{pane_title}" 2>/dev/null \
            | awk -F'\t' '$1 !~ /\+/')
      [ "$cur" != "$prev" ] && printf '%s\n.\n' "$cur"
      prev="$cur"
      sleep 2
    done
  ) &
  POLLER=$!
  # Op de voorgrond: een achtergrondproces krijgt van bash /dev/null als invoer
  while read -r cmd s w; do
    [ "$cmd" = sluit ] && [[ "$s" =~ ^[A-Za-z0-9_-]+$ && "$w" =~ ^@[0-9]+$ ]] \
      && code tmux kill-window -t "=$s:$w" 2>/dev/null
  done
}
[ "${1:-}" = "__lijst" ] && { lijst_modus; exit 0; }

# Meegegeven sessie (via de URL, ttyd -a, "<sessie>" of "<sessie>.<venster>"): direct aankoppelen
# als die nog draait, en aan hetzelfde venster als dat er nog is
if [[ "${1:-}" =~ ^([A-Za-z0-9_-]+)(\.([0-9]+))?$ ]]; then
  s="${BASH_REMATCH[1]}" w="${BASH_REMATCH[3]:+@${BASH_REMATCH[3]}}"
  if has_session "$s"; then
    [ -n "$w" ] && ! code tmux list-windows -t "=$s" -F '#{window_id}' | grep -qx "$w" && w=""
    attach "$s" "$w"
  fi
fi

while true; do
  declare -A MAP=()
  items=()
  running=" $(running_list | tr '\n' ' ') "
  while IFS= read -r d; do
    [ -z "$d" ] && continue
    rel="${d#"$WS"/}"
    [ "$d" = "$WS" ] && rel="(root)"
    icon="📁"
    [[ "$running" == *" $(session_name "$d") "* ]] && icon="🟢"
    label="$icon $rel"
    items+=("$label")
    MAP["$label"]="$d"
  done < <(find_repos)

  items+=("➕ Nieuw project aanmaken")
  items+=("🐚 Shell (/workspace)")
  items+=("⏻ Sluiten")

  sel=$(pick "Kies een project > " 70% \
    "Enter=kiezen · typ om te zoeken · 🟢=draait · in sessie: Ctrl-b d = terug naar menu" \
    "${items[@]}") || { [ $? -eq 2 ] && exit 0; }
  [ -z "${sel:-}" ] && continue

  case "$sel" in
    "➕"*)  new_project ;;
    "🐚"*) open_shell "$WS" ;;
    "⏻"*)  clear; echo "Tot ziens!"; exit 0 ;;
    *) dir="${MAP[$sel]:-}"; [ -n "$dir" ] && action_menu "$dir" ;;
  esac
  unset MAP
done
