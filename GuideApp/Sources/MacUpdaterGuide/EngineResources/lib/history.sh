# ------------------------------------------------------------------------------
# 3f. HISTORY LOG
# ------------------------------------------------------------------------------

# Called under the history lock so an append cannot land between tail and mv.
trim_history_log() {
    [[ -f "$HISTORY_FILE" ]] || return 0
    if [[ $(wc -l < "$HISTORY_FILE") -gt 500 ]]; then
        local temporary
        temporary=$(mktemp "${HISTORY_FILE}.XXXXXX") || return 1
        if tail -n 300 "$HISTORY_FILE" > "$temporary" && mv -f "$temporary" "$HISTORY_FILE"; then
            return 0
        fi
        rm -f "$temporary"
        return 1
    fi
}

append_history_log() {
    acquire_lock history 10 || return 1
    local rc=0
    if printf '%s\n' "$@" >> "$HISTORY_FILE"; then
        trim_history_log || echo "Could not trim update history." >&2
    else
        rc=1
    fi
    release_lock history
    return "$rc"
}
