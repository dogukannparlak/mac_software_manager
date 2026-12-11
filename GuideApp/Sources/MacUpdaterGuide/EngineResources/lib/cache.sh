# ------------------------------------------------------------------------------
# 3b. CACHE LAYER
# ------------------------------------------------------------------------------
# The menu render path NEVER shells out to brew/mas/curl. It reads these cache
# files and, when they are stale, spawns a detached background refresh.
# Two tiers, because installed lists change far less often than pending updates.
CACHE_TTL_UPDATES=3600     # brew outdated / mas outdated / iTunes lookups
CACHE_TTL_INSTALLED=21600  # brew list / mas list / pinned formulae
CACHE_TTL_APPS=21600       # one HTTP request per self-updating app: keep it rare
CACHE_TTL_WEBSITES=86400   # a homepage practically never changes; check once a day
# How old Homebrew's own metadata may be before a refresh pulls it again
# ('brew update', brew_update_if_stale) - and, the other way round, how recent
# it must be for "Update Everything" to skip its own pull. Homebrew's default
# auto-update interval is 24h; this stays well inside it.
BREW_METADATA_TTL=${BREW_METADATA_TTL:-21600}
# Upper bound for that background 'brew update', so a hung network cannot pin
# the cache lock.
BREW_UPDATE_TIMEOUT=${BREW_UPDATE_TIMEOUT:-180}

# Keys per tier (used by the refresh action and the staleness check)
typeset -a CACHE_KEYS_UPDATES CACHE_KEYS_INSTALLED CACHE_KEYS_APPS CACHE_KEYS_WEBSITES
CACHE_KEYS_UPDATES=(brew_outdated mas_outdated manual_updates other_outdated)
CACHE_KEYS_INSTALLED=(brew_pinned brew_casks brew_formulae brew_leaves brew_formulae_desc brew_casks_desc mas_list brew_status other_packages)
CACHE_KEYS_APPS=(app_updates)
CACHE_KEYS_WEBSITES=(cask_homepages github_homepages)

# How long a targeted post-update refresh (collect_cache_for_item) waits for
# the "cache" lock before giving up on it. Generous enough to sit out another
# single-item run's refresh or a background tier refresh, short enough that a
# lock nobody ever releases cannot pin an update row on "Güncelleniyor".
CACHE_LOCK_WAIT=${CACHE_LOCK_WAIT:-60}

# Modification time of a cache entry in epoch seconds (0 when missing)
cache_mtime() {
    local -a st
    zstat -A st +mtime "$CACHE_DIR/$1" 2>/dev/null || { print -r -- 0; return; }
    print -r -- "${st[1]}"
}

# True when the entry exists and is younger than the given TTL
cache_fresh() {
    local key="$1" ttl="$2"
    [[ -f "$CACHE_DIR/$key" ]] || return 1
    local mtime=$(cache_mtime "$key")
    (( mtime > 0 )) || return 1
    (( (EPOCHSECONDS - mtime) < ttl ))
}

cache_get() {
    [[ -f "$CACHE_DIR/$1" ]] || return 1
    cat "$CACHE_DIR/$1"
}

# Atomic write so a half-finished refresh can never be read as complete data
cache_put() {
    local key="$1"
    local tmp="$CACHE_DIR/.${key}.$$"
    print -r -- "$2" > "$tmp" 2>/dev/null || { rm -f "$tmp"; return 1; }
    mv -f "$tmp" "$CACHE_DIR/$key" 2>/dev/null || { rm -f "$tmp"; return 1; }
    case "$key" in
        brew_outdated|mas_outdated|app_updates|other_outdated) rm -f "$CACHE_DIR/${key}_query_failed" || true ;;
    esac
}

# Remember the last successful timestamp before extending the retry TTL.
cache_record_query_failure() {
    local key="$1"
    local detail="${2:-}"
    local payload="$(cache_mtime "$key")"
    [[ -n "$detail" ]] && payload="${payload}|${detail//$'\n'/ }"
    [[ -f "$CACHE_DIR/${key}_query_failed" ]] ||
        cache_put "${key}_query_failed" "$payload"
}

