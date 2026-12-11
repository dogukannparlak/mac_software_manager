# ------------------------------------------------------------------------------
# 3b2. PROGRESS REPORTING
# ------------------------------------------------------------------------------
# An update run happens in a terminal window, but the menu bar should still be
# able to say what is going on right now. The run writes a single line here and
# any interested reader polls it. The native Swift app parses this file
# independently (UpdateProgress.swift) - see CACHE_FORMAT.md, which both sides
# are required to stay in sync with.
#
# Format:  v1|state|phase|item|index|total[|bytes_done|bytes_total]
#   version = format marker; bump PROGRESS_FORMAT_VERSION on any incompatible
#             change so a stale reader fails closed instead of misparsing
#   state   = running | done | failed
#   phase   = a stable token the reader translates (brew-update, brew-upgrade,
#             mas-upgrade, verify, cleanup, install-app, refresh, complete,
#             complete-with-failures)
#   item    = package or application currently being worked on, may be empty
#   bytes_* = optional download byte counts (omitted when not downloading)
#
# The file's modification time carries meaning of its own: a live run keeps it
# current (progress_heartbeat_start, below), so a "running" entry that has
# stopped aging is a run that died. Readers use that to decide when to stop
# believing an entry - never the content alone.
PROGRESS_FILE="$CACHE_DIR/progress"
PROGRESS_RUN_DIRECTORY=""
if [[ "${GUIDEAPP_PROGRESS_RUN_ID:-}" =~ '^[[:xdigit:]]{8}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{12}$' ]]; then
    PROGRESS_RUN_DIRECTORY="$CACHE_DIR/progress-runs"
    mkdir -p "$PROGRESS_RUN_DIRECTORY" 2>/dev/null || true
    PROGRESS_FILE="$PROGRESS_RUN_DIRECTORY/$GUIDEAPP_PROGRESS_RUN_ID"
fi
PROGRESS_FORMAT_VERSION="v1"

# How often a live run re-stamps the progress file, in seconds. Keep this
# comfortably under the shortest window any reader uses to call a "running"
# entry dead (UpdateProgress.staleAfterQuick, 15 minutes).
PROGRESS_HEARTBEAT_INTERVAL=${PROGRESS_HEARTBEAT_INTERVAL:-15}
typeset -g PROGRESS_HEARTBEAT_PID=""
typeset -g CASK_DOWNLOAD_WATCH_PID=""
typeset -g PROGRESS_OWNS_FILE=""

# Keeps the current "running" entry *fresh* for as long as this run is alive.
#
# The file is only written when a run reaches a new phase, and some phases are
# a single blocking command: `mas upgrade` may legitimately download for up to
# MAS_UPGRADE_TIMEOUT (7200s, lib/utils.sh) without a word, and one large
# `brew upgrade` package is no different. A reader cannot tell that apart from
# a run that died mid-phase, so it has to guess from the entry's age - and
# every guess is wrong for one of the two: short enough to notice a crash
# meant calling a still-downloading run failed, long enough for the download
# meant a crashed run kept the UI (and GuideApp's per-item queue) waiting on a
# process that no longer existed.
#
# This removes the guess: a background stamper touches the file every
# PROGRESS_HEARTBEAT_INTERVAL seconds, so an entry that stops aging really is
# a run that stopped running. Only the modification time changes, never the
# content - it cannot race with a real progress_write, and no reader has to
# learn a new field. See CACHE_FORMAT.md and `UpdateProgress.staleAfter(for:)`
# on the Swift side.
#
# The stamper stops itself as soon as any of these is true, so it can never
# outlive the run and hold a dead entry open:
#   - the run that started it is gone (`kill -0`), including the SIGKILL and
#     closed-terminal-window cases where no trap of ours ever runs
#   - the entry no longer says "running": the run recorded its ending, and
#     touching that ending would make the *next* run's watch read it as the
#     entry its own run just wrote
#   - the file is gone
progress_heartbeat_start() {
    # Same reasoning as progress_write below: a headless single-item run does
    # not own this file, so it has nothing to keep fresh.
    [[ -n "$GUIDEAPP_NO_SHARED_PROGRESS" ]] && return 0
    # Already stamping for this run.
    [[ -n "$PROGRESS_HEARTBEAT_PID" ]] && kill -0 "$PROGRESS_HEARTBEAT_PID" 2>/dev/null && return 0
    (( PROGRESS_HEARTBEAT_INTERVAL > 0 )) || return 0

    local owner=$$ file="$PROGRESS_FILE" every="$PROGRESS_HEARTBEAT_INTERVAL"
    local running_prefix="${PROGRESS_FORMAT_VERSION}|running|"
    # Disowned (`&!`) so nothing in the run ever waits on it, and detached
    # from the run's own stdout/stderr so it cannot hold a pipe open after the
    # run itself is done (GuideApp reads that stderr pipe to EOF; so does
    # bats' `run`).
    (
        while sleep "$every"; do
            kill -0 "$owner" 2>/dev/null || break
            [[ -f "$file" ]] || break
            [[ "$(<"$file")" == "$running_prefix"* ]] || break
            touch "$file" 2>/dev/null || break
        done
    ) >/dev/null 2>&1 &!
    PROGRESS_HEARTBEAT_PID=$!
    return 0
}

