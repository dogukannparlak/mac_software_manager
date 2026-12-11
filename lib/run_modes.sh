# ------------------------------------------------------------------------------
# RUN MODES
# ------------------------------------------------------------------------------
# What `update_system.1h.sh run <mode>` actually does, one function per mode.
# The dispatcher in the main script (section 5) owns the shared setup - lock
# acquisition, progress_write "starting", the EXIT trap - and calls exactly
# one of these via a `case`. Each function was, until this file existed, the
# body of an `if [[ "$MODE" == "..." ]]` inside one 538-line block; splitting
# it up did not change what any of them do.
#
# IMPORTANT: run_mode_install and run_mode_single read the script's own
# positional parameters directly ($3, $4, ...) - the dispatcher MUST call them
# as `run_mode_install "$@"` / `run_mode_single "$@"`, never bare. A zsh
# function gets its own $1 $2 $3... from how it was invoked; it does not
# inherit the caller's. Calling either bare would leave $3 (target_app / type)
# silently empty. run_mode_plugin and run_mode_system read no positional
# parameters (only $MODE, already captured in a variable) and are always
# called bare.

# The install path's own single-item result record (CACHE_FORMAT.md,
# "Single-item run results"). Identity is always the application, under the
# kind "app" - `target_app` is exactly what GuideApp passed in, so the record
# maps straight back to the row waiting on it.
#
# Usage: install_result <status> [reason]
#
# A dry run never writes one: nothing was going to be installed, so there is
# no outcome to report and no row waiting for one (GuideApp runs a dry run
# fire-and-forget, with no item attached).
install_result() {
    if (( DRY_RUN )); then
        return 0
    fi
    result_write "app" "$target_app" "$target_app" "$1" "${2:-}"
}

