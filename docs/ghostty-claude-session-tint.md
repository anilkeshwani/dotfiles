# Tinted Ghostty windows for Claude Code sessions

`claude-tint` starts Claude Code in a Ghostty terminal with its own background color, so several open sessions are easy to tell apart. Plain `claude` is unchanged.

```bash
claude-tint                        # color derived from the session ID
claude-tint --resume               # a resumed session gets the same color back
CLAUDE_TINT='#2e2244' claude       # pick the color yourself
CLAUDE_TINT=1 claude-extra         # works with any launcher, including the extra seat
```

The tint covers the tab or split running Claude. On macOS it also covers the titlebar, because Ghostty's default `macos-titlebar-style = transparent` repaints the titlebar when a terminal at the top of the window changes its background. The theme background comes back when the session ends.

## Files

| File | Role |
|---|---|
| `home/.claude/hooks/ghostty_session_tint.sh` | The hook script that sets and resets the background |
| `home/.claude/settings.json` | Registers the script for `SessionStart` (all sources) and `SessionEnd` |
| `home/.functions` | Defines `claude-tint`, which sets `CLAUDE_TINT` for one `claude` run |

The hook is registered for every session, but the script exits at once unless `CLAUDE_TINT` is set and `TERM_PROGRAM` is `ghostty`. Sessions over ssh, on bigboss or in other terminals are never touched.

## How it works

Ghostty accepts OSC 11 (`ESC ] 11 ; #rrggbb BEL`) to change a terminal's default background at runtime, and OSC 111 to restore the configured one. Claude Code's TUI draws most cells with the default background, so the whole session takes the color.

Claude Code hooks can't send OSC 11 through supported channels:

- Command hooks run in their own session without a controlling terminal, so `/dev/tty` doesn't open.
- The `terminalSequence` hook output field lets Claude Code write a sequence on the hook's behalf, but it accepts only OSC 0/1/2 (titles), 9/99/777 (notifications) and BEL. A value containing anything else, OSC 11 included, is ignored.

A process without a controlling terminal can still open a terminal device by its path, such as `/dev/ttys004`, because that is an ordinary file open checked against file permissions. The script relies on this:

1. It reads the hook's JSON input from stdin for `hook_event_name` and `session_id`.
2. It walks up the process tree from its parent until it finds a process whose `ps -o tty=` is a real terminal. That process is Claude Code itself, which still owns the Ghostty terminal it was started in.
3. On `SessionStart`, it writes OSC 11 to that device. With `CLAUDE_TINT='#rrggbb'` it uses that color. Otherwise it hashes the session ID with `cksum` and picks one of eight tints, from a dark set or a light set depending on macOS appearance (`defaults read -g AppleInterfaceStyle`). The same session ID always maps to the same tint.
4. On `SessionEnd`, it writes OSC 111.

`CLAUDE_TINT` reaches the hook because hooks inherit Claude Code's environment, which `claude-tint` sets with an assignment prefix.

## Limits

- `/clear` and forks start a session with a new ID, so they get a new color. The `SessionStart` hook fires for them too.
- Eight tints means two sessions can share a color. Use `CLAUDE_TINT='#rrggbb'` when two sessions must differ.
- The palette follows macOS appearance at session start. Switching between light and dark mid-session keeps the old tint until the next session.
- If Claude Code crashes without running `SessionEnd`, the tint stays until the terminal closes or you run `printf '\e]111\a'`.
- Inside tmux, OSC 11 needs `set -g allow-passthrough on`, and the script would find tmux's pane device. This setup hasn't been tried with tmux.
- The hook writes to the terminal while Claude Code is also writing to it. The sequence is a single short write and short tests showed no corruption, but Claude Code doesn't guarantee ordering for it.

## Things checked and ruled out

- Ghostty 1.4 has no per-tab or per-window color setting on macOS. `window-titlebar-background` works only on Linux (GTK), and its AppleScript dictionary exposes titles but no colors.
- Claude Code's `/color` command colors only the prompt bar inside the app, for the current session, with no setting or flag to apply it at launch. It can be combined with the tint.
- A shell wrapper that sends OSC 11 before starting `claude` works, but it runs before the session ID exists, so a resumed session can't get its color back.

## References

- [Claude Code hooks reference](https://code.claude.com/docs/en/hooks): `terminalSequence`, no controlling terminal for hooks, `SessionStart` input fields
- [Claude Code commands](https://code.claude.com/docs/en/commands): `/color`
- [Ghostty 1.4.0 release notes](https://ghostty.org/docs/install/release-notes/1-4-0)
- `ghostty +show-config --default --docs`: `macos-titlebar-style` and `window-titlebar-background` descriptions