progress_heartbeat_stop() {
    [[ -n "$PROGRESS_HEARTBEAT_PID" ]] || return 0
    kill "$PROGRESS_HEARTBEAT_PID" 2>/dev/null
    PROGRESS_HEARTBEAT_PID=""
    return 0
}

progress_write() {
    # GuideApp sets this for a headless single-item run launched from its own
    # concurrency queue (Settings → General → "Aynı Anda Yapılabilecek
    # Güncelleme Sayısı") - several of those can be running at once, all
    # writing here, and none of them are what this shared file is for (the
    # one thing the whole toolkit is doing right now, e.g. "Update
    # Everything"). GuideApp already tracks each of those runs by its own
    # `Process` handle and resolves success/failure by re-checking the
    # outdated list, not by reading this file - so for that path, skip the
    # write instead of leaving whichever one of them wrote last stuck here
    # once it exits (nothing left polling it to ever clear it).
    [[ -n "$GUIDEAPP_NO_SHARED_PROGRESS" ]] && return 0

    # Direct CLI invocations still publish to the legacy shared file. A
    # second invocation may do its work, but cannot overwrite its owner's
    # progress or finalize it on exit. App runs have their own file.
    if [[ -z "$PROGRESS_OWNS_FILE" ]]; then
        if [[ -n "$PROGRESS_RUN_DIRECTORY" ]] || acquire_lock "shared-progress"; then
            PROGRESS_OWNS_FILE=yes
        else
            PROGRESS_OWNS_FILE=no
        fi
    fi
    [[ "$PROGRESS_OWNS_FILE" == yes ]] || return 0

    local state="$1" phase="$2" item="${3:-}" index="${4:-}" total="${5:-}"
    # Real byte progress for one cask download (cask_download_watch_start,
    # below) - empty for every other call site, which is the same "nothing to
    # show" every other optional field here already means. Appended rather
    # than reusing index/total: those already carry batch position for
    # brew-upgrade/mas-upgrade, and a single-item run has no batch to report.
    local bytes_done="${6:-}" bytes_total="${7:-}"
    local tmp
    tmp="$(mktemp "${PROGRESS_FILE}.tmp.XXXXXX" 2>/dev/null)" || return 0
    print -r -- "${PROGRESS_FORMAT_VERSION}|${state}|${phase}|${item}|${index}|${total}|${bytes_done}|${bytes_total}" > "$tmp" 2>/dev/null || { rm -f "$tmp"; return 0; }
    mv -f "$tmp" "$PROGRESS_FILE" 2>/dev/null || rm -f "$tmp"

    # A run is "alive" from its first running entry until it records an
    # ending, which is exactly the window the stamper has to cover - so the
    # state being written is also the signal to start and stop it. Every
    # ending goes through this function or progress_finalize (which stops it
    # too), so no run can leave one behind.
    if [[ "$state" == "running" ]]; then
        progress_heartbeat_start
    else
        progress_heartbeat_stop
    fi
}

# Where the watcher started for the run identified by pid $1 (normally $$,
# the calling run_mode_single's own PID) reports what it has seen so far:
# "bytes_done|bytes_total" once a total is known, "bytes_done|" before that,
# and no file at all before a download has started. One file per PID rather
# than a shared name, so several concurrent headless single-item runs
# (Settings -> "Aynı anda güncelleme sayısı") never overwrite each other's
# number - GuideApp already tracks each of those by its own Process handle
# and knows the PID to read back (a headless run skips the shared progress
# file entirely, GUIDEAPP_NO_SHARED_PROGRESS above, so this is the only
# channel it has for this).
cask_download_progress_file() {
    print -r -- "$CACHE_DIR/download_progress.$1"
}

