#!/usr/bin/env bash
# Set up shpool on a Linux machine that uses systemd and bash. Safe to re-run.
#   ./install.sh        ask before each change
#   ./install.sh --yes  make every change without asking
# If shpool is already installed somewhere other than ~/.local/bin, this leaves
# that program and its service alone and only offers the config and bash function.
# It never restarts a running shpool, because that would end open sessions.
set -euo pipefail

VERSION=0.11.8
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
bin=$HOME/.local/bin/shpool
conf=$HOME/.config/shpool/config.toml
units=$HOME/.config/systemd/user

assume_yes=false
case "${1:-}" in
    "") ;;
    -y|--yes) assume_yes=true ;;
    *) echo "Usage: $0 [--yes]" >&2; exit 2 ;;
esac

changed=false
# Ask a yes/no question. Anything except y or yes, including no input, means no.
ask() {
    local reply=
    if $assume_yes; then
        echo "$1 yes"
    else
        printf '%s [y/N] ' "$1"
        read -r reply || echo
        [[ ${reply,,} == y || ${reply,,} == yes ]] || { echo "  Skipped."; return 1; }
    fi
    changed=true
}

install_program() {
    local arch sha
    case "$(uname -s)-$(uname -m)" in
        Linux-x86_64)  arch=x86_64  sha=ce942671d5ee778dc99cbd2c2592192d9378bf71779eac704d775692ee4aeae6 ;;
        Linux-aarch64) arch=aarch64 sha=2327fb5e599633812c3af83547f0e9aec58c816ccf1389c9fb54ef76df58cba9 ;;
        *) echo "Unsupported system: $(uname -sm)" >&2; exit 1 ;;
    esac
    tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
    curl -fsSL -o "$tmp/shpool.tar.gz" \
        "https://github.com/shell-pool/shpool/releases/download/v$VERSION/shpool-$arch-unknown-linux-gnu.tar.gz"
    echo "$sha  $tmp/shpool.tar.gz" | sha256sum -c --quiet -
    tar -xzf "$tmp/shpool.tar.gz" -C "$tmp" shpool
    "$tmp/shpool" version >/dev/null
    mkdir -p "$(dirname "$bin")"
    install -m755 "$tmp/shpool" "$bin"
    echo "  Installed $bin"
}

service_is_set_up() {
    cmp -s "$here/shpool.service" "$units/shpool.service" &&
        cmp -s "$here/shpool.socket" "$units/shpool.socket" &&
        systemctl --user is-enabled --quiet shpool.socket shpool.service &&
        systemctl --user is-active --quiet shpool.service
}

# Look for a shpool that this script did not install.
existing=
for candidate in $(type -aP shpool || true) "$HOME/.cargo/bin/shpool"; do
    if [[ -x $candidate && ! $candidate -ef $bin ]]; then existing=$candidate; break; fi
done

# 1. The program
if [[ -n $existing ]]; then
    have=$("$existing" version | awk '{print $2}')
    echo "Found $existing, version $have. Leaving the program and its service alone."
    if [[ "$(printf '%s\n' "$VERSION" "$have" | sort -V | head -n1)" != "$VERSION" ]]; then
        echo "WARNING: this setup was tested with shpool $VERSION. The detach keys may not work in Claude Code with $have."
    fi
elif [[ -x $bin ]]; then
    have=$("$bin" version | awk '{print $2}')
    if [[ $have == "$VERSION" ]]; then
        echo "shpool $VERSION is already installed."
    elif ask "Replace $bin version $have with version $VERSION from GitHub?"; then
        install_program
    fi
elif ask "Download shpool $VERSION from GitHub and install it to $bin?"; then
    install_program
else
    echo "shpool is not installed, so there is nothing to set up."
    exit 0
fi

# 2. The config file (existing settings are kept)
if [[ ! -e $conf ]]; then
    if ask "Create $conf with the line '$(cat "$here/config.toml")'?"; then
        install -Dm644 "$here/config.toml" "$conf"
    fi
elif grep -Eq '^[[:space:]]*session_restore_engine[[:space:]]*=[[:space:]]*"vterm"' "$conf"; then
    echo "$conf already has the vterm setting."
elif grep -Eq '^[[:space:]]*session_restore_engine[[:space:]]*=' "$conf"; then
    echo "WARNING: $conf sets a different session_restore_engine and was not changed."
    echo "Detaching will not work while Claude Code is running until you change that line to:"
    echo '  session_restore_engine = "vterm"'
elif ask "Add '$(cat "$here/config.toml")' to the top of $conf? Without it you cannot detach while Claude Code is running."; then
    # It must go above any [section]. Writing in place keeps a symlinked config a symlink.
    old=$(cat "$conf")
    { cat "$here/config.toml"; printf '%s\n' "$old"; } > "$conf"
fi

# 3. The bash function
if grep -Eq '^[[:space:]]*shpool\(\)' "$HOME/.bashrc" 2>/dev/null; then
    echo "$HOME/.bashrc already defines the shpool function."
elif ask "Add the shpool function from $here/shpool.bash to the end of $HOME/.bashrc?"; then
    { echo; cat "$here/shpool.bash"; } >> "$HOME/.bashrc"
fi

# 4. The systemd user service
if [[ -z $existing ]]; then
    if service_is_set_up; then
        echo "The shpool service is already set up."
    elif ask "Write shpool.service and shpool.socket to $units, start them now and at every login?"; then
        install -Dm644 "$here/shpool.service" "$units/shpool.service"
        install -Dm644 "$here/shpool.socket" "$units/shpool.socket"
        systemctl --user daemon-reload
        systemctl --user enable --now shpool.socket shpool.service
    fi
    if [[ "$(loginctl show-user "$(id -un)" --property=Linger --value 2>/dev/null || true)" != yes ]] &&
        ask "Keep your user services, including shpool, running after you log out?"; then
        loginctl enable-linger || echo "WARNING: that failed. Run: sudo loginctl enable-linger $(id -un)"
    fi
fi

if $changed; then
    echo "Done. Open a new login shell, then run: shpool attach main"
    echo "If shpool was already running, it uses changes only after: systemctl --user restart shpool"
    echo "That restart ends all open sessions."
else
    echo "Nothing was changed."
fi