# Refresh a single entry by running a command and storing its stdout.
# If the command fails (e.g. 'brew list --cask' aborting on an untrusted tap)
# the previous value is kept instead of blanking the menu - but it is restamped
# so the TTL clock restarts and the render path does not respawn a refresh loop.
#
# Return contract: 0 whenever the entry is left holding usable data - freshly
# written OR the preserved previous value. Non-zero ONLY when nothing could be
# stored at all (cache_put failing on an unwritable cache dir).
# Keeping the old value is a designed fallback, not an error, and it must not
# read as one: every caller runs under 'set -e' (update_system.1h.sh section 5),
# where zsh propagates a function's non-zero return straight into the caller.
# Reporting the fallback as failure used to abort mid-refresh - killing the run
# before it could write its final progress line, so GuideApp read a half-built
# cache and showed a successful update as "failed".
cache_refresh_entry() {
    local key="$1"
    shift
    local output rc=0

    output=$("$@" 2>/dev/null) || rc=$?

    if (( rc != 0 )); then
        case "$key" in
            brew_outdated|mas_outdated|app_updates|other_outdated)
                cache_record_query_failure "$key" || return 1
                [[ ! -f "$CACHE_DIR/$key" ]] || touch "$CACHE_DIR/$key"
                return 0
                ;;
        esac
    fi

    if (( rc != 0 )) && [[ -f "$CACHE_DIR/$key" ]]; then
        touch "$CACHE_DIR/$key"
        return 0
    fi

    cache_put "$key" "$output"
}

set_brew_pin_state() {
    local action="$1" id="$2" rc=0
    if ! acquire_lock "cache" "$CACHE_LOCK_WAIT"; then
        echo "A cache refresh is already running. Try again." >&2
        return 1
    fi
    if brew "$action" "$id"; then
        cache_refresh_entry "brew_pinned" brew list --pinned || rc=1
        cache_refresh_entry "brew_outdated" brew_outdated_normalized || rc=1
    else
        rc=$?
    fi
    release_lock "cache"
    return "$rc"
}

# Newest timestamp across the update tier: what "Last check" actually means
cache_last_check() {
    local newest=0 key mtime
    for key in "${CACHE_KEYS_UPDATES[@]}"; do
        mtime=$(cache_mtime "$key")
        (( mtime > newest )) && newest=$mtime
    done
    print -r -- "$newest"
}

# Which tiers need refreshing? Prints any of: updates installed sparkle
cache_stale_tiers() {
    local key tier_stale=0
    for key in "${CACHE_KEYS_UPDATES[@]}"; do
        cache_fresh "$key" "$CACHE_TTL_UPDATES" || tier_stale=1
    done
    (( tier_stale )) && print -r -- "updates"

    tier_stale=0
    for key in "${CACHE_KEYS_INSTALLED[@]}"; do
        cache_fresh "$key" "$CACHE_TTL_INSTALLED" || tier_stale=1
    done
    (( tier_stale )) && print -r -- "installed"

    tier_stale=0
    for key in "${CACHE_KEYS_APPS[@]}"; do
        cache_fresh "$key" "$CACHE_TTL_APPS" || tier_stale=1
    done
    (( tier_stale )) && print -r -- "apps"

    tier_stale=0
    for key in "${CACHE_KEYS_WEBSITES[@]}"; do
        cache_fresh "$key" "$CACHE_TTL_WEBSITES" || tier_stale=1
    done
    (( tier_stale )) && print -r -- "websites"
}

# Fire-and-forget background refresh. Detached so the caller does not wait on
# it; refresh_cache itself takes a non-blocking lock, so extra spawns are
# harmless.
spawn_cache_refresh() {
    nohup "$SCRIPT_FILE" refresh_cache "${1:-auto}" >/dev/null 2>&1 &!
}