# Real byte progress for one cask's download - not a parse of Homebrew's own
# progress bar (a tty animation that prints nothing at all once stdout is a
# pipe, which is exactly what a headless single-item run redirects it to).
# What is real regardless of tty is the file curl is writing to:
# Homebrew always stages a download at "<final cache path>.incomplete" and
# renames it into place on completion
# (download_strategy/abstract_file_download_strategy.rb), so its size on disk
# is genuine progress no matter who is watching.
#
# Best-effort end to end: the cask's `url` field can be missing, the HEAD
# request can time out, the server can omit Content-Length - none of that is
# an error, it just means no total is ever known, and the two readers of this
# (progress_write below, GuideApp's own poll of cask_download_progress_file)
# already treat "no bytes yet" as "nothing to show", the same as any other
# run that never reports one.
#
# Call right before 'brew upgrade'/'brew install --cask' for one cask token,
# call cask_download_watch_stop right after - scoped to that one command, not
# to the whole run.
cask_download_watch_start() {
    local token="$1" name="$2" owner=$$
    local progress_file
    progress_file="$(cask_download_progress_file "$owner")"
    rm -f "$progress_file" 2>/dev/null

    (
        local json_file cached incomplete url total="" bytes
        json_file="$(mktemp "${TMPDIR:-/tmp}/msu_dlsize.XXXXXX")" || exit 0
        trap 'rm -f "$json_file"' EXIT

        brew info --cask --json=v2 "$token" > "$json_file" 2>/dev/null || exit 0
        url=$(migration_json_field "$json_file" "casks.0.url")
        cached=$(brew --cache --cask "$token" 2>/dev/null) || exit 0
        incomplete="${cached}.incomplete"

        # One HEAD request, not one per tick: the total does not change while
        # this download runs, and a redirect chain (GitHub releases, most
        # cask URLs) makes this slow enough that doing it every second would
        # be its own kind of bug. curl -L follows it; the LAST
        # Content-Length is the one for the file actually being downloaded,
        # not an intermediate redirect response.
        if [[ -n "$url" ]]; then
            total=$(curl -sIL --max-time 6 "$url" 2>/dev/null \
                | grep -i '^content-length:' | tail -n 1 | tr -dc '0-9')
        fi

        while kill -0 "$owner" 2>/dev/null; do
            if [[ -f "$incomplete" ]]; then
                bytes=$(stat -f%z "$incomplete" 2>/dev/null) || bytes=""
                if [[ -n "$bytes" ]]; then
                    print -r -- "${bytes}|${total}" > "$progress_file.tmp" 2>/dev/null \
                        && mv -f "$progress_file.tmp" "$progress_file" 2>/dev/null
                    progress_write "running" "single" "$name" "" "" "$bytes" "$total"
                fi
            elif [[ -f "$cached" ]]; then
                # The download finished (or this version was already cached)
                # and Homebrew has moved on to installing it - nothing left
                # to watch.
                break
            fi
            sleep 1
        done
    ) >/dev/null 2>&1 &!
    CASK_DOWNLOAD_WATCH_PID=$!
}

cask_download_watch_stop() {
    [[ -n "$CASK_DOWNLOAD_WATCH_PID" ]] || return 0
    kill "$CASK_DOWNLOAD_WATCH_PID" 2>/dev/null
    CASK_DOWNLOAD_WATCH_PID=""
    local pf
    pf="$(cask_download_progress_file "$$")"
    rm -f "$pf" "$pf.tmp" 2>/dev/null
    return 0
}

# Is some other run using the progress file right now?
#
# Only the run that owns the file may write its ending there. A failure that
# belongs to no run at all - a menu action whose terminal never opened - is
# the one case that can arrive while another run is genuinely in flight, and
# writing "failed" over that run's "running" entry would report a live update
# as dead: the banner flips to an error and GuideApp's per-item queue, which
# is held behind any entry that says "running", drains on top of it.
#
# "In flight" is answered by the heartbeat, not by guesswork: a live run
# re-stamps the file every PROGRESS_HEARTBEAT_INTERVAL seconds, so a running
# entry that has been stamped within a few intervals really does have a run
# behind it. Three intervals is past "it missed a beat" and far short of the
# windows a reader uses to call a run dead (UpdateProgress.staleAfter).
progress_is_owned_by_live_run() {
    [[ -f "$PROGRESS_FILE" ]] || return 1

    integer grace=$(( PROGRESS_HEARTBEAT_INTERVAL * 3 ))
    (( grace > 0 )) || grace=45
    cache_fresh "${PROGRESS_FILE#$CACHE_DIR/}" "$grace" || return 1

    local recorded
    recorded=$(<"$PROGRESS_FILE") 2>/dev/null || return 1
    [[ "$recorded" == "${PROGRESS_FORMAT_VERSION}|running|"* ]]
}

