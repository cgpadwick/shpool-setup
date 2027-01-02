# shpool setup

Installs [shpool](https://github.com/shell-pool/shpool) with settings that work with Claude Code.
Needs Linux (x86_64 or aarch64), systemd, bash and curl.

    ./install.sh

The script asks before each change. Pressing Enter means no. To make every change without
being asked, run `./install.sh --yes`.

If shpool is already installed somewhere other than `~/.local/bin` (for example by cargo or
a package manager), the script leaves that program and its service alone, and offers only the
config file and the bash function.

Changes to the config file apply after shpool restarts, which ends all open sessions:

    systemctl --user restart shpool

| File | Purpose |
|---|---|
| `config.toml` | Uses the `vterm` engine, so `Ctrl-Space` then `Ctrl-q` detaches while Claude Code is running. If you already have a config file, the script offers to add this setting and keeps the rest, including your own detach keys. |
| `shpool.bash` | Added to `~/.bashrc`. Turns off mouse reporting and other terminal modes after a detach. |
| `shpool.service`, `shpool.socket` | Run shpool as a systemd user service. |

To update shpool, change `VERSION` and both checksums in `install.sh`, then run it again.
