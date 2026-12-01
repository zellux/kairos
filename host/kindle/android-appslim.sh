#!/bin/sh
# Disable known dead-on-Kindle vendor push and telemetry receivers/services on
# third-party Android apps using pm disable (APK signatures remain untouched).
# Every change is recorded in /data/system/kairos-appslim.disabled and can be
# undone with `android-appslim.sh restore [PACKAGE]`.
#
#   android-appslim.sh [--dry-run] [--auto] [--expect-init ID] apply [PACKAGE]
#   android-appslim.sh [--expect-init ID] status [PACKAGE]
#   android-appslim.sh [--dry-run] [--expect-init ID] restore [PACKAGE]
set -eu

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
LEDGER=/data/system/kairos-appslim.disabled
SEEN_FILE=/data/system/kairos-appslim.seen
OPTOUT_FILE=/data/system/kairos-appslim.optout

DRY_RUN=0
AUTO_MODE=0
EXPECT_INIT=
TIMEOUT_S=20

while [ "$#" -gt 0 ]; do
    case "$1" in
        --dry-run) DRY_RUN=1; shift ;;
        --auto) AUTO_MODE=1; shift ;;
        --expect-init)
            [ "$#" -ge 2 ] && [ -n "$2" ] || { echo 'missing --expect-init value' >&2; exit 1; }
            EXPECT_INIT=$2
            shift 2 ;;
        -h|--help)
            echo 'usage: android-appslim.sh [--dry-run] [--auto] [--expect-init ID] <apply|status|restore> [PACKAGE]'
            exit 0 ;;
        --) shift; break ;;
        -*) echo "Unknown option: $1" >&2; exit 1 ;;
        *) break ;;
    esac
done

ACTION=${1:-status}
TARGET_PKG=${2:-}
[ "$#" -le 2 ] || { echo 'too many arguments' >&2; exit 1; }
case "$ACTION" in apply|status|restore) ;; *) echo "Unknown action: $ACTION" >&2; exit 1 ;; esac

valid_pkg() {
    case "$1" in
        ''|*[!A-Za-z0-9._]*|.*|*.) return 1 ;;
    esac
    case "$1" in
        android|com.android.*|org.kairos.launcher) return 1 ;;
    esac
    return 0
}

valid_component() {
    case "$1" in
        ''|*[!A-Za-z0-9._$/-]*) return 1 ;;
        */*) ;;
        *) return 1 ;;
    esac
    comp_pkg=${1%%/*}
    comp_cls=${1#*/}
    [ -n "$comp_cls" ] && valid_pkg "$comp_pkg"
}

if [ -n "$TARGET_PKG" ] && ! valid_pkg "$TARGET_PKG"; then
    echo "Refusing unsupported or protected package: $TARGET_PKG" >&2
    exit 1
fi

appslim_android() {
    if [ -n "$EXPECT_INIT" ]; then
        busybox timeout "$TIMEOUT_S" "$SCRIPT_DIR/android-shell.sh" --expect-init "$EXPECT_INIT" -- "$@"
    elif command -v busybox >/dev/null 2>&1; then
        busybox timeout "$TIMEOUT_S" "$SCRIPT_DIR/android-shell.sh" "$@"
    else
        "$SCRIPT_DIR/android-shell.sh" "$@"
    fi
}

appslim_list_third_party() {
    raw=$(appslim_android /system/bin/cmd package list packages -3 --user 0 2>/dev/null ||
        appslim_android /system/bin/pm list packages -3 2>/dev/null) || return 1
    printf '%s\n' "$raw" | awk '
        sub(/^package:/, "") {
            gsub(/\r$/, "")
            if ($0 != "" && $0 != "android" && $0 !~ /^com\.android\./ && $0 != "org.kairos.launcher") {
                print $0
            }
        }
    ' | sort -u
}