# Record a failure that is not the ending of the run currently holding the
# progress file - see progress_is_owned_by_live_run for why that distinction
# has to be made before writing. Returns non-zero when the write was skipped.
progress_write_failure() {
    local phase="$1" item="${2:-}"
    progress_is_owned_by_live_run && return 1
    progress_write "failed" "$phase" "$item" "" ""
}

# The final entry for a run that made it all the way to the end. Getting to
# the end is not the same as succeeding: a run where five packages are still
# outdated afterwards finished, but it failed for those five, and writing
# "done|complete" for it puts a green tick and "Finished" on the banner (see
# ProgressBanner.swift, which picks its icon and tint off `state` alone).
#
# So the state follows the verified failure count, and the counts ride along
# in index/total - failed and attempted - instead of a message in `item`:
# the reader words it, so it can be worded in the user's language.
progress_write_completion() {
    integer failed="${1:-0}" attempted="${2:-0}"

    if (( failed > 0 )); then
        progress_write "failed" "complete-with-failures" "" "$failed" "$attempted"
    else
        progress_write "done" "complete" "" "" ""
    fi
}

# Runs on exit so a run that stops early - a failed integrity check, Ctrl-C,
# "nothing to do" - never leaves a reader believing work is still in progress.
#
# Takes the exit status the EXIT trap caught. "Stopped early" is not the same
# as "finished": an `exit 1` used to land here as an unconditional
# "done|complete", i.e. a green tick and "Bitti" for a run that actually
# failed. So the caller has to say which it was:
#
#     trap 'progress_finalize $?' EXIT
#
# $? must be read as the *first* thing the trap does - anything before it
# (an `rm -f`, an `echo`) overwrites the status being reported. A trap that
# also has cleanup to do therefore captures it into a variable first:
#
#     trap 'rc=$?; rm -rf "$workdir"; progress_finalize $rc' EXIT
#
# Called with no argument it assumes success, so a bare `progress_finalize`
# still means what it always did.
#
# On failure only the state flips: the recorded phase/item/index/total are
# kept, so a reader can say where the run stopped ("Updating Homebrew
# packages - awscli (3 of 8)") instead of only that it stopped.
progress_finalize() {
    local exit_rc="${1:-0}"

    # Whatever this decides to write - or to leave alone - the run is over:
    # the heartbeat must not go on making its last entry look fresh.
    progress_heartbeat_stop

    [[ "$PROGRESS_OWNS_FILE" == yes ]] || return 0

    [[ -f "$PROGRESS_FILE" ]] || return 0
    local recorded
    recorded=$(<"$PROGRESS_FILE") 2>/dev/null || return 0

    local -a fields
    fields=("${(@s:|:)recorded}")
    # Fewer than 2 fields, or a version this script does not recognise: there
    # is nothing safe to conclude about "was it running", so leave the file
    # alone rather than guess from an unversioned/old-format line.
    (( ${#fields[@]} >= 2 )) || return 0
    [[ "${fields[1]}" == "$PROGRESS_FORMAT_VERSION" ]] || return 0

    [[ "${fields[2]}" == "running" ]] || return 0

    if [[ "$exit_rc" == "0" ]]; then
        progress_write "done" "complete" "" "" ""
    else
        progress_write "failed" "${fields[3]:-}" "${fields[4]:-}" "${fields[5]:-}" "${fields[6]:-}"
    fi
    return 0
}

# Passes a command's output straight through while watching for the lines
# Homebrew prints when it starts on a new package, so progress stays accurate
# without upgrading packages one at a time (which would be much slower).
progress_tap() {
    local phase="$1" total="${2:-}"
    local line item index="${3:-0}"
    while IFS= read -r line; do
        # Keep the terminal output exactly as it was
        print -r -- "$line" > /dev/tty 2>/dev/null || true

        case "$line" in
            "==> Upgrading "*|"==> Installing "*)
                # "==> Upgrading awscli 2.36.19 -> 2.36.24" becomes "awscli"
                item="${${line#==> }#* }"
                item="${item%% *}"
                (( ++index ))
                progress_write "running" "$phase" "$item" "$index" "$total"
                ;;
        esac

        # And still hand it to the caller for parsing
        print -r -- "$line"
    done
}

