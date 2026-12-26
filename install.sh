#!/usr/bin/env bash
# Install shpool on a Linux machine that uses systemd and bash. Safe to re-run.
# It never restarts a running shpool, because that would end open sessions.
set -euo pipefail

VERSION=0.11.8
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
bin=$HOME/.local/bin/shpool
conf=$HOME/.config/shpool/config.toml
units=$HOME/.config/systemd/user

case "$(uname -s)-$(uname -m)" in
    Linux-x86_64)  arch=x86_64  sha=ce942671d5ee778dc99cbd2c2592192d9378bf71779eac704d775692ee4aeae6 ;;
    Linux-aarch64) arch=aarch64 sha=2327fb5e599633812c3af83547f0e9aec58c816ccf1389c9fb54ef76df58cba9 ;;
    *) echo "Unsupported system: $(uname -sm)" >&2; exit 1 ;;
esac

# 1. The program
if [[ "$("$bin" version 2>/dev/null || true)" == "shpool $VERSION" ]]; then
    echo "shpool $VERSION is already installed"
else
    tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
    curl -fsSL -o "$tmp/shpool.tar.gz" \
        "https://github.com/shell-pool/shpool/releases/download/v$VERSION/shpool-$arch-unknown-linux-gnu.tar.gz"
    echo "$sha  $tmp/shpool.tar.gz" | sha256sum -c --quiet -
    tar -xzf "$tmp/shpool.tar.gz" -C "$tmp" shpool
    "$tmp/shpool" version >/dev/null
    mkdir -p "$(dirname "$bin")"
    install -m755 "$tmp/shpool" "$bin"
    echo "Installed shpool $VERSION to $bin"
fi

# 2. The config file (an existing one is left alone)
if [[ ! -e $conf ]]; then
    install -Dm644 "$here/config.toml" "$conf"
    echo "Created $conf"
elif ! grep -Eq '^[[:space:]]*session_restore_engine[[:space:]]*=[[:space:]]*"vterm"' "$conf"; then
    echo "WARNING: $conf exists and was not changed. Add this line above any [section]:"
    echo '  session_restore_engine = "vterm"'
fi

# 3. The bash function
if grep -Eq '^[[:space:]]*shpool\(\)' "$HOME/.bashrc" 2>/dev/null; then
    echo "$HOME/.bashrc already defines the shpool function"
else
    { echo; cat "$here/shpool.bash"; } >> "$HOME/.bashrc"
    echo "Added the shpool function to $HOME/.bashrc"
fi

# 4. The systemd user service
install -Dm644 "$here/shpool.service" "$units/shpool.service"
install -Dm644 "$here/shpool.socket" "$units/shpool.socket"
systemctl --user daemon-reload
systemctl --user enable --now shpool.socket shpool.service
loginctl enable-linger || echo "WARNING: run this so sessions survive logout: sudo loginctl enable-linger $USER"

echo "Done. Open a new login shell, then run: shpool attach main"
echo "If shpool was already running, it uses changes only after: systemctl --user restart shpool"
echo "That restart ends all open sessions."
