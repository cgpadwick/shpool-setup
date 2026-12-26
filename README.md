# shpool setup

Installs [shpool](https://github.com/shell-pool/shpool) with settings that work with Claude Code.
Needs Linux (x86_64 or aarch64), systemd, bash and curl.

    ./install.sh

| File | Purpose |
|---|---|
| `config.toml` | Uses the `vterm` engine, so `Ctrl-Space` then `Ctrl-q` detaches while Claude Code is running. |
| `shpool.bash` | Added to `~/.bashrc`. Turns off mouse reporting and other terminal modes after a detach. |
| `shpool.service`, `shpool.socket` | Run shpool as a systemd user service. |

To update shpool, change `VERSION` and both checksums in `install.sh`, then run it again.
