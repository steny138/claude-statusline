# claude-statusline

Configure your Claude Code statusline to show model, context usage, rate limits, git branch, session time, and more

![demo](./.github/demo.png)

## Install

Run the command below to set it up

```bash
npx @stenyliu/claude-statusline
```

It backups your old status line if any and copies the status line script to `~/.claude/statusline.sh` and configures your Claude Code settings.

## Requirements

- [jq](https://jqlang.github.io/jq/) — for parsing JSON
- git — for branch info

> **Note:** Rate limit data (5-hour and 7-day windows) is read directly from the native `rate_limits` field provided by Claude Code v2.1.80+. No OAuth token or extra API calls required.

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
