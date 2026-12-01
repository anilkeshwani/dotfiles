#!/usr/bin/env bash
# Claude Code SessionStart/SessionEnd hook: tint the background of the Ghostty
# terminal running this session. Opt-in: does nothing unless CLAUDE_TINT is set
# (`claude-tint` in ~/.functions sets it). CLAUDE_TINT='#rrggbb' picks the color;
# any other value derives it from the session ID, so a resumed session gets its
# color back. SessionEnd restores the theme background.
#
# Hooks run without a controlling terminal and `terminalSequence` rejects OSC 11,
# so the script finds the nearest ancestor process that owns a tty and writes the
# escape sequence to that device directly. See docs/ghostty-claude-session-tint.md.

set -u

input=$(cat)
[[ -n ${CLAUDE_TINT:-} ]] || exit 0
[[ ${TERM_PROGRAM:-} == ghostty ]] || exit 0

event=$(jq -r '.hook_event_name // empty' <<<"$input")
session_id=$(jq -r '.session_id // empty' <<<"$input")

tty=""
pid=$PPID
for _ in 1 2 3 4 5 6 7 8; do
  t=$(ps -o tty= -p "$pid" 2>/dev/null | tr -d ' ')
  if [[ -n $t && $t != "??" ]]; then
    tty=/dev/$t
    break
  fi
  pid=$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d ' ')
  [[ -n $pid && $pid -gt 1 ]] || break
done
[[ -n $tty && -w $tty ]] || exit 0

if [[ $event == SessionEnd ]]; then
  printf '\033]111\007' >"$tty"
  exit 0
fi

# Eight hues, dark enough (or light enough) to keep text contrast.
if [[ $(defaults read -g AppleInterfaceStyle 2>/dev/null) == Dark ]]; then
  palette=('#3a2222' '#3a2c18' '#32321a' '#1d3523' '#173434' '#1c2a44' '#2e2244' '#3c1f36')
else
  palette=('#fbe3e0' '#fcebd3' '#f5f1cc' '#dff2de' '#d9f0ee' '#dfe8fa' '#ebe1fa' '#f8e0ef')
fi

if [[ $CLAUDE_TINT =~ ^#[0-9A-Fa-f]{6}$ ]]; then
  color=$CLAUDE_TINT
else
  n=$(printf '%s' "$session_id" | cksum | cut -d' ' -f1)
  color=${palette[n % ${#palette[@]}]}
fi
printf '\033]11;%s\007' "$color" >"$tty"
exit 0
