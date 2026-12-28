# claude-statusline

Configure your Claude Code statusline to show model, context usage, prompt cache status, rate limits, git branch, session time, and more

![demo](https://raw.githubusercontent.com/steny138/claude-statusline/main/.github/demo.png)

## Features

- **Prompt cache status** — `🔥 HH:MM` shows when the cached prefix expires; a red `❄︎ cold` means the cache is cold and the next prompt re-processes the whole context. Claude Code re-runs the script at the expiry time, so the switch happens on its own.
- **Compact mode** — terminals narrower than 100 columns or shorter than 25 lines get a single line: shortened model name, no branch name (dirty marker kept), and `5h` / `7d` percentages instead of bars.
- **Rate limits** — 5-hour and 7-day usage bars with reset times (24-hour clock). Hidden when you use an API key or a custom endpoint, where subscription limits don't apply.

## Install

Run the command below to set it up

```bash
npx @stenyliu/claude-statusline
```

It backups your old status line if any and copies the status line script to `~/.claude/statusline.sh` and configures your Claude Code settings.

## Requirements

- [jq](https://jqlang.github.io/jq/) — for parsing JSON
- git — for branch info

> **Note:** Rate limit data (5-hour and 7-day windows) is read directly from the native `rate_limits` field provided by Claude Code v2.1.80+. No OAuth token or extra API calls required. The prompt cache status needs the `prompt_cache` field from Claude Code v2.1.251+; older versions simply don't show it.

On macOS:

```bash
brew install jq
```

## Uninstall

```bash
npx @stenyliu/claude-statusline --uninstall
```

If you had a previous statusline, it restores it from the backup. Otherwise it removes the script and cleans up your settings.

## Credits

Forked from [kamranahmedse/claude-statusline](https://github.com/kamranahmedse/claude-statusline).

## License

MIT
