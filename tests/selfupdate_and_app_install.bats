load "test_helper"

@test "verify_download rejects a file whose checksum does not match remote SHA256SUMS" {
    local sample="$BATS_TEST_TMPDIR/sample.sh"
    printf 'echo ok\n' > "$sample"

    run run_zsh_snippet '
        DOWNLOAD_SOURCE="primary"
        URL_PRIMARY_BASE="https://example.invalid/primary"
        URL_BACKUP_BASE=""
        remote_expected_hash() {
            print -r -- "0000000000000000000000000000000000000000000000000000000000000000"
        }
        verify_download "lib/utils.sh" "'"$sample"'" ""
    '
    [ "$status" -eq 1 ]
    assert_contains "checksum mismatch" "$output"
}

@test "verify_download rejects a mismatch between primary and backup SHA256SUMS" {
    local sample="$BATS_TEST_TMPDIR/sample.sh"
    printf 'echo ok\n' > "$sample"
    local actual
    actual="$(shasum -a 256 "$sample" | awk '{print $1}')"

    run run_zsh_snippet '
        DOWNLOAD_SOURCE="primary"
        URL_PRIMARY_BASE="https://example.invalid/primary"
        URL_BACKUP_BASE="https://example.invalid/backup"
        remote_expected_hash() {
            if [[ "$1" == *"primary"* ]]; then
                print -r -- "'"$actual"'"
            else
                print -r -- "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff"
            fi
        }
        verify_download "lib/utils.sh" "'"$sample"'" ""
    '
    [ "$status" -eq 1 ]
    assert_contains "different checksums" "$output"
}

@test "verify_app_replacement rejects mismatched CFBundleIdentifier" {
    local installed="$BATS_TEST_TMPDIR/Installed.app"
    local downloaded="$BATS_TEST_TMPDIR/Downloaded.app"
    mkdir -p "$installed/Contents" "$downloaded/Contents"

    run run_zsh_snippet '
        codesign() { return 0; }
        spctl() { return 0; }
        codesign_team_id() { print -r -- "TEAM123456"; }
        verify_sparkle_ed_signature() { return 2; }
        plist_value() {
            local p="$1" key="$2"
            if [[ "$key" == "CFBundleIdentifier" ]]; then
                [[ "$p" == *"Installed.app"* ]] && print -r -- "com.example.one" || print -r -- "com.example.two"
                return 0
            fi
            print -r -- "2.0"
        }
        verify_app_replacement "'"$installed"'" "'"$downloaded"'" "2.0" "" ""
    '
    [ "$status" -eq 1 ]
    assert_contains "Bundle identifier mismatch" "$output"
}

@test "verify_app_replacement rejects an empty downloaded version when expected_version is set" {
    local installed="$BATS_TEST_TMPDIR/Installed.app"
    local downloaded="$BATS_TEST_TMPDIR/Downloaded.app"
    mkdir -p "$installed/Contents" "$downloaded/Contents"

    run run_zsh_snippet '
        codesign() { return 0; }
        spctl() { return 0; }
        codesign_team_id() { print -r -- "TEAM123456"; }
        verify_sparkle_ed_signature() { return 2; }
        plist_value() {
            local p="$1" key="$2"
            if [[ "$key" == "CFBundleIdentifier" ]]; then
                print -r -- "com.example.same"
                return 0
            fi
            return 1
        }
        verify_app_replacement "'"$installed"'" "'"$downloaded"'" "2.0" "" ""
    '
    [ "$status" -eq 1 ]
    assert_contains "Version mismatch" "$output"
}