# --- SELF-UPDATING APP INSTALL (Sparkle / GitHub) ---
run_mode_install() {
    target_app="$3"
    run_kind="${4:-live}"
    DRY_RUN=0
    [[ "$run_kind" == "dry" || "$run_kind" == "--dry-run" ]] && DRY_RUN=1

    if [[ -z "$target_app" ]]; then
        echo "❌ No application specified."
        sleep 3
        exit 1
    fi

    if (( DRY_RUN )); then
        echo "🧪 DRY RUN - every step runs except the replacement itself."
    fi
    progress_write "running" "install-app" "$target_app" "" ""
    echo "🚀 Preparing update for $target_app..."
    echo "---------------------------"

    # Look the entry up in the cache instead of trusting menu parameters
    entry=""
    for cache_line in ${(f)"$(cache_get "app_updates")"}; do
        [[ -n "$cache_line" ]] || continue
        [[ "${${(@s:|:)cache_line}[2]}" == "$target_app" ]] || continue
        entry="$cache_line"
        break
    done

    if [[ -z "$entry" ]]; then
        echo "❌ No pending update recorded for $target_app."
        echo "   Refresh the menu and try again."
        install_result "fail" "not-pending"
        sleep 4
        exit 1
    fi

    entry_fields=("${(@s:|:)entry}")
    app_method="${entry_fields[1]}"
    app_local="${entry_fields[3]}"
    app_remote="${entry_fields[4]}"
    app_url="${entry_fields[5]}"
    app_sig="${entry_fields[6]}"
    installed_path="/Applications/${target_app}.app"
    if [[ ! -d "$installed_path" ]]; then
        local -a nested_matches
        nested_matches=(/Applications/*/"${target_app}.app"(N) "$HOME/Applications/${target_app}.app"(N))
        if (( ${#nested_matches} > 0 )); then
            installed_path="${nested_matches[1]}"
        fi
    fi

    echo "   Method:  $app_method"
    echo "   Version: $app_local -> $app_remote"

    if [[ ! -d "$installed_path" ]]; then
        echo "❌ $installed_path does not exist."
        install_result "fail" "not-installed"
        sleep 4
        exit 1
    fi

    # Setapp keeps its own copies in sync; replacing them breaks Setapp
    if [[ "$installed_path" == /Applications/Setapp/* ]]; then
        echo "❌ Setapp manages this application. Use Setapp to update it."
        install_result "fail" "setapp-managed"
        sleep 4
        exit 1
    fi

    if [[ "$app_method" == "github" || "$app_url" != *.dmg && "$app_url" != *.zip ]]; then
        echo "ℹ️ No direct DMG or ZIP download is available for this app."
        [[ "$app_url" == *.pkg ]] && echo "   .pkg installers are not installed automatically: they run"
        [[ "$app_url" == *.pkg ]] && echo "   scripts as root and cannot be rolled back."
        echo "   Opening the download page instead."
        [[ -n "$app_url" ]] && open "$app_url"
        # Exits 0 - nothing went wrong - but the app is no newer than it was,
        # so the record says so: a row that reported "Updated" off a clean
        # exit here would be claiming an update that only a browser can do.
        install_result "fail" "no-direct-download"
        sleep 4
        exit 0
    fi

    workdir="$(mktemp -d "${TMPDIR:-/tmp}/msu_install.XXXXXX")" || exit 1
    # Cleanup only - progress_finalize deliberately is NOT called here. In zsh
    # an EXIT trap set inside a function is local to that function, and on
    # `exit N` from within the function it runs with $? == 0, not N: finalizing
    # here would stamp "done" on every early `exit 1` below. The dispatcher's
    # trap (update_system.1h.sh, `run` section) is restored the moment this one
    # has run and does see the real status, so it owns the finalize.
    trap 'rm -rf "$workdir"' EXIT

    archive_name="${app_url:t}"
    archive_path="$workdir/${archive_name}"

    echo "⬇️ Downloading $archive_name..."
    if ! curl -fL --progress-bar --proto '=https' --tlsv1.2 --connect-timeout 10 --max-time 600 \
        -H "User-Agent: $USER_AGENT" "$app_url" -o "$archive_path"; then
        echo "❌ Download failed."
        install_result "fail" "download-failed"
        sleep 4
        exit 1
    fi

    echo "📦 Extracting..."
    if ! new_app=$(extract_app_from_archive "$archive_path" "$workdir"); then
        echo "❌ Could not find exactly one application bundle in the archive."
        install_result "fail" "extract-failed"
        sleep 4
        exit 1
    fi
    echo "   Found: ${new_app:t}"

    if ! verify_app_replacement "$installed_path" "$new_app" "$app_remote" "$archive_path" "$app_sig"; then
        echo ""
        install_result "fail" "verify-failed"
        progress_write "failed" "install-app" "$target_app" "" ""
        echo "🛑 Verification failed. Nothing was changed."
        echo "   $target_app is still at version $app_local."
        sleep 6
        exit 1
    fi

    if (( DRY_RUN )); then
        echo ""
        echo "🧪 DRY RUN complete. All checks passed; no files were modified."
        echo "   Would have replaced: $installed_path"
        sleep 5
        exit 0
    fi

    was_running=0
    app_running "$installed_path" && was_running=1
    quit_running_app "$installed_path"

    echo "🔄 Replacing $target_app..."
    if ! replace_app_bundle "$installed_path" "$new_app"; then
        install_result "fail" "replace-failed"
        echo "🛑 Update failed. The previous version has been restored."
        (( was_running )) && open -a "$target_app" 2>/dev/null || true
        sleep 6
        exit 1
    fi

    # Record the outcome the same way Homebrew and App Store updates are
    timestamp=$(date +%s)
    # Same eight fields as every other writer (CACHE_FORMAT.md); reason is empty on ok
    append_history_log "$timestamp|$app_method|$target_app|$app_local|$app_remote|$target_app|ok|"

    echo "✅ $target_app updated to $app_remote."

    if (( was_running )); then
        echo "   Restarting $target_app..."
        sleep 1
        open -a "$target_app" 2>/dev/null || echo "   Could not restart automatically."
    fi

    echo "🗂️ Refreshing cached data..."
    if acquire_lock "cache" "$CACHE_LOCK_WAIT"; then
        collect_cache_data "apps"
        release_lock "cache"
    fi

    # After the refresh, before the progress line - the same ordering
    # run_mode_single explains: whoever reads this record next may go
    # straight to the update list, and the progress line is what a
    # terminal-mode run is resolved on.
    install_result "ok"

    # Written after the cache refresh above, not before it: a reader that
    # treats "done" as "safe to re-check the pending-updates list now"
    # (GuideApp does, to show a per-row Updated/Failed result) must never
    # read that list while collect_cache_data is still mid-write - it would
    # still show this app as pending and misreport a real success as failed.
    progress_write "done" "install-app" "$target_app" "" ""

    sleep 2
    exit 0
}

# --- SINGLE APP UPDATE ---
# Everything that explains a failure goes to stderr, everything else to
# stdout. That split is what GuideApp reads: a headless single-item run has
# its stdout nulled and its stderr kept (ToolkitController.startProcess), and
# that stderr is the only thing the failed row has to show for a reason. On
# stdout these lines were written and thrown away, so a row that said
# "Güncelleme başarısız" could not say why. Terminal mode is unaffected - the
# window shows both streams either way.
run_mode_single() {
    type="$3"  # brew, cask, or mas
    id="$4"    # package name or app ID
    if [[ -z "$id" || ( "$type" != "brew" && "$type" != "cask" && "$type" != "mas" ) ]]; then
        echo "Usage: ${SCRIPT_FILE:t} run single <brew|cask|mas> <id> [name] [old_version] [new_version]" >&2
        exit 1
    fi
    name="${5:-$id}"  # display name (fallback to id)
    old_ver="${6:-?}"
    new_ver="${7:-?}"

    progress_write "running" "single" "$name" "" ""
    echo "🚀 Updating $name ($old_ver -> $new_ver)..."
    echo "---------------------------"

    # Why it failed, as one of the stable tokens GuideApp words in the user's
    # language (CACHE_FORMAT.md, "Single-item run results"). Narrowed wherever
    # the run learns something more specific than "it came back non-zero":
    # this record is the only account of the failure a row has when the run's
    # output went to a terminal window nobody read, and "timeout" rather than
    # a bare "command-failed" is the difference between "we ran out of
    # patience" and "the App Store said no".
    update_rc=0
    update_reason=""
    case "$type" in
        "brew"|"cask")
        # Formulae mostly install from a small pre-built bottle, where a byte
        # counter would rarely have anything to show; casks are where the
        # real, often multi-gigabyte downloads are, so only they get a
        # watcher.
        # One brew upgrade at a time. GuideApp runs several single-item
        # updates side by side, and Homebrew locks per formula *and* per
        # dependency: 'brew upgrade node' also upgrades its outdated
        # dependency simdutf, so a second run on either one died at once with
        # "Operation already in progress" - exit 1, "failed", and fine on the
        # next press once the other run had finished. Waiting here turns that
        # collision into a short "Updating..." instead. Bounded, so a wedged
        # run cannot hold the queue forever; going ahead after the wait is no
        # worse than before. Held only around brew itself: the downloads of
        # casks and everything after the upgrade still overlap.
        acquire_lock "brew-upgrade" "${BREW_UPGRADE_LOCK_WAIT:-900}" || true
        [[ "$type" == "cask" ]] && cask_download_watch_start "$id" "$name"
        brew_upgrade_retrying "$id" "$type" || update_rc=$?
        [[ "$type" == "cask" ]] && cask_download_watch_stop
        release_lock "brew-upgrade"
        (( update_rc == 0 )) || update_reason="command-failed"
        # Exit code alone is not proof: verify the package left the outdated list
        if (( update_rc == 0 )); then
            integer verification_rc=0
            brew_is_outdated "$id" "$type" || verification_rc=$?
            case "$verification_rc" in
                0)
                    echo "⚠️ $id is still reported as outdated after the upgrade." >&2
                    update_rc=1
                    update_reason="still-outdated"
                    ;;
                1) ;;
                *)
                    echo "⚠️ Homebrew could not verify whether $id was upgraded." >&2
                    update_rc=1
                    update_reason="post-check-failed"
                    ;;
            esac
        fi
        ;;
    "mas")
        if [[ "$MAS_ENABLED" != "1" ]]; then
            echo "❌ Error: App Store updates are disabled." >&2
            result_write "$type" "$id" "$name" "fail" "mas-disabled"
            exit 1
        fi
        # Every other mas call site in this project guards on this; without
        # it, a machine with MAS_ENABLED=1 but no mas installed dies here on
        # exit 127 with nothing said about why.
        if ! command -v mas &> /dev/null; then
            echo "❌ Error: 'mas' is not installed, so App Store apps cannot be updated." >&2
            echo "   Install it with: brew install mas" >&2
            result_write "$type" "$id" "$name" "fail" "mas-missing"
            exit 1
        fi
        # Use upgrade instead of install to force update for existing apps.
        # mas_is_installed reads the whole list and matches in the shell: the
        # old 'mas list | awk | grep -q' pipeline let grep exit at the first
        # match, killing mas and awk with SIGPIPE, and 'run' runs under
        # 'set -o pipefail' - so a FOUND app produced status 141, the
        # condition read false, and 'mas install' ran on an app that was
        # already installed.
        # Both branches download the app itself, so both get the upgrade
        # limit - a hang guard, never a pace limit (MAS_UPGRADE_TIMEOUT,
        # lib/utils.sh). This is the path GuideApp's headless single-item
        # runs take, and an unguarded 'mas' here is what left one of them
        # running with no end in sight.
        local installed_rc=0
        mas_is_installed "$id" || installed_rc=$?
        if (( installed_rc == 1 )); then
            run_with_timeout "$MAS_UPGRADE_TIMEOUT" mas install "$id" || update_rc=$?
        else
            (( installed_rc == 2 )) && echo "⚠️ Could not confirm whether $name is installed via 'mas list'; attempting 'mas upgrade'." >&2
            run_with_timeout "$MAS_UPGRADE_TIMEOUT" mas upgrade "$id" || update_rc=$?
        fi
        (( update_rc == 0 )) || update_reason="command-failed"
        # Said out loud, the way the bulk path says it: without this the run
        # just lands in the history as a plain failure, with nothing to
        # separate "we ran out of patience" from "the App Store said no".
        if (( update_rc == TIMEOUT_EXIT_STATUS )); then
            echo "⏱️ Timed out after ${MAS_UPGRADE_TIMEOUT}s: updating $name was killed mid-download." >&2
            update_reason="timeout"
        fi
        if (( update_rc == 0 )); then
            local verify_rc=0
            mas_is_outdated "$id" || verify_rc=$?
            case "$verify_rc" in
                0) update_rc=1; update_reason="still-outdated"
                   echo "⚠️ $name is still reported as outdated after the upgrade." >&2 ;;
                2) update_rc=1; update_reason="post-check-failed"
                   echo "⚠️ Could not verify the App Store update for $name." >&2 ;;
            esac
        fi
        ;;
    esac

    # Log the real outcome to history.
    # NOT named 'status': that is a read-only special parameter in zsh (a
    # synonym for $?), and assigning to it is a fatal error that killed this
    # function right here - before the history entry, the cache rebuild and
    # the final progress line below ever ran.
    timestamp=$(date +%s)
    entry_status="ok"
    (( update_rc == 0 )) || entry_status="fail"

    # Format: timestamp|source|name|old_ver|new_ver|id|status|reason
    if append_history_log "$timestamp|$type|$name|$old_ver|$new_ver|$id|$entry_status|$update_reason"; then
        echo "📝 Added to history log ($entry_status)."
    fi

    # Menu data is cached, so it must be rebuilt before the refresh below -
    # and before the "done"/"failed" progress line below it, so a reader
    # that treats "done" as "safe to re-check the outdated list now"
    # (GuideApp does, to show a per-row Updated/Failed result) never reads a
    # still-stale cache and reports a real success as a failure.
    #
    # Scoped to this item's own entries, not the whole cache: everything
    # between the upgrade finishing and the "done" line below is time the row
    # spends on "Güncelleniyor" with the work already done, and a full
    # collect_cache_data spent most of it re-fetching things one package
    # cannot have changed - homepages included. See collect_cache_for_item
    # (lib/cache.sh) for what it does refresh, and why it holds the "cache"
    # lock while it writes.
    collect_cache_for_item "$type" "$id"

    # This run's own account of itself, and the only one GuideApp reads for a
    # row it launched headlessly: written after the cache refresh above (a
    # reader that takes this as "now go look at the list" must not find a
    # stale one) and before the progress line below (a terminal-mode run is
    # resolved off that line, and the record has to be there when it is).
    result_write "$type" "$id" "$name" "$( (( update_rc == 0 )) && print ok || print fail )" "$update_reason"

    progress_write "$( (( update_rc == 0 )) && print done || print failed )" "single" "$name" "" ""

    echo "---------------------------"
    if (( update_rc == 0 )); then
        echo "✅ Update Complete!"
    else
        echo "❌ Update FAILED for $name (exit $update_rc). Logged as failed." >&2
    fi
    echo "Done!"
    sleep 1
    exit 0
}

# --- CASK CONFLICT REPAIR ---
# Safely backs up an existing colliding .app bundle under $APP_DIR/backups and
# reinstalls the Homebrew cask with --force. If brew fails, the backup is
# restored automatically so the application is never lost.
run_mode_repair_cask_conflict() {
    local token="$1" app_path="$2"

    if [[ ! "$token" =~ ^[a-z0-9@._-]+$ ]]; then
        echo "❌ Invalid cask token: $token" >&2
        exit 1
    fi
    if [[ "$app_path" != *.app ]] || [[ "$app_path" == /Applications/Setapp/* ]]; then
        echo "❌ Refusing to touch path: $app_path" >&2
        exit 1
    fi
    if [[ "$app_path" != /Applications/* && "$app_path" != "$HOME"/Applications/* ]]; then
        echo "❌ App path must be under /Applications or ~/Applications: $app_path" >&2
        exit 1
    fi

    if ! acquire_lock "brew-upgrade" 300; then
        echo "❌ Another Homebrew upgrade is holding the lock." >&2
        exit 1
    fi

    local backup_path=""
    if [[ -d "$app_path" ]]; then
        local backup_dir="$APP_DIR/backups"
        mkdir -p "$backup_dir" || { release_lock "brew-upgrade"; exit 1; }
        local app_base="${app_path:t}"
        backup_path="$backup_dir/${app_base%.app}-$(date +%Y%m%d-%H%M%S).app"
        echo "📦 Backing up $app_path -> $backup_path"
        if ! mv "$app_path" "$backup_path"; then
            echo "❌ Could not move $app_path to backup." >&2
            release_lock "brew-upgrade"
            exit 1
        fi
    fi

    local rc=0
    echo "🔧 Reinstalling cask '$token' with --force..."
    brew reinstall --cask --force "$token" || rc=$?

    if (( rc != 0 )); then
        if [[ -n "$backup_path" && -d "$backup_path" && ! -d "$app_path" ]]; then
            echo "↩️ Restoring backup $backup_path -> $app_path" >&2
            mv "$backup_path" "$app_path" || true
        fi
        release_lock "brew-upgrade"
        exit "$rc"
    fi

    release_lock "brew-upgrade"
    collect_cache_for_item "cask" "$token"
    echo "✅ Repaired $token (backup kept at: ${backup_path:-none})"
    exit 0
}

# --- OTHER PACKAGE UPDATE ---
# One package from npm, pipx, uv, cargo or go, through that manager's own
# update command (run_other_package_update, lib/updaters.sh). The package has
# to be one the last scan found: the name is looked up in the other_packages
# cache entry before anything runs, so this can only ever update something
# that is really installed, with a fixed command per source.
run_mode_tool() {
    local source="$3" name="$4" line location rc=0

    progress_write "running" "single" "$name" "" ""

    if [[ -z "$name" ]] || ! other_package_is_updatable "$source" "$name"; then
        echo "❌ $name ($source) cannot be updated from here." >&2
        exit 1
    fi
    if ! line=$(other_package_line "$source" "$name"); then
        echo "❌ $name ($source) is not in the last scan. Refresh, then try again." >&2
        exit 1
    fi
    local -a fields=("${(@s:|:)line}")
    location="${fields[4]}"
    local old_ver="${fields[3]}" new_ver="" entry_status="ok" reason=""

    echo "🚀 Updating $name ($source)..."
    echo "---------------------------"
    run_other_package_update "$source" "$name" "$location" || rc=$?

    # Only this source's view can have changed.
    if acquire_lock "cache" "$CACHE_LOCK_WAIT"; then
        cache_refresh_entry "other_packages" collect_other_packages
        cache_refresh_entry "other_outdated" collect_other_outdated
        release_lock "cache"
    fi

    # The version the rescan now sees, for the history line.
    if line=$(other_package_line "$source" "$name"); then
        local -a after=("${(@s:|:)line}")
        new_ver="${after[3]}"
    fi
    (( rc == 0 )) || { entry_status="fail"; reason="command-failed"; }

    # Same eight fields as every other writer (CACHE_FORMAT.md); the source
    # is the package manager's own name, which GuideApp reads back as such.
    # The identifier is the go module path where there is one.
    local identifier="$name"
    [[ "$source" == "go" && -n "$location" ]] && identifier="$location"
    if append_history_log "$EPOCHSECONDS|$source|$name|${old_ver:-?}|${new_ver:-?}|$identifier|$entry_status|$reason"; then
        echo "📝 Added to history log ($entry_status)."
    fi

    echo "---------------------------"
    if (( rc == 0 )); then
        progress_write "done" "single" "$name" "" ""
        echo "✅ Update Complete!"
    else
        progress_write "failed" "single" "$name" "" ""
        echo "❌ Update FAILED for $name (exit $rc)." >&2
    fi
    echo "Done!"
    sleep 1
    exit $rc
}

# --- PLUGIN UPDATE SECTION ---
# Replaces the running engine: the main script plus every file in LIB_NAMES,
# as one all-or-nothing set (install_engine_files, lib/selfupdate.sh).
# setup_mac.sh/uninstall.sh are handled
# separately and best-effort, since a stale copy of either does not affect
# the engine that is actually running right now.
run_mode_plugin() {
    # The engine GuideApp ships lives in its code-signed app bundle and is
    # updated with the app. Replacing it here would write into that bundle
    # (breaking its signature) and put the new library in $APP_DIR/lib, where
    # the bundled script never reads it. See engine_is_self_updatable.
    if ! engine_is_self_updatable; then
        rm -f "$PENDING_FLAG"
        if [[ "$MODE" == "plugin" ]]; then
            echo "ℹ️ This engine ships inside Mac Software Manager and is updated with the app."
            sleep 1
            exit 0
        fi
        return 0
    fi

    if [[ -f "$PENDING_FLAG" ]]; then
        echo "🚀 Updating toolkit components..."

        for component in "setup_mac.sh" "uninstall.sh"; do
            COMPONENT_TMP="$(mktemp "${TMPDIR:-/tmp}/${component}.XXXXXX")"
            if download_verified "$component" "$COMPONENT_TMP"; then
                mv "$COMPONENT_TMP" "$APP_DIR/$component" && chmod +x "$APP_DIR/$component"
            else
                echo "⚠️ Skipping $component: keeping the currently installed copy."
                rm -f "$COMPONENT_TMP"
            fi
        done

        # All-or-nothing download, verify and swap: lib/selfupdate.sh.
        if install_engine_files; then
            rm -f "$PENDING_FLAG"
            echo "✅ Toolkit updated successfully."

            # If only updating plugin, refresh and exit
            if [[ "$MODE" == "plugin" ]]; then
                echo "Done!"
                sleep 1
                exit 0
            else
                echo "➡️ Proceeding with system apps..."
            fi
        else
            echo "❌ Plugin update aborted: not every engine file passed verification. The running version was left untouched."
            if [[ "$MODE" == "plugin" ]]; then
                notify "Plugin update failed integrity check."
                sleep 2
                exit 1
            fi
            echo "➡️ Proceeding with system apps..."
        fi
    elif [[ "$MODE" == "plugin" ]]; then
        echo "ℹ️ No pending plugin updates found."
        sleep 1
        exit 0
    fi
}

# --- SYSTEM UPDATE SECTION ---
run_mode_system() {
	echo "🚀 Starting System Update (Homebrew & MAS)..."
	echo "---------------------------"

	# Fast path. The background refresh pulls Homebrew metadata and rebuilds
	# the outdated lists on its own schedule (collect_cache_data), so in the
	# common case the list on screen is already current: upgrade exactly
	# that, straight away, instead of pulling the metadata again and
	# re-deriving the same list first. The full pull still happens whenever
	# the last one is older than BREW_METADATA_TTL (or never happened).
	if brew_metadata_fresh; then
		echo "⚡ Homebrew metadata is fresh - skipping 'brew update'."
	else
		progress_write "running" "brew-update" "" "" ""
		echo "📦 Updating Homebrew Database..."
		if ! brew_update_with_retry; then
			echo "❌ Error: Homebrew update failed after multiple retries."
			notify "Homebrew failed to refresh after several retries - the update did not run." "Update Failed"
			exit 1
		fi
	fi

	# Analyze pending updates to create a snapshot before upgrading
	progress_write "running" "analyze" "" "" ""
	echo "🔍 Analyzing pending updates..."
    if ! acquire_lock "cache" "$CACHE_LOCK_WAIT"; then
        echo "A cache refresh is already running. Try again." >&2
        exit 1
    fi

	# The cached list is only reused when it is younger than its own TTL AND
	# was built after the latest metadata pull - a pull that just happened
	# above makes it stale by definition. A failed query skips that source
	# and is reported separately from an empty, successful result.
	typeset brew_outdated_list=""
    integer precheck_failures=0
    if [[ ! -f "$CACHE_DIR/brew_outdated_query_failed" ]] &&
        cache_fresh "brew_outdated" "$CACHE_TTL_UPDATES" &&
        (( $(cache_mtime "brew_outdated") >= $(cache_mtime "brew_metadata") )) &&
        brew_outdated_list="$(cache_get "brew_outdated")"; then
        :
    elif brew_outdated_list="$(brew_outdated_normalized)"; then
        cache_put "brew_outdated" "$brew_outdated_list" || true
    else
        echo "⚠️ Could not check Homebrew updates. Skipping Homebrew." >&2
        cache_record_query_failure "brew_outdated" || true
        brew_outdated_list=""
        (( ++precheck_failures ))
    fi
	typeset -a update_log_buffer
	integer count_brew_pending=0
    integer count_mas_pending=0
	timestamp=$(date +%s)

	# Structured 'brew outdated --json=v2' data: src|token|old|new|pinned
    typeset -a brew_formula_targets brew_cask_targets
    typeset -a outdated_fields
	for line in "${(@f)brew_outdated_list}"; do
		[[ -n "$line" ]] || continue
		outdated_fields=("${(@s:|:)line}")
		(( ${#outdated_fields[@]} >= 5 )) || continue

		src="${outdated_fields[1]}"
		name="${outdated_fields[2]}"
		old_ver="${outdated_fields[3]}"
		new_ver="${outdated_fields[4]}"

		# Pinned formulae must never be upgraded
		if [[ "${outdated_fields[5]}" == "1" ]]; then
			echo "📌 Skipping pinned formula: $name"
			continue
		fi

		# Check if ignored (skip adding to updates)
		if [[ "$src" == "cask" ]] && is_ignored "cask" "$name"; then
			 echo "🚫 Skipping ignored cask: $name"
			 continue
		fi

		case "$src" in
			brew|formula) src=brew; brew_formula_targets+=("$name") ;;
			cask) brew_cask_targets+=("$name") ;;
			*) continue ;;
		esac
		# 6th field mirrors the token so the post-upgrade check can key on it
		update_log_buffer+=("$timestamp|$src|$name|$old_ver|$new_ver|$name")
		((++count_brew_pending))
	done

	# Parse 'mas outdated' output
	if [[ "$MAS_ENABLED" == "1" ]] && command -v mas &> /dev/null; then
		# Same reuse rule as brew_outdated above (no metadata pull to compare
		# against here). stderr goes to /dev/null to suppress mas warnings.
        if [[ ! -f "$CACHE_DIR/mas_outdated_query_failed" ]] &&
            cache_fresh "mas_outdated" "$CACHE_TTL_UPDATES" &&
            raw_mas_outdated="$(cache_get "mas_outdated")"; then
            :
        elif raw_mas_outdated=$(run_with_timeout "$MAS_QUERY_TIMEOUT" mas outdated 2>/dev/null); then
            cache_put "mas_outdated" "$raw_mas_outdated" || true
        else
            echo "⚠️ Could not check App Store updates. Skipping the App Store." >&2
            cache_record_query_failure "mas_outdated" || true
            raw_mas_outdated=""
            (( ++precheck_failures ))
        fi
		for line in "${(@f)raw_mas_outdated}"; do
			# Ignore non-application lines. Valid lines MUST start with a number (App ID)
			trimmed_line="${line#"${line%%[![:space:]]*}"}"
			[[ ! "$trimmed_line" =~ ^[0-9]+ ]] && continue

			# Extract ID (First word) - safe string manipulation
			app_id=${trimmed_line%% *}

			# Skip ignored apps before adding to log buffer
			if is_ignored "mas" "$app_id"; then
				continue
			fi

			# Extract Version Info (Content inside the LAST parentheses)
			# Uses printf for safety against special chars, greedily removes up to last open paren
			ver_info=$(printf '%s\n' "$line" | sed -E 's/.*\(//; s/\)$//')

			# Clean Name using shared function
			app_name=$(clean_mas_name "$line")
			# History records are pipe-delimited: a name may not contain one
			app_name="${app_name//|/}"

			# Split Versions (Old -> New)
			if [[ "$ver_info" == *"->"* ]]; then
				old_ver=${ver_info%% ->*}
				new_ver=${ver_info##*-> }
			else
				old_ver="?"
				new_ver="$ver_info"
			fi

			# Add to buffer
			update_log_buffer+=("$timestamp|mas|$app_name|$old_ver|$new_ver|$app_id")
			((++count_mas_pending))
		done
	fi

    release_lock "cache"

	# Execute updates
	echo "🍺 Upgrading Homebrew Formulae and Casks ($count_brew_pending pending)..."

    # Leave cask renames to Homebrew. Its diagnostics identify which
    # token to verify without uninstalling the existing application.
    typeset -A renamed_casks
    typeset cask_rename_pattern='Cask ([^[:space:]]+) was renamed to ([^[:space:]]+)'
    integer formula_upgrade_rc=0 cask_upgrade_rc=0
    typeset cask_upgrade_output=""
    if (( count_brew_pending > 0 )); then
        progress_write "running" "brew-upgrade" "" "0" "$count_brew_pending"
    else
        echo "✨ No Homebrew updates to install (ignored apps skipped)."
    fi

    # A token can name both package types. Give each batch its own explicit
    # kind, and preserve Homebrew's status through the progress filter.
    if (( ${#brew_formula_targets[@]} > 0 )); then
        (
            brew upgrade --formula -- "${brew_formula_targets[@]}" 2>&1 | progress_tap "brew-upgrade" "$count_brew_pending"
            exit ${pipestatus[1]}
        ) >/dev/null || formula_upgrade_rc=$?
        if (( formula_upgrade_rc != 0 )); then
            echo "⚠️ 'brew upgrade --formula' exited with status $formula_upgrade_rc. Verifying package by package..."
        fi
    fi
    if (( ${#brew_cask_targets[@]} > 0 )); then
        cask_upgrade_output=$(
            brew upgrade --cask --greedy -- "${brew_cask_targets[@]}" 2>&1 |
                progress_tap "brew-upgrade" "$count_brew_pending" "${#brew_formula_targets[@]}"
            exit ${pipestatus[1]}
        ) || cask_upgrade_rc=$?
        if (( cask_upgrade_rc != 0 )); then
            echo "⚠️ 'brew upgrade --cask' exited with status $cask_upgrade_rc. Verifying package by package..."
        fi
    fi

    for line in "${(@f)cask_upgrade_output}"; do
        if [[ "$line" =~ $cask_rename_pattern ]]; then
            renamed_casks[$match[1]]="${match[2]%.}"
        fi
    done
    if [[ "$cask_upgrade_output" == *"already an App at"* ]]; then
        echo "⚠️ An app already exists at the destination Homebrew reported. Review the existing app before retrying."
    fi

	if [[ "$CLEANUP_ENABLED" == "1" ]]; then
		progress_write "running" "cleanup" "" "" ""
		echo "🧹 Cleaning up..."
		brew cleanup --prune=all || true
	else
		echo "⏭️ Skipping cleanup (disabled in preferences)."
	fi

	if [[ "$MAS_ENABLED" == "1" ]] && command -v mas &> /dev/null; then
		progress_write "running" "mas-upgrade" "" "" "$count_mas_pending"
		echo "🍎 Updating App Store Applications ($count_mas_pending pending)..."

		# Check if we have any ignored MAS apps
		has_ignored_mas=false
		if [[ -f "$IGNORED_FILE" ]] && grep -q "^mas|" "$IGNORED_FILE" 2>/dev/null; then
			has_ignored_mas=true
		fi

		if [[ "$has_ignored_mas" == "true" ]]; then
			# Update each non-ignored app individually to respect ignore list
			echo "   (Updating apps individually to respect ignore list)"
			# The list analyzed above, not a second 'mas outdated' query.
			printf '%s\n' "$raw_mas_outdated" | while read -r line; do
				trimmed_line="${line#"${line%%[![:space:]]*}"}"
				[[ ! "$trimmed_line" =~ ^[0-9]+ ]] && continue
				app_id=${trimmed_line%% *}
				# Skip if this app is in our ignore list
				if grep -qE "^mas\|${app_id}(\||$)" "$IGNORED_FILE" 2>/dev/null; then
					continue
				fi
				progress_write "running" "mas-upgrade" "$(clean_mas_name "$line")" "" "$count_mas_pending"
				# A bare '|| true' here would hide both real errors and the
				# timeout; the verification step below decides pass/fail, so
				# the run still continues - it just says what went wrong.
				integer mas_rc=0
				run_with_timeout "$MAS_UPGRADE_TIMEOUT" mas upgrade "$app_id" || mas_rc=$?
				if (( mas_rc == TIMEOUT_EXIT_STATUS )); then
					echo "⏱️ Timed out after ${MAS_UPGRADE_TIMEOUT}s: 'mas upgrade $app_id' was killed mid-download."
				elif (( mas_rc != 0 )); then
					echo "⚠️ 'mas upgrade $app_id' failed (exit $mas_rc)."
				fi
			done || true
		else
			# No ignored apps, use faster bulk upgrade
			integer mas_rc=0
			run_with_timeout "$MAS_UPGRADE_TIMEOUT" mas upgrade || mas_rc=$?
			if (( mas_rc == TIMEOUT_EXIT_STATUS )); then
				echo "⏱️ Timed out after ${MAS_UPGRADE_TIMEOUT}s: bulk 'mas upgrade' was killed mid-download."
				echo "   Apps left unfinished stay on the outdated list and are retried on the next run."
			elif (( mas_rc != 0 )); then
				echo "⚠️ 'mas upgrade' failed (exit $mas_rc)."
			fi
		fi
	fi

	# Re-read what is still outdated, once. The same lists serve the verify
	# pass below and go straight into the cache GuideApp reads, so the rows
	# resolve without a second round of queries. Keep the old cache on query
	# failure and record that the affected updates could not be verified.
	progress_write "running" "verify" "" "" ""
	typeset post_brew_outdated="" post_mas_outdated=""
	integer brew_verified=0 mas_verified=0
    if acquire_lock "cache" "$CACHE_LOCK_WAIT"; then
        if (( count_brew_pending > 0 )); then
            if post_brew_outdated="$(brew_outdated_normalized)"; then
                brew_verified=1
                cache_put "brew_outdated" "$post_brew_outdated" || true
            else
                cache_record_query_failure "brew_outdated" || true
                post_brew_outdated=""
            fi
        fi
        if (( count_mas_pending > 0 )) && [[ "$MAS_ENABLED" == "1" ]] && command -v mas &> /dev/null; then
            if post_mas_outdated="$(run_with_timeout "$MAS_QUERY_TIMEOUT" mas outdated 2>/dev/null)"; then
                mas_verified=1
                cache_put "mas_outdated" "$post_mas_outdated" || true
            else
                cache_record_query_failure "mas_outdated" || true
                post_mas_outdated=""
            fi
        fi
        release_lock "cache"
    fi

	# Verify the outcome before writing history.
	# Anything still on the outdated list did NOT update, whatever brew/mas returned.
	integer count_failed=0 count_unverified=0
	if [[ ${#update_log_buffer[@]} -gt 0 ]]; then
		echo "🔎 Verifying results..."

		# NOTE: the map key must be built in a variable first. An unquoted
		# '|' inside an assignment subscript is parsed as a pipe by zsh.
		typeset -A still_outdated
		typeset map_key="" verify_line="" verify_trimmed="" renamed_to="" renamed_key=""
		typeset -a verify_fields
		for verify_line in "${(@f)post_brew_outdated}"; do
			[[ -n "$verify_line" ]] || continue
			verify_fields=("${(@s:|:)verify_line}")
			map_key="${verify_fields[1]}|${verify_fields[2]}"
			still_outdated[$map_key]=1
		done
		# Same id extraction as mas_ids_from (lib/updaters.sh).
		for verify_line in "${(@f)post_mas_outdated}"; do
			verify_trimmed="${verify_line#"${verify_line%%[![:space:]]*}"}"
			[[ "$verify_trimmed" =~ ^[0-9]+ ]] || continue
			map_key="mas|${verify_trimmed%% *}"
			still_outdated[$map_key]=1
		done

		typeset -a verified_log
		typeset -a entry_fields
		for entry in "${update_log_buffer[@]}"; do
			entry_fields=("${(@s:|:)entry}")
			entry_src="${entry_fields[2]}"
			entry_name="${entry_fields[3]}"
			entry_id="${entry_fields[6]}"
			entry_status="ok"
			entry_reason=""
			map_key="$entry_src|$entry_id"
			renamed_to=""
			[[ "$entry_src" == "cask" ]] && renamed_to="${renamed_casks[$entry_id]}"
			renamed_key="cask|$renamed_to"

			if [[ -n "$renamed_to" ]] && (( cask_upgrade_rc != 0 )); then
				entry_reason="cask-rename-failed"
				echo "   ❌ Homebrew did not confirm the rename from $entry_name to $renamed_to. Review the Homebrew error before retrying."
			elif { [[ "$entry_src" == "mas" ]] && (( ! mas_verified )); } ||
			   { [[ "$entry_src" != "mas" ]] && (( ! brew_verified )); }; then
				entry_reason="post-check-failed"
				((++count_unverified))
				echo "   ⚠️ Could not verify whether $entry_name updated."
			elif [[ -n "${still_outdated[$map_key]}" || ( -n "$renamed_to" && -n "${still_outdated[$renamed_key]}" ) ]]; then
				entry_reason="still-outdated"
				echo "   ❌ $entry_name is still outdated - recording as failed."
			fi

			if [[ -n "$entry_reason" ]]; then
				entry_status="fail"
				((++count_failed))
			fi

			# Format: timestamp|source|name|old_ver|new_ver|id|status|reason
			verified_log+=("$entry|$entry_status|$entry_reason")
		done

		mkdir -p "$(dirname "$HISTORY_FILE")"

		if append_history_log "${verified_log[@]}"; then
		    echo "📝 Logged ${#verified_log[@]} updates ($((${#verified_log[@]} - count_failed)) ok, $count_failed failed)."
        else
            echo "❌ Failed to write to history file."
        fi
    fi

    # The outdated lists were already stored above; refresh only the
    # installed lists an upgrade can change (collect_cache_after_bulk_run).
    echo "🗂️ Refreshing cached data..."
    collect_cache_after_bulk_run "$(( count_brew_pending > 0 ))" "$(( count_mas_pending > 0 ))"

    # A clean completion requires a verified result for every attempted item.
    progress_write_completion "$(( count_failed + precheck_failures ))" \
        "$(( count_brew_pending + count_mas_pending + precheck_failures ))"

    echo "---------------------------"
    integer count_updated=$(( count_brew_pending + count_mas_pending - count_failed ))
    if (( precheck_failures > 0 )); then
        summary="Could not check updates for $precheck_failures source(s). Updated: $count_updated. Failed or unverified: $count_failed."
        echo "⚠️ $summary"
        notify "$summary" "Update Finished With Errors"
    elif (( count_unverified > 0 )); then
        summary="Could not verify $count_unverified update(s). $(( count_failed - count_unverified )) item(s) are still outdated."
        echo "⚠️ $summary"
        notify "$summary See History in the menu for details." "Update Finished With Errors"
    elif (( count_failed > 0 )); then
        echo "⚠️ Update finished with $count_failed failed item(s). See history for details."
        notify "$count_failed item(s) failed to update. See History in the menu for details." "Update Finished With Errors"
    elif (( count_updated > 0 )); then
        echo "✅ Update Complete!"
        notify "$count_updated package(s) updated successfully." "Update Complete"
    else
        echo "✅ Update Complete!"
        notify "Everything was already up to date." "Update Complete"
    fi
    echo "Done!"
    sleep 1
    exit 0
}