# ------------------------------------------------------------------------------
# 3b3. SINGLE-ITEM RUN RESULTS
# ------------------------------------------------------------------------------
# What ONE item's update run has to say about itself: which item, whether it
# updated, and if it did not, why. GuideApp reads these - see CACHE_FORMAT.md
# ("Single-item run results"), which both sides are required to stay in sync
# with.
#
# Format:  v1|epoch|kind|id|name|status|reason
#
# Why it exists: three separate things used to answer "did that item update",
# and they could disagree. The history log's ok/fail (run_mode_single), the
# shared progress file's done/failed, and - for the runs it launches itself -
# GuideApp re-reading the outdated list afterwards to see whether the item was
# still on it. Only the first two are the run's own verdict; the third is a
# guess made by a reader that never saw the run, and it is wrong whenever the
# cache was written a moment too late, or the item is legitimately still
# outdated after a partial upgrade. This is the run stating its outcome once,
# in one place, so nothing has to be inferred from a list.
#
# Deliberately NOT the progress file: several single-item runs can be in
# flight at once (GuideApp's concurrency setting), while that file describes
# the one thing the toolkit is doing right now - which is exactly why a
# headless single-item run skips it (GUIDEAPP_NO_SHARED_PROGRESS, see
# progress_write above). One file per run, like the notification queue, is
# what lets each run report its own outcome without overwriting anyone else's.
RESULTS_DIR="$APP_DIR/results"
RESULT_FORMAT_VERSION="v1"

# How long an unread result file is kept. A record is meant to be consumed by
# GuideApp as soon as the run it belongs to ends; anything still here long
# afterwards belongs to a run nobody was watching (a terminal window, a cron
# tick) and is only taking up space.
RESULT_RETENTION_SECONDS=${RESULT_RETENTION_SECONDS:-86400}

