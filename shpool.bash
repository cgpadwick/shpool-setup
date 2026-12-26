# After "shpool attach" ends, turn off terminal modes (mouse reporting, etc.)
# that programs in the session, such as Claude Code, left on.
shpool() {
    command shpool "$@"
    local rc=$?
    if [[ -t 1 && " $* " == *" attach "* ]]; then
        printf '\e[<99u\e[>4m\e7\e[?1049l\e[<99u\e[>4m\e[?1000;1002;1003;1004;1005;1006;1015;1016;2004;2031l\e[?25h\e[0m'
    fi
    return $rc
}