# Parse dumpsys package output for one package. Emits:
#   STAMP <lastUpdateTime>
#   CANDIDATE <pkg>/<class>
# Only Receiver and Service Resolver Table entries matching the conservative
# dead-on-Kindle SDK allowlist and not already disabled are emitted.
appslim_parse_dumpsys() {
    awk -v pkg="$1" '
    function normalize(cls) {
        if (substr(cls, 1, 1) == ".") return pkg cls
        return cls
    }
    function is_slim_target(cls) {
        if (cls ~ /^com\.xiaomi\.(mipush|push)\./) return 1
        if (cls ~ /^com\.huawei\.(hms\.push|hms\.support\.api\.push|android\.hms\.push)\./) return 1
        if (cls ~ /^com\.hihonor\.push\./) return 1
        if (cls ~ /^com\.(heytap\.(msp\.push|mcs)|coloros\.mcs)\./) return 1
        if (cls ~ /^com\.vivo\.push\./) return 1
        if (cls ~ /^com\.meizu\.cloud\.pushsdk\./) return 1
        if (cls ~ /^com\.google\.firebase\.(iid|messaging)\./) return 1
        if (cls ~ /^com\.google\.android\.(c2dm|gms\.measurement)\./) return 1
        if (cls ~ /^com\.tencent\.(android\.tpush|tpns|xg)\./) return 1
        if (cls ~ /^cn\.(jpush\.android|jiguang\.push)\./) return 1
        if (cls ~ /^com\.(igexin\.sdk|getui\.gtc)\./) return 1
        if (cls ~ /^com\.umeng\.message\./) return 1
        if (cls ~ /^org\.android\.agoo\./) return 1
        if (cls ~ /^com\.taobao\.(accs|agoo)\./) return 1
        if (cls ~ /^com\.baidu\.android\.pushservice\./) return 1
        if (cls == "androidx.profileinstaller.ProfileInstallReceiver") return 1
        return 0
    }
    {
        sub(/\r$/, "")
        if ($0 ~ /^[^ ]/) {
            in_pkg = 0
            in_disabled = 0
            if ($0 ~ /^(Receiver|Service) Resolver Table:/) section = "resolver"
            else if ($0 ~ /^Packages:/) section = "packages"
            else section = ""
            next
        }
        if (section == "resolver") {
            if (NF >= 2 && index($2, pkg "/") == 1) {
                cls = normalize(substr($2, length(pkg) + 2))
                if (cls ~ /^[A-Za-z0-9._$-]+$/) candidates[cls] = 1
            }
            next
        }
        if (section == "packages") {
            if ($0 ~ /^  Package \[/) {
                in_disabled = 0
                in_pkg = (index($0, "Package [" pkg "]") > 0)
                next
            }
            if (!in_pkg) next
            if ($0 ~ /^    lastUpdateTime=/) {
                stamp = $0
                sub(/^    lastUpdateTime=/, "", stamp)
                gsub(/[[:space:]]+/, "_", stamp)
                next
            }
            if ($0 ~ /^      disabledComponents:/) {
                in_disabled = 1
                next
            }
            if (in_disabled) {
                if ($0 ~ /^        [^ ]/) {
                    dcls = $1
                    dcls = normalize(dcls)
                    disabled[dcls] = 1
                } else {
                    in_disabled = 0
                }
            }
        }
    }
    END {
        if (stamp == "") stamp = "unknown"
        print "STAMP " stamp
        for (cls in candidates) {
            if (!(cls in disabled) && is_slim_target(cls)) {
                print "CANDIDATE " pkg "/" cls
            }
        }
    }
    '
}

appslim_read_state_file() {
    appslim_android /system/bin/sh -c 'if [ -r "$1" ]; then cat "$1"; fi' sh "$1"
}

appslim_write_state_file() {
    appslim_android /system/bin/sh -c '
        set -e
        tmp="$1.tmp"
        cat >"$tmp"
        chmod 0644 "$tmp"
        mv "$tmp" "$1"
    ' sh "$1"
}

appslim_disable_components() {
    appslim_android /system/bin/sh -c '
        set -eu
        while IFS= read -r comp; do
            [ -n "$comp" ] || continue
            if pm disable --user 0 "$comp" >/dev/null 2>&1 || pm disable "$comp" >/dev/null 2>&1; then
                printf "DISABLED %s\n" "$comp"
            else
                printf "SKIP %s\n" "$comp" >&2
            fi
        done
    '
}

appslim_enable_components() {
    appslim_android /system/bin/sh -c '
        set -eu
        while IFS= read -r comp; do
            [ -n "$comp" ] || continue
            if pm enable --user 0 "$comp" >/dev/null 2>&1 || pm enable "$comp" >/dev/null 2>&1; then
                printf "ENABLED %s\n" "$comp"
            else
                printf "FAILED %s\n" "$comp" >&2
            fi
        done
    '
}

TMPDIR_SLIM=$(mktemp -d)
trap 'rm -rf "$TMPDIR_SLIM"' EXIT

case "$ACTION" in
    status)
        appslim_read_state_file "$LEDGER" >"$TMPDIR_SLIM/ledger"
        if [ -n "$TARGET_PKG" ]; then
            awk -v p="$TARGET_PKG/" 'index($0, p) == 1 { print }' "$TMPDIR_SLIM/ledger"
        else
            cat "$TMPDIR_SLIM/ledger"
        fi
        exit 0
        ;;

    restore)
        appslim_read_state_file "$LEDGER" >"$TMPDIR_SLIM/ledger"
        appslim_read_state_file "$SEEN_FILE" >"$TMPDIR_SLIM/seen"
        appslim_read_state_file "$OPTOUT_FILE" >"$TMPDIR_SLIM/optout"
        : >"$TMPDIR_SLIM/to_enable"
        : >"$TMPDIR_SLIM/ledger.keep"
        while IFS= read -r comp; do
            [ -n "$comp" ] || continue
            if ! valid_component "$comp"; then
                continue
            fi
            comp_pkg=${comp%%/*}
            if [ -z "$TARGET_PKG" ] || [ "$comp_pkg" = "$TARGET_PKG" ]; then
                printf '%s\n' "$comp" >>"$TMPDIR_SLIM/to_enable"
            else
                printf '%s\n' "$comp" >>"$TMPDIR_SLIM/ledger.keep"
            fi
        done <"$TMPDIR_SLIM/ledger"
        if [ ! -s "$TMPDIR_SLIM/to_enable" ]; then
            echo 'APPSLIM_RESTORE_PASS restored=0'
            exit 0
        fi
        if [ "$DRY_RUN" = 1 ]; then
            sed 's/^/DRY_RUN_ENABLE /' "$TMPDIR_SLIM/to_enable"
            exit 0
        fi
        appslim_enable_components <"$TMPDIR_SLIM/to_enable" >"$TMPDIR_SLIM/enabled_out"
        restored=0
        : >"$TMPDIR_SLIM/restored_pkgs"
        while IFS= read -r comp; do
            if grep -Fqx "ENABLED $comp" "$TMPDIR_SLIM/enabled_out"; then
                restored=$((restored + 1))
                printf '%s\n' "${comp%%/*}" >>"$TMPDIR_SLIM/restored_pkgs"
            else
                printf '%s\n' "$comp" >>"$TMPDIR_SLIM/ledger.keep"
            fi
        done <"$TMPDIR_SLIM/to_enable"
        sort -u "$TMPDIR_SLIM/ledger.keep" | appslim_write_state_file "$LEDGER"
        # Record explicitly restored packages so --auto respects the user's choice.
        cat "$TMPDIR_SLIM/optout" "$TMPDIR_SLIM/restored_pkgs" | sort -u >"$TMPDIR_SLIM/optout.new"
        appslim_write_state_file "$OPTOUT_FILE" <"$TMPDIR_SLIM/optout.new"
        awk 'NR==FNR { drop[$1]=1; next } !($1 in drop)' "$TMPDIR_SLIM/restored_pkgs" "$TMPDIR_SLIM/seen" \
            >"$TMPDIR_SLIM/seen.new"
        appslim_write_state_file "$SEEN_FILE" <"$TMPDIR_SLIM/seen.new"
        echo "APPSLIM_RESTORE_PASS restored=$restored"
        exit 0
        ;;

    apply)
        appslim_list_third_party >"$TMPDIR_SLIM/pkgs"
        if [ -n "$TARGET_PKG" ]; then
            if ! grep -Fqx "$TARGET_PKG" "$TMPDIR_SLIM/pkgs"; then
                echo "Package is not an installed third-party app: $TARGET_PKG" >&2
                exit 1
            fi
            printf '%s\n' "$TARGET_PKG" >"$TMPDIR_SLIM/pkgs"
        fi
        if [ ! -s "$TMPDIR_SLIM/pkgs" ]; then
            echo 'APPSLIM_APPLY_PASS scanned=0 skipped=0 disabled=0'
            exit 0
        fi
        appslim_read_state_file "$LEDGER" >"$TMPDIR_SLIM/ledger"
        appslim_read_state_file "$SEEN_FILE" >"$TMPDIR_SLIM/seen"
        appslim_read_state_file "$OPTOUT_FILE" >"$TMPDIR_SLIM/optout"

        # Explicit apply clears opt-out for the targeted package(s).
        if [ "$AUTO_MODE" = 0 ] && [ "$DRY_RUN" = 0 ] && [ -s "$TMPDIR_SLIM/optout" ]; then
            awk 'NR==FNR { clear[$1]=1; next } !($1 in clear)' "$TMPDIR_SLIM/pkgs" "$TMPDIR_SLIM/optout" \
                >"$TMPDIR_SLIM/optout.new"
            if ! cmp -s "$TMPDIR_SLIM/optout" "$TMPDIR_SLIM/optout.new"; then
                appslim_write_state_file "$OPTOUT_FILE" <"$TMPDIR_SLIM/optout.new"
                mv "$TMPDIR_SLIM/optout.new" "$TMPDIR_SLIM/optout"
            fi
        fi

        cp "$TMPDIR_SLIM/ledger" "$TMPDIR_SLIM/ledger.new"
        cp "$TMPDIR_SLIM/seen" "$TMPDIR_SLIM/seen.new"
        disabled_total=0
        scanned=0
        skipped_seen=0

        while IFS= read -r pkg; do
            [ -n "$pkg" ] || continue
            valid_pkg "$pkg" || continue
            if [ "$AUTO_MODE" = 1 ] && grep -Fqx "$pkg" "$TMPDIR_SLIM/optout"; then
                continue
            fi
            prev_stamp=$(awk -v p="$pkg" '$1 == p { print $2; exit }' "$TMPDIR_SLIM/seen")
            if [ "$AUTO_MODE" = 1 ] && [ -n "$prev_stamp" ]; then
                # Fast check: inspect only lastUpdateTime on warm auto boots if needed.
                # Re-check stamp via dumpsys only if package was not previously recorded,
                # or verify stamp in one dumpsys call when packages are present.
                :
            fi
            appslim_android /system/bin/dumpsys package "$pkg" >"$TMPDIR_SLIM/dumpsys"
            appslim_parse_dumpsys "$pkg" <"$TMPDIR_SLIM/dumpsys" >"$TMPDIR_SLIM/parsed"
            stamp=$(awk '$1 == "STAMP" { print $2; exit }' "$TMPDIR_SLIM/parsed")
            if [ "$AUTO_MODE" = 1 ] && [ -n "$prev_stamp" ] && [ "$prev_stamp" = "$stamp" ]; then
                skipped_seen=$((skipped_seen + 1))
                continue
            fi
            scanned=$((scanned + 1))
            awk '$1 == "CANDIDATE" { print $2 }' "$TMPDIR_SLIM/parsed" | sort -u >"$TMPDIR_SLIM/candidates"
            if [ "$DRY_RUN" = 1 ]; then
                if [ -s "$TMPDIR_SLIM/candidates" ]; then
                    sed 's/^/DRY_RUN_DISABLE /' "$TMPDIR_SLIM/candidates"
                fi
                continue
            fi
            if [ -s "$TMPDIR_SLIM/candidates" ]; then
                appslim_disable_components <"$TMPDIR_SLIM/candidates" >"$TMPDIR_SLIM/disabled_out"
                while IFS= read -r line; do
                    case "$line" in
                        'DISABLED '*)
                            comp=${line#'DISABLED '}
                            if valid_component "$comp"; then
                                printf '%s\n' "$comp" >>"$TMPDIR_SLIM/ledger.new"
                                disabled_total=$((disabled_total + 1))
                            fi ;;
                    esac
                done <"$TMPDIR_SLIM/disabled_out"
            fi
            awk -v p="$pkg" '$1 != p' "$TMPDIR_SLIM/seen.new" >"$TMPDIR_SLIM/seen.tmp"
            printf '%s %s\n' "$pkg" "${stamp:-unknown}" >>"$TMPDIR_SLIM/seen.tmp"
            mv "$TMPDIR_SLIM/seen.tmp" "$TMPDIR_SLIM/seen.new"
        done <"$TMPDIR_SLIM/pkgs"

        if [ "$DRY_RUN" = 1 ]; then
            exit 0
        fi
        sort -u "$TMPDIR_SLIM/ledger.new" >"$TMPDIR_SLIM/ledger.sorted"
        if ! cmp -s "$TMPDIR_SLIM/ledger" "$TMPDIR_SLIM/ledger.sorted"; then
            appslim_write_state_file "$LEDGER" <"$TMPDIR_SLIM/ledger.sorted"
        fi
        sort -u "$TMPDIR_SLIM/seen.new" >"$TMPDIR_SLIM/seen.sorted"
        if ! cmp -s "$TMPDIR_SLIM/seen" "$TMPDIR_SLIM/seen.sorted"; then
            appslim_write_state_file "$SEEN_FILE" <"$TMPDIR_SLIM/seen.sorted"
        fi
        echo "APPSLIM_APPLY_PASS scanned=$scanned skipped=$skipped_seen disabled=$disabled_total"
        ;;
esac
