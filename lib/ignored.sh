typeset -A IGNORED_APPS_MAP

# Load to memory ignored apps
load_ignored_cache() {
    local type id name clean_type clean_id clean_key clean_name
    IGNORED_APPS_MAP=()
    if [[ -f "$IGNORED_FILE" ]]; then
        # Read type, id AND name
        while IFS='|' read -r type id name || [[ -n "$type" ]]; do
            # Aggressive cleaning for type keeps only alphanumeric characters
            # Removes BOM spaces non breaking spaces tabs
            clean_type=$(print -r -- "$type" | tr -cd '[:alnum:]')

            # ID sanitising depends on the source. App Store IDs are numeric,
            # but cask tokens ("cursor") and Sparkle app names ("AltTab") are
            # not: stripping everything non-numeric silently dropped every
            # cask entry, so "Ignore" never took effect for casks.
            clean_id=""
            if [[ "$clean_type" == "mas" ]]; then
                clean_id=$(print -r -- "$id" | tr -cd '0-9')
            else
                clean_id=$(print -r -- "$id" | tr -d '\r\n|' | tr -cd '[:alnum:] ._@+-')
                # Trim surrounding whitespace
                clean_id="${clean_id#"${clean_id%%[![:space:]]*}"}"
                clean_id="${clean_id%"${clean_id##*[![:space:]]}"}"
            fi

            # Skip invalid lines
            [[ -z "$clean_type" || -z "$clean_id" ]] && continue

            # Key is type pipe id
            clean_key="${clean_type}|${clean_id}"

            # Value in the map is now the NAME stripped of newlines
            clean_name=$(print -r -- "${name:-$id}" | tr -d '\r\n')

            IGNORED_APPS_MAP[$clean_key]="$clean_name"
        done < "$IGNORED_FILE"
    fi
}

# Check if an app is ignored (cask or mas)
# Usage: is_ignored "type" "identifier"
is_ignored() {
    # Check if value exists for key using string test instead of arithmetic
    [[ -n "${IGNORED_APPS_MAP[$1|$2]}" ]]
}

# Add app to ignore list (Supports: type|id|name)
add_ignored() {
    local type="$1" id="$2" name="${3:-$id}"
    # Remove pipes from name to prevent parsing errors
    name="${name//|/}"
    if (( $+functions[acquire_lock] )); then
        acquire_lock "ignored" 10 || return 1
        load_ignored_cache
    fi
    if ! is_ignored "$type" "$id"; then
        echo "${type}|${id}|${name}" >> "$IGNORED_FILE"
    fi
    if (( $+functions[release_lock] )); then
        release_lock "ignored"
    fi
}

# Remove app from ignore list (Matches type|id ONLY)
remove_ignored() {
    local type="$1"
    local id="$2"
    local safe_type safe_id
    safe_type=$(escape_ere "$type")
    safe_id=$(escape_ere "$id")
    if (( $+functions[acquire_lock] )); then
        acquire_lock "ignored" 10 || return 1
    fi
    # Delete line starting with type|id followed by pipe or EOL
    # This ensures strict matching of ID regardless of whether a name suffix exists
    [[ -f "$IGNORED_FILE" ]] && sed -i '' -E "/^${safe_type}\|${safe_id}(\||$)/d" "$IGNORED_FILE"
    if (( $+functions[release_lock] )); then
        release_lock "ignored"
    fi
}

# Populated once, immediately, so is_ignored() has data as soon as this file
# is sourced - callers never have to remember to load it themselves.
load_ignored_cache