# Drops result files past RESULT_RETENTION_SECONDS. Called from result_write,
# so the directory is tidied by the only thing that ever adds to it - no timer
# and no separate cleanup path that could quietly stop running.
result_prune() {
    local file
    local -a existing st
    existing=("$RESULTS_DIR"/result.*(N))
    (( ${#existing} )) || return 0

    for file in "${existing[@]}"; do
        zstat -A st +mtime "$file" 2>/dev/null || continue
        if (( EPOCHSECONDS - st[1] > RESULT_RETENTION_SECONDS )); then
            rm -f "$file" 2>/dev/null || true
        fi
    done
    return 0
}

# Usage: result_write <kind> <id> <name> <status> [reason]
#   kind   = brew | cask | mas | app - exactly what the run was invoked with,
#            never a re-derived one: the reader maps it back to its own item
#            identity (CACHE_FORMAT.md), and a kind it does not know is
#            ignored rather than guessed at.
#   id     = formula/cask token, App Store id, or application name
#   status = ok | fail
#   reason = a stable token the reader words in the user's language, empty
#            on ok
#
# Best-effort and never fatal: every caller runs under 'set -e', and a run
# that did update its package must not be turned into a failure because its
# report could not be filed. Written to a temp file and renamed into place so
# a reader never sees half a record.
result_write() {
    local kind="$1" id="$2" name="${3:-}" state="$4" reason="${5:-}"

    # Pipe-delimited, one line, per CACHE_FORMAT.md - id and name are the only
    # fields that come from anything free-form.
    id="${id//$'\n'/ }"; id="${id//|/}"
    name="${name//$'\n'/ }"; name="${name//|/}"

    mkdir -p "$RESULTS_DIR" 2>/dev/null || return 0
    result_prune

    local final_file="$RESULTS_DIR/result.$$.$RANDOM"
    local tmp_file="${final_file}.tmp"
    if print -r -- "${RESULT_FORMAT_VERSION}|${EPOCHSECONDS}|${kind}|${id}|${name}|${state}|${reason}" > "$tmp_file" 2>/dev/null; then
        if [[ -s "$tmp_file" ]] && mv "$tmp_file" "$final_file" 2>/dev/null; then
            return 0
        fi
    fi
    rm -f "$tmp_file" 2>/dev/null || true
    return 0
}

# ------------------------------------------------------------------------------
# ENGINE CONTRACT RECORD
# ------------------------------------------------------------------------------
# What the installed engine can be relied on to write, stated where GuideApp
# can read it. See CACHE_FORMAT.md ("Engine contract").
#
# Format:  v1|epoch|contract|release
#
# Why a number of its own instead of the release version: <bitbar.version>
# tracks releases, and two engines carrying the same one can still write
# different things. That is not hypothetical - result_write and the whole
# results/ contract were added within v1.5.0, so "v1.5.0" describes both an
# engine that files single-item results and one that cannot, and an app
# trusting the release version reads the two as identical. ENGINE_CONTRACT
# moves only when what a reader may depend on moves, which is the question
# actually being asked.
#
# Why the engine writes it at runtime instead of declaring it in a header:
# the contract is implemented in these lib files, not in the dispatcher that
# carries the header. A half-updated install - a new update_system.1h.sh over
# old libs - would have the header promising what the loaded code cannot do.
# A record written from here can only be produced by an engine that actually
# loaded this file.
#
# Bump ENGINE_CONTRACT whenever a reader becomes entitled to something an
# older engine never wrote: a new file under cache/ or a sibling directory, a
# vN bump in one of the formats in CACHE_FORMAT.md, or a new field a reader is
# allowed to require. Never for a change no reader can observe.
#
#   1  single-item run results (results/, result_write) and this record itself
#   2  migration candidates (migration_candidates) and migrate_app
#   3  isolated app progress (progress-runs/) and package query failures
ENGINE_FILE="$CACHE_DIR/engine"
ENGINE_FORMAT_VERSION="v1"
ENGINE_CONTRACT="3"

# Usage: engine_write [release]
#
# Called once per invocation from update_system.1h.sh, before any action is
# dispatched, so the record is never older than the run a reader is asking
# about. That is what makes it trustworthy in the direction that matters: a
# record left behind by a newer engine that has since been replaced by an
# older one is older than the run asking, and a reader applying the same "not
# written before the run started" rule it applies to result records reads it
# as what it is - this engine said nothing.
#
# Best-effort and never fatal, exactly like progress_write and result_write: a
# run that did update its package must not become a failure because it could
# not file a record about itself.
engine_write() {
    local release="${1:-${VERSION:-}}"
    release="${release//$'\n'/ }"; release="${release//|/}"

    mkdir -p "$CACHE_DIR" 2>/dev/null || return 0

    local tmp="$ENGINE_FILE.$$"
    if print -r -- "${ENGINE_FORMAT_VERSION}|${EPOCHSECONDS}|${ENGINE_CONTRACT}|${release}" > "$tmp" 2>/dev/null; then
        [[ -s "$tmp" ]] && mv -f "$tmp" "$ENGINE_FILE" 2>/dev/null
    fi
    rm -f "$tmp" 2>/dev/null || true
    return 0
}

# Populate the cache. Tier is "updates", "installed", "sparkle" or "all".
# MAS entries are always written (empty when App Store support is off) so the
# staleness check cannot get stuck asking for data that will never arrive.
#
# Best-effort by design, and 'no_err_exit' is what makes that true: this runs
# from paths that enable 'set -e' (the refresh_cache action, and the run modes
# in run_modes.sh), where a single non-zero step - one unreachable brew
# command, one unwritable entry - would otherwise abort the whole script right
# here. That left the cache half-rebuilt AND skipped the caller's final
# progress_write, which is how a successful update ended up reported as
# "failed". Every entry already handles its own failure (see
# cache_refresh_entry), so collecting the remaining ones is always the right
# move. 'local_options' scopes this to the function: errexit is restored for
# the caller on return, and the explicit 'return 0' keeps a skipped tier from
# leaking a non-zero status back out.
collect_cache_data() {
    setopt local_options no_err_exit
    local tier="${1:-all}"
    local mas_outdated_raw=""

    if [[ "$tier" == "updates" || "$tier" == "all" ]]; then
        if [[ "$MAS_ENABLED" == "1" ]] && command -v mas &> /dev/null; then
            # Wrapped like every other 'mas' query in this project: 'mas' has
            # no timeout of its own, and a hung App Store backend here hangs
            # the whole refresh - including the headless single-item runs
            # GuideApp spawns, which then sit on a spinner until someone
            # cancels them (ToolkitController.cancelItemUpdate). A timeout
            # returns non-zero, which cache_refresh_entry already handles by
            # keeping - and re-stamping - the previous entry.
            cache_refresh_entry "mas_outdated" run_with_timeout "$MAS_QUERY_TIMEOUT" mas outdated
        else
            cache_put "mas_outdated" ""
        fi
        mas_outdated_raw="$(cache_get "mas_outdated")"

        # Pull fresh Homebrew metadata first (only when the last pull is older
        # than BREW_METADATA_TTL), so the list shown is the list a bulk run
        # will actually upgrade - and the bulk run can skip its own pull.
        brew_update_if_stale
        cache_refresh_entry "brew_outdated"  brew_outdated_normalized
        cache_refresh_entry "manual_updates" collect_manual_updates "$mas_outdated_raw"
        # Everything outside Homebrew and the App Store (lib/updaters.sh,
        # section 3c2). On a full "all" scan, run once in the installed tier
        # right after other_packages is refreshed so registries aren't hit twice.
        if [[ "$tier" == "updates" ]]; then
            cache_refresh_entry "other_outdated" collect_other_outdated
        fi
    fi

    if [[ "$tier" == "installed" || "$tier" == "all" ]]; then
        cache_refresh_entry "brew_pinned"        brew list --pinned
        cache_refresh_entry "brew_casks"         brew_casks_versions
        cache_refresh_entry "brew_formulae"      brew list --formula --versions
        # Homebrew's own leaf/dependency split - which formulae the user
        # actually asked for vs. what got pulled in transitively. Drives the
        # "Libraries & Dependencies" bucket in GuideApp's CLI Tools grouping.
        cache_refresh_entry "brew_leaves"        brew leaves
        cache_refresh_entry "brew_formulae_desc" brew_formulae_desc_collect
        cache_refresh_entry "brew_casks_desc"    brew_casks_desc_collect
        cache_refresh_entry "brew_status"        collect_brew_status
        cache_refresh_entry "other_packages"     collect_other_packages
        # Its registry lookups read the list just written, so a fresh scan
        # is checked straight away rather than at the next update-tier pass.
        cache_refresh_entry "other_outdated"     collect_other_outdated

        if [[ "$MAS_ENABLED" == "1" ]] && command -v mas &> /dev/null; then
            # Same hang guard as the 'mas outdated' query above: metadata
            # only, so it gets the query limit, and a timeout leaves the
            # previous entry in place rather than an empty installed list.
            cache_refresh_entry "mas_list" run_with_timeout "$MAS_QUERY_TIMEOUT" mas list
        else
            cache_put "mas_list" ""
        fi
    fi

    if [[ "$tier" == "apps" || "$tier" == "all" ]]; then
        # Depends on brew_casks to skip Homebrew-managed apps, so make sure
        # that entry exists before scanning.
        [[ -f "$CACHE_DIR/brew_casks" ]] || cache_refresh_entry "brew_casks" brew_casks_versions
        cache_refresh_entry "app_updates" collect_app_updates
    fi

    if [[ "$tier" == "websites" || "$tier" == "all" ]]; then
        [[ -f "$CACHE_DIR/brew_casks" ]] || cache_refresh_entry "brew_casks" brew_casks_versions
        cache_refresh_entry "cask_homepages"   collect_cask_homepages
        cache_refresh_entry "github_homepages" collect_github_homepages
    fi

    return 0
}

# Refresh only what a single finished update can have changed, for one item.
#
# The alternative is collect_cache_data "all", which is what the single-item
# run mode used to call, and it costs seconds no matter how small the upgrade
# was: 'brew desc' over every installed formula and cask, a rescan of every
# self-updating app, and the websites tier - whose entries carry a 24h TTL
# (CACHE_TTL_WEBSITES) precisely because a homepage does not change. Measured
# in whole seconds on a machine with mas absent - 4.6s against a warm cache,
# ~19s when the app scan and homepage fetches have to go to the network - and
# worse again with mas installed. All of it lands AFTER the package is already
# upgraded and BEFORE the "done" progress line, and GuideApp only resolves the
# row when the process exits (ToolkitRunner.finishActiveItem) - so a 3-second
# 'brew upgrade jq' sat on "Güncelleniyor" for 7+ seconds.
#
# So: refresh the entries that decide whether this row is still pending, plus
# the installed list that shows its new version. Every other entry keeps its
# own TTL and is picked up by the next background refresh, which is exactly
# what those TTLs are for.
#
# Serialized on the "cache" lock, which the whole-cache refresh action already
# takes (update_system.1h.sh, "refresh_cache"). GuideApp runs up to
# preferences.maxConcurrentUpdates single-item updates at once (default 2,
# ToolkitSettings), and two unsynchronized writers race: run B can compute
# brew_outdated while run A's upgrade is still in flight, so it still sees A's
# package as outdated, and it writes that over the fresh entry A just wrote -
# after which A re-reads the list and reports its own success as a failure.
# The wait is bounded (CACHE_LOCK_WAIT); refreshing anyway on a timeout beats
# the alternative, which is announcing "done" over a cache that still lists
# this very item as pending.
#
# Best-effort like collect_cache_data, and for the same reason: callers run
# under 'set -e', where one unreachable brew command would otherwise abort the
# run before its history entry and final progress line ever got written.
collect_cache_for_item() {
    setopt local_options no_err_exit
    local item_type="$1"
    local item_id="$2"

    acquire_lock "cache" "$CACHE_LOCK_WAIT"

    case "$item_type" in
        "brew"|"cask")
            # The list GuideApp re-reads to decide Updated vs. Failed...
            cache_refresh_entry "brew_outdated" brew_outdated_normalized
            # ...and the installed list the row's version is read from. Only
            # the one of the two this item lives in: a cask upgrade cannot
            # change the formula list, or the other way round.
            if [[ "$item_type" == "cask" ]]; then
                cache_refresh_entry "brew_casks" brew_casks_versions
            else
                cache_refresh_entry "brew_formulae" brew list --formula --versions
            fi
            ;;
        "mas")
            if [[ "$MAS_ENABLED" == "1" ]] && command -v mas &> /dev/null; then
                # Same hang guard as every other 'mas' query in this project.
                cache_refresh_entry "mas_outdated" run_with_timeout "$MAS_QUERY_TIMEOUT" mas outdated
            else
                cache_put "mas_outdated" ""
            fi

            # A ghost app - an Apple title 'mas outdated' never reports - is
            # pending because manual_updates says so, and GuideApp gives it
            # the same type "mas" as any other App Store row
            # (ToolkitRunner.updateSingle). Leaving that entry alone would
            # keep the row on the pending list and turn a real success into a
            # "Failed". Rebuilt only when this id is actually one of them,
            # since every ghost app costs an iTunes Lookup round trip.
            if cache_lists_manual_update "$item_id"; then
                cache_refresh_entry "manual_updates" collect_manual_updates "$(cache_get "mas_outdated")"
            fi
            ;;
    esac

    release_lock "cache"
    return 0
}

# The bulk-run counterpart of collect_cache_for_item.
#
# run_mode_system has already rewritten brew_outdated and mas_outdated itself
# (its verify pass needs exactly those lists, so it stores what it read rather
# than querying twice). What is left is the installed lists the rows read their
# new versions from - not collect_cache_data "all", which also re-ran 'brew
# desc' over every package, rescanned every self-updating app and refetched
# homepages: whole seconds after the last upgrade, none of it changed by one.
#
# Usage: collect_cache_after_bulk_run <brew_changed 0|1> <mas_changed 0|1>
collect_cache_after_bulk_run() {
    setopt local_options no_err_exit
    local brew_changed="${1:-1}" mas_changed="${2:-1}"

    acquire_lock "cache" "$CACHE_LOCK_WAIT"

    if (( brew_changed )); then
        cache_refresh_entry "brew_casks"    brew_casks_versions
        cache_refresh_entry "brew_formulae" brew list --formula --versions
    fi
    # Cheap, and the run may have pulled new metadata.
    cache_refresh_entry "brew_status" collect_brew_status

    if (( mas_changed )) && [[ "$MAS_ENABLED" == "1" ]] && command -v mas &> /dev/null; then
        cache_refresh_entry "mas_list" run_with_timeout "$MAS_QUERY_TIMEOUT" mas list
    fi

    release_lock "cache"
    return 0
}

# Is this App Store id currently listed in the manual_updates entry?
# Line format: name|local_version|remote_version|app_id
cache_lists_manual_update() {
    local wanted="$1" line
    [[ -n "$wanted" ]] || return 1
    for line in ${(f)"$(cache_get "manual_updates")"}; do
        [[ "${line##*|}" == "$wanted" ]] && return 0
    done
    return 1
}
