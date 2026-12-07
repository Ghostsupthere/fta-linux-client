#!/usr/bin/env bash
# From The Ashes native Linux client: one-click installer (self-extracting).
#
#   Double-click this file, or run:  bash FTA-Linux-Installer.run
#
# It finds your From The Ashes client folder (the one with Wow.exe), installs the Linux client into it,
# offers to install the system libraries it needs, adds a menu shortcut and offers to start the game.
# Nothing the Windows client uses is changed, except the small addon fixes bundled in this file (it lists
# them, asks first and keeps backups).
#
#   --client DIR     use this client folder instead of looking for one
#   --yes            answer the questions with their defaults (installs missing libraries with sudo);
#                    only installs into --client DIR or the folder you run it from
#   --no-shortcut    do not add the menu shortcut
#   --fixes PATH     apply this addon-fixes folder (or .tar.gz) instead of the ones bundled in this file
#   --no-fixes       do not apply addon fixes
#   --login-screens  download the login screens (about 207 MB from Google Drive) without asking
#   --no-login-screens  do not offer the login screens
#   --murloc         download the Murloc race patch (about 13 MB from Google Drive) without asking
#   --no-murloc      do not install the Murloc race patch, now or in later updates (the launcher's Update remembers this)
#   --murloc-file F  install the Murloc patch from this local patch-ZD.mpq instead of downloading it
#   --no-texture-level  do not set componentTextureLevel 10 in WTF/Config.wtf (see the Murloc skins below)
#   --no-realmdesk   do not install the RealmDesk addon (support tickets), now or in later updates
#   --realmdesk      install RealmDesk even if you opted out earlier
#   --no-bodyshape   do not install the Body Shape addon (/bs sliders), now or in later updates
#   --bodyshape      install Body Shape even if you opted out earlier
#   --no-clickguard  do not install the NetherBot Click Guard addon (/nbcg), now or in later updates
#   --clickguard     install it even if you opted out earlier
#   --no-modelfix    do not install the model bounds fix (Data/patch-YF.mpq), now or in later updates
#   --modelfix       install it even if you opted out earlier
#   --no-drakeish    do not install the DrakeishUI interface (55 MB download, 217 MB installed), now or in later updates
#   --drakeish       install or refresh it (downloads it again), even if you opted out earlier
#   --drakeish-file F  install DrakeishUI from this local FTA-DrakeishUI.zip instead of downloading it
#   --no-flamestrike do not install the Flamestrike fix (Data/patch-Z9.mpq), now or in later updates
#   --flamestrike    install it even if you opted out earlier
#   --texture-file F install the missing-texture fix from this local patch-YG.mpq instead of downloading it
#   --update         for the launcher's Update button: no questions, no sudo, no terminal; keeps the shortcut
#                    (pointing it at the launcher), applies addon fixes only if they were applied before
set -euo pipefail

PAYLOAD_SHA256=@PAYLOAD_SHA256@

# The login screens (FTA-Login-Screens.zip: ten packs for the launcher's Login tab) are a separate download, kept
# on Google Drive. The installer offers to fetch them; the file must match this checksum or nothing is installed from it.
LOGIN_SCREENS_URL='https://drive.google.com/file/d/13WPuTZ77LCYdlWmD3Ia8pWvgxXBau5E-/view?usp=sharing'
LOGIN_SCREENS_ID=13WPuTZ77LCYdlWmD3Ia8pWvgxXBau5E-
LOGIN_SCREENS_SHA256=a03c6881b1ece9525020972ffbcc3f510f6b9d58c94a166b800f0d13179040d3

# DrakeishUI (the default interface, FTA-DrakeishUI.zip, 55 MB) is a separate download too, so it can be updated without a new release. It is kept on Google
# Drive; the file carries its own SelectivePackageManifest.json (size and sha256 of every file) and nothing is installed unless every file matches it.
# Replace the file on Drive (same link, "Manage versions") to update it; players get the new files with every update (the installer downloads it again and replaces only the files that differ).
DRAKEISHUI_URL='https://drive.google.com/file/d/1U-9MGatVyDBFxtAgFuWdgnhb7OYIM1VB/view?usp=sharing'
DRAKEISHUI_ID=1U-9MGatVyDBFxtAgFuWdgnhb7OYIM1VB

# The Murloc race patch (patch-ZD.mpq, about 12 MB: the custom playable Murloc race of the From The Ashes realm) is a separate download too,
# because it carries game models and textures. The file must match this checksum or nothing is installed from it.
MURLOC_PATCH_URL='https://drive.google.com/file/d/1gmfPS-RJY1CHYbY8X20Ov20Ug6_nRbuX/view?usp=sharing'
MURLOC_PATCH_ID=1gmfPS-RJY1CHYbY8X20Ov20Ug6_nRbuX
MURLOC_PATCH_SHA256=df580c5ef1afaa8f31e6c962b0490e04ad8c940e3f6818c6cf9adb51d2fbb156

# The missing-texture fix (patch-YG.mpq, about 15 MB) adds textures that models in the From The Ashes client name but no game archive holds, so they
# drew solid green (the Winter Veil reindeer mount, for one). It is a separate download because it carries game textures. The file must match
# this checksum or nothing is installed from it. A new version of the file needs a new checksum here, so a new release.
TEXTURE_PATCH_URL='https://drive.google.com/file/d/1bioAz1zu7nMJKy8eUarzIT95MQpoIeiG/view?usp=sharing'
TEXTURE_PATCH_ID=1bioAz1zu7nMJKy8eUarzIT95MQpoIeiG
TEXTURE_PATCH_SHA256=960c41204bf611238ef357ce43517d0f956223cbbcf50b363e4326db0942f52a

self=$(readlink -f -- "$0")
ORIGINAL_ARGS="$*"
client="" assume=0 shortcut=1 interm=0 pause=0 fixes_path="" use_fixes=1 update=0 login_dl=ask murloc_dl=ask murloc_file="" texture_level=1 realmdesk=auto bodyshape=auto clickguard=auto modelfix=auto drakeish=auto drakeish_file="" flamestrike=auto texture_file=""
out_tty=0; [[ -t 1 ]] && out_tty=1   # the log below replaces stdout, so ask now
while (( $# )); do
    case $1 in
        --client) client=${2:?--client needs a folder}; shift ;;
        --yes|-y) assume=1 ;;
        --no-shortcut) shortcut=0 ;;
        --fixes) fixes_path=${2:?--fixes needs a folder or .tar.gz}; shift ;;
        --no-fixes) use_fixes=0 ;;
        --login-screens) login_dl=yes ;;
        --no-login-screens) login_dl=no ;;
        --no-texture-level) texture_level=0 ;;
        --realmdesk) realmdesk=yes ;;
        --no-realmdesk) realmdesk=no ;;
        --bodyshape) bodyshape=yes ;;
        --no-bodyshape) bodyshape=no ;;
        --clickguard) clickguard=yes ;;
        --no-clickguard) clickguard=no ;;
        --modelfix) modelfix=yes ;;
        --no-modelfix) modelfix=no ;;
        --drakeish) drakeish=yes ;;
        --no-drakeish) drakeish=no ;;
        --drakeish-file) drakeish_file=${2:?--drakeish-file needs an FTA-DrakeishUI.zip}; drakeish=yes; shift ;;
        --flamestrike) flamestrike=yes ;;
        --no-flamestrike) flamestrike=no ;;
        --texture-file) texture_file=${2:?--texture-file needs a patch-YG.mpq}; shift ;;
        --murloc) murloc_dl=yes ;;
        --no-murloc) murloc_dl=no ;;
        --murloc-file) murloc_file=${2:?--murloc-file needs a patch-ZD.mpq}; murloc_dl=yes; shift ;;
        --update) update=1; assume=1; interm=1 ;;
        --in-terminal) interm=1 ;;
        --pause) pause=1 ;;
        --help|-h) sed -n '2,38p' "$self" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
    shift
done

# Opened from a file manager there is no terminal to show progress or ask for a password: open one.
if (( ! interm )) && [[ ! -t 0 || ! -t 1 ]]; then
    relaunch=("$self" --in-terminal --pause)
    (( assume )) && relaunch+=(--yes)
    (( ! shortcut )) && relaunch+=(--no-shortcut)
    (( ! use_fixes )) && relaunch+=(--no-fixes)
    [[ $login_dl == yes ]] && relaunch+=(--login-screens)
    [[ $login_dl == no ]] && relaunch+=(--no-login-screens)
    [[ $murloc_dl == yes && -z $murloc_file ]] && relaunch+=(--murloc)
    [[ $murloc_dl == no ]] && relaunch+=(--no-murloc)
    (( ! texture_level )) && relaunch+=(--no-texture-level)
    [[ $realmdesk == yes ]] && relaunch+=(--realmdesk)
    [[ $realmdesk == no ]] && relaunch+=(--no-realmdesk)
    [[ $bodyshape == yes ]] && relaunch+=(--bodyshape)
    [[ $bodyshape == no ]] && relaunch+=(--no-bodyshape)
    [[ $clickguard == yes ]] && relaunch+=(--clickguard)
    [[ $clickguard == no ]] && relaunch+=(--no-clickguard)
    [[ $modelfix == yes ]] && relaunch+=(--modelfix)
    [[ $modelfix == no ]] && relaunch+=(--no-modelfix)
    [[ $drakeish == yes && -z $drakeish_file ]] && relaunch+=(--drakeish)
    [[ -n $drakeish_file ]] && relaunch+=(--drakeish-file "$drakeish_file")
    [[ $drakeish == no ]] && relaunch+=(--no-drakeish)
    [[ $flamestrike == yes ]] && relaunch+=(--flamestrike)
    [[ $flamestrike == no ]] && relaunch+=(--no-flamestrike)
    [[ -n $murloc_file ]] && relaunch+=(--murloc-file "$murloc_file")
    [[ -n $texture_file ]] && relaunch+=(--texture-file "$texture_file")
    [[ -n $fixes_path ]] && relaunch+=(--fixes "$fixes_path")
    [[ -n $client ]] && relaunch+=(--client "$client")
    for term in x-terminal-emulator gnome-terminal ptyxis konsole xfce4-terminal mate-terminal lxterminal tilix kitty alacritty foot xterm; do
        command -v "$term" >/dev/null 2>&1 || continue
        case $term in
            gnome-terminal|ptyxis) exec "$term" -- bash "${relaunch[@]}" ;;
            xfce4-terminal|mate-terminal) exec "$term" -x bash "${relaunch[@]}" ;;
            kitty|foot) exec "$term" bash "${relaunch[@]}" ;;
            *) exec "$term" -e bash "${relaunch[@]}" ;;
        esac
    done
    # No terminal emulator found: carry on with dialogs only.
fi

# ---- install log ----------------------------------------------------------------------------------
# Everything printed from here on is also kept in a log: Logs/fta-linux-install.log in the client folder (appended
# on every run), or ~/.local/state/fta-linux-client/install.log if the run ends before a client folder is chosen.
tmplog=$(mktemp)
exec 3>&1
exec > >(tee -a -- "$tmplog") 2>&1
log_saved=0
finish_log() {
    (( log_saved )) && return 0
    log_saved=1
    sleep 0.3   # let the tee process write the last lines
    local dest
    if [[ -n $client && -d $client ]]; then
        dest=$client/Logs/fta-linux-install.log
    else
        dest=${XDG_STATE_HOME:-$HOME/.local/state}/fta-linux-client/install.log
    fi
    if mkdir -p -- "$(dirname -- "$dest")" 2>/dev/null && cat -- "$tmplog" >>"$dest" 2>/dev/null; then
        printf '\nInstall log: %s\n(attach this file when reporting an install problem)\n' "$dest" >&3
    else
        printf '\nCould not save the install log; it is at %s\n' "$tmplog" >&3
        return 0
    fi
    rm -f -- "$tmplog"
}
hash_of() { if [[ -f $1 ]] && command -v sha256sum >/dev/null 2>&1; then sha256sum -- "$1" | cut -d' ' -f1; else echo 'none'; fi; }

printf '\n######## FTA Linux installer log: %s ########\n' "$(date '+%Y-%m-%d %H:%M:%S %z')"
printf 'installer file: %s\n' "$self"
printf 'installer sha256: %s\n' "$(hash_of "$self")"
printf 'payload sha256 (expected): %s\n' "$PAYLOAD_SHA256"
printf 'arguments: %s\n' "${ORIGINAL_ARGS:-(none)}"
printf 'working folder: %s\n' "$PWD"
printf 'system: %s | %s | session %s\n' "$(uname -srm)" \
    "$(. /etc/os-release 2>/dev/null && printf %s "${PRETTY_NAME:-unknown}" || echo unknown)" "${XDG_SESSION_TYPE:-unknown}"

pause_and_exit() {
    local code=$1
    finish_log
    if (( pause )); then read -r -p 'Press Enter to close this window. ' _ || true; fi
    exit "$code"
}
fail() {
    printf '\nInstall failed: %s\n' "$*" >&2
    if (( ! out_tty && ! update )) && command -v zenity >/dev/null 2>&1; then zenity --error --text="$*" 2>/dev/null || true; fi
    pause_and_exit 1
}
ask() { # ask "question" default(Y|N): returns 0 for yes
    local def=$2 reply
    if (( assume )); then [[ $def == Y ]]; return; fi
    if [[ ! -t 0 ]]; then [[ $def == Y ]]; return; fi
    read -r -p "$1 $([[ $def == Y ]] && echo '[Y/n]' || echo '[y/N]') " reply || reply=""
    case ${reply:-$def} in [yY]*) return 0 ;; *) return 1 ;; esac
}

printf '\n=== From The Ashes: native Linux client installer ===\n\n'

# ---- find the client folder --------------------------------------------------------------------
valid() { [[ -d $1/Data && -d $1/Interface ]]; }
candidates=()
add() { local d; d=$(cd -- "$1" 2>/dev/null && pwd -P) || return 0; valid "$d" || return 0
        local c; for c in "${candidates[@]:-}"; do [[ $c == "$d" ]] && return 0; done; candidates+=("$d"); }
if [[ -n $client ]]; then
    valid "$client" || fail "$client has no Data and Interface folders (give the folder that contains Wow.exe)"
    add "$client"
else
    add "$PWD"; add "$(dirname -- "$self")"; add "$(dirname -- "$self")/.."
    # A disk search is only ever offered to someone who can see and confirm the result: never with --yes.
    if (( ${#candidates[@]} == 0 && ! assume )); then
        printf 'Looking for your From The Ashes client folder (this can take a few seconds)...\n'
        while IFS= read -r exe; do add "$(dirname -- "$exe")"; done < <(
            timeout 25 find "$HOME" /mnt /media "/run/media/${USER:-$(id -un)}" -maxdepth 6 -name Wow.exe -type f 2>/dev/null || true)
    fi
fi
if (( ${#candidates[@]} == 0 )); then
    picked=""
    if (( ! out_tty )) && command -v zenity >/dev/null 2>&1; then
        picked=$(zenity --file-selection --directory --title='Select your From The Ashes client folder (with Wow.exe)' 2>/dev/null || true)
    elif (( ! out_tty )) && command -v kdialog >/dev/null 2>&1; then
        picked=$(kdialog --getexistingdirectory "$HOME" --title 'Select your From The Ashes client folder' 2>/dev/null || true)
    elif (( ! assume )) && [[ -t 0 ]]; then
        read -r -e -p 'Could not find it. Type or paste the path of your client folder (the one with Wow.exe): ' picked || true
        picked=${picked/#\~/$HOME}
    fi
    [[ -n $picked ]] || fail 'no client folder chosen. Run it from inside your client folder, or run again with --client /path/to/client'
    valid "$picked" || fail "$picked has no Data and Interface folders (give the folder that contains Wow.exe)"
    add "$picked"
fi
if (( ${#candidates[@]} == 1 )); then
    client=${candidates[0]}
    printf 'Client folder: %s\n' "$client"
    ask 'Install the Linux client into it?' Y || { printf 'Nothing installed.\n'; pause_and_exit 1; }
else
    (( assume )) && fail 'several client folders found; choose one with --client'
    printf 'Found several client folders:\n'
    for i in "${!candidates[@]}"; do printf '  %d) %s\n' $((i + 1)) "${candidates[$i]}"; done
    read -r -p 'Which one? [1] ' pick || pick=1
    pick=${pick:-1}
    [[ $pick =~ ^[0-9]+$ ]] && (( pick >= 1 && pick <= ${#candidates[@]} )) || fail 'not a valid choice'
    client=${candidates[$((pick - 1))]}
fi

# ---- unpack and install -------------------------------------------------------------------------
tmp=$(mktemp -d)
trap 'finish_log; rm -rf -- "$tmp"' EXIT
printf 'chosen client folder: %s\n' "$client"
printf 'folder check: Data %s, Interface %s, Wow.exe %s, existing Wow64 sha256 %s\n' \
    "$([[ -d $client/Data ]] && echo yes || echo NO)" "$([[ -d $client/Interface ]] && echo yes || echo NO)" \
    "$([[ -f $client/Wow.exe ]] && echo yes || echo no)" "$(hash_of "$client/Wow64")"
offset=$(LC_ALL=C awk '/^__PAYLOAD__$/ { print NR + 1; exit }' "$self")
[[ -n $offset ]] || fail 'this installer file is damaged (no payload). Download it again.'
if command -v sha256sum >/dev/null 2>&1 && [[ $PAYLOAD_SHA256 != @* ]]; then
    actual=$(tail -n +"$offset" "$self" | sha256sum | cut -d' ' -f1)
    if [[ $actual != "$PAYLOAD_SHA256" ]]; then
        size=$(stat -c %s -- "$self" 2>/dev/null || echo '?')
        fail "the installer file is damaged (checksum mismatch; file size $size bytes, expected about 30 MB). Copy or download it again, and compare its sha256sum with FTA-Linux-SHA256SUMS.txt."
    fi
fi
printf 'Unpacking...\n'
tail -n +"$offset" "$self" | tar -xz -C "$tmp"
printf 'payload Wow64 sha256: %s\n' "$(hash_of "$tmp/payload/Wow64")"
"$tmp/install.sh" "$client" --no-deps || fail 'the installer could not copy the files (see above)'
printf 'installed Wow64 sha256: %s\n' "$(hash_of "$client/Wow64")"
[[ $(hash_of "$client/Wow64") == "$(hash_of "$tmp/payload/Wow64")" ]] || fail 'the installed Wow64 does not match the one in the installer (the file may be in use; close the game and run the installer again)'

# ---- optional addon fixes ------------------------------------------------------------------------
# The folder FTA-Addon-Fixes travels inside this installer (--fixes PATH names another folder or .tar.gz). It
# holds small fixes for addons in the base client (see its README.txt). Each file is changed only if it is the
# version the fix was made for, or if the patch still applies cleanly; the originals are kept in
# FTA-Linux/addon-fix-backup/. Nothing here can make the install fail.
fixes_dir=""
fixes_origin=""
fixes_resolve() { # fixes_resolve PATH: sets fixes_dir if PATH is a usable fixes folder or archive
    local p=$1 x
    if [[ -d $p && -f $p/fixes.manifest ]]; then fixes_dir=$p; return 0; fi
    if [[ -f $p && $p == *.tar.gz ]]; then
        x=$(mktemp -d -p "$tmp") || return 1
        if tar -xzf "$p" -C "$x" 2>/dev/null; then
            local m
            m=$(find "$x" -maxdepth 2 -name fixes.manifest -type f | head -n 1)
            if [[ -n $m ]]; then fixes_dir=$(dirname -- "$m"); return 0; fi
        fi
    fi
    return 1
}
fixes_find() {
    [[ -n $fixes_path ]] && { fixes_resolve "$fixes_path" && fixes_origin=$fixes_path; return; }
    fixes_resolve "$tmp/FTA-Addon-Fixes" && fixes_origin="the ones bundled with this installer"
}
fixes_backup_dir=""
fixes_backup() { # fixes_backup RELPATH: keeps the current file before it changes
    [[ -n $fixes_backup_dir ]] || fixes_backup_dir=$client/FTA-Linux/addon-fix-backup/$(date +%Y%m%d-%H%M%S)
    mkdir -p -- "$fixes_backup_dir/$(dirname -- "$1")" && cp -p -- "$client/$1" "$fixes_backup_dir/$1"
}
fixes_apply() {
    local rel orig fixed patchf target cur applied=0 same=0 skipped=0 patchfile
    while IFS=$'\t' read -r rel orig fixed patchf _; do
        [[ -z $rel || $rel == \#* ]] && continue
        case $rel in
            Interface/AddOns/*) ;;
            *) printf '  skipped %s (only files under Interface/AddOns are accepted)\n' "$rel"; skipped=$((skipped + 1)); continue ;;
        esac
        if [[ $rel == *..* || $patchf == */* ]]; then
            printf '  skipped %s (unsafe path)\n' "$rel"; skipped=$((skipped + 1)); continue
        fi
        target=$client/$rel
        patchfile=$fixes_dir/patches/$patchf
        if [[ $orig == - ]]; then
            # A file the client does not have (the macro window files, which only exist inside the game's archives).
            # Added when missing; a different file that is already there is somebody's own and stays.
            if [[ -f $target ]]; then
                if [[ $(hash_of "$target") == "$fixed" ]]; then
                    printf '  already added: %s\n' "$rel"; same=$((same + 1))
                else
                    printf '  left unchanged: %s (a different file is already there)\n' "$rel"; skipped=$((skipped + 1))
                fi
                continue
            fi
            if [[ -f $fixes_dir/$rel && $(hash_of "$fixes_dir/$rel") == "$fixed" ]] &&
               mkdir -p -- "$(dirname -- "$target")" && cp -- "$fixes_dir/$rel" "$target"; then
                mkdir -p -- "$client/FTA-Linux"
                grep -qxF -- "$rel" "$client/FTA-Linux/addon-fix-new-files.txt" 2>/dev/null || printf '%s\n' "$rel" >>"$client/FTA-Linux/addon-fix-new-files.txt"
                printf '  added: %s\n' "$rel"; applied=$((applied + 1))
            else
                printf '  could not add %s\n' "$rel"; skipped=$((skipped + 1))
            fi
            continue
        fi
        if [[ ! -f $target ]]; then
            printf '  skipped %s (not installed in this client)\n' "$rel"; skipped=$((skipped + 1)); continue
        fi
        cur=$(hash_of "$target")
        if [[ $cur == "$fixed" ]]; then
            printf '  already applied: %s\n' "$rel"; same=$((same + 1)); continue
        fi
        if [[ ",$orig," == *",$cur,"* && -f $fixes_dir/$rel && $(hash_of "$fixes_dir/$rel") == "$fixed" ]]; then
            if fixes_backup "$rel" && cp -- "$fixes_dir/$rel" "$target"; then
                printf '  fixed: %s\n' "$rel"; applied=$((applied + 1))
            else
                printf '  could not write %s\n' "$rel"; skipped=$((skipped + 1))
            fi
            continue
        fi
        if [[ -f $patchfile ]] && command -v patch >/dev/null 2>&1; then
            if patch -s -R -p1 -d "$client" --dry-run -i "$patchfile" >/dev/null 2>&1; then
                printf '  already applied: %s\n' "$rel"; same=$((same + 1)); continue
            fi
            if patch -s -p1 -d "$client" --dry-run -i "$patchfile" >/dev/null 2>&1; then
                if fixes_backup "$rel" && patch -s -p1 -d "$client" -i "$patchfile" >/dev/null 2>&1; then
                    printf '  patched: %s\n' "$rel"; applied=$((applied + 1))
                else
                    printf '  could not patch %s (restoring)\n' "$rel"
                    [[ -f $fixes_backup_dir/$rel ]] && cp -p -- "$fixes_backup_dir/$rel" "$target"
                    skipped=$((skipped + 1))
                fi
                continue
            fi
        fi
        printf '  left unchanged: %s (a different version from the one these fixes were made for%s)\n' "$rel" \
            "$(command -v patch >/dev/null 2>&1 || printf ', and the patch tool is not installed')"
        skipped=$((skipped + 1))
    done <"$fixes_dir/fixes.manifest"
    printf 'Addon fixes: %d applied, %d already in place, %d skipped.\n' "$applied" "$same" "$skipped"
    [[ -z $fixes_backup_dir ]] || printf 'Originals kept in %s\n' "$fixes_backup_dir"
}
fixes_applied_before() { # true if this client has had addon fixes applied by an earlier install
    local rel orig fixed _
    [[ -d $client/FTA-Linux/addon-fix-backup || -f $client/FTA-Linux/addon-fix-new-files.txt ]] && return 0
    while IFS=$'\t' read -r rel orig fixed _; do
        [[ -z $rel || $rel == \#* ]] && continue
        [[ -f $client/$rel && $(hash_of "$client/$rel") == "$fixed" ]] && return 0
    done <"$fixes_dir/fixes.manifest"
    return 1
}
if (( use_fixes )); then
    if fixes_find; then
        printf '\nAddon fixes: %s\n' "$fixes_origin"
        printf 'It changes these files in your client folder:\n'
        while IFS=$'\t' read -r rel _ _ _ note; do
            [[ -z $rel || $rel == \#* ]] && continue
            printf '  %s\n' "$rel"
            [[ -z ${note:-} ]] || printf '    %s\n' "$note"
        done <"$fixes_dir/fixes.manifest"
        # An update from the launcher asks nothing, so it only carries on what the person accepted before.
        if (( update )); then
            if fixes_applied_before; then
                printf 'Addon fixes were applied here before; applying the current ones.\n'
                fixes_apply || printf 'Addon fixes could not be applied (the install itself is fine).\n'
            else
                printf 'Addon fixes were not applied here before, so they are left out. Run the installer by hand to review them.\n'
            fi
        elif ask 'Apply these addon fixes?' Y; then
            fixes_apply || printf 'Addon fixes could not be applied (the install itself is fine).\n'
        else
            printf 'Addon fixes skipped.\n'
        fi
    elif [[ -n $fixes_path ]]; then
        printf '\nNo usable addon fixes at %s (it needs a fixes.manifest); skipped.\n' "$fixes_path"
    else
        printf '\nNo addon fixes are bundled with this installer.\n'
    fi
fi

# ---- RealmDesk addon -----------------------------------------------------------------------------
# RealmDesk is the in-game support ticket window (/desk). The addon travels inside this installer as FTA-Addons/RealmDesk and is
# copied to Interface/AddOns/RealmDesk. It needs AIO_Client (part of the base client) and does nothing until the realm has its
# server side switched on. Updating replaces the addon's own files; the player's RealmDeskConfig.lua (only created when missing) and
# Media/Avatars are never touched, and a file that is replaced is first kept in FTA-Linux/realmdesk-backup/. --no-realmdesk skips it
# and is remembered (FTA-Linux/no-realmdesk) so later updates leave it out; --realmdesk installs it again.
realmdesk_install() {
    local src=$tmp/FTA-Addons/RealmDesk dest=$client/Interface/AddOns/RealmDesk marker=$client/FTA-Linux/no-realmdesk
    local file rel cur new=0 changed=0 same=0 bk="" version question
    [[ -f $src/RealmDesk.toc ]] || { printf '\nRealmDesk addon: not bundled with this installer.\n'; return 0; }
    if [[ $realmdesk == no ]]; then
        mkdir -p -- "$client/FTA-Linux" && : >"$marker" || true
        printf '\nRealmDesk addon: not installed; later updates leave it out too (run with --realmdesk to change that).\n'; return 0
    fi
    if [[ $realmdesk == yes ]]; then rm -f -- "$marker"
    elif [[ -f $marker ]]; then
        printf '\nRealmDesk addon: left out (you opted out earlier). Run the installer by hand with --realmdesk to add it.\n'; return 0
    fi
    version=$(sed -n 's/^## Version: *//p' "$src/RealmDesk.toc" | head -n 1 | tr -d '\r')
    if [[ ! -d $client/Interface/AddOns/AIO_Client ]]; then
        printf '\nRealmDesk addon: not installed, because the client has no Interface/AddOns/AIO_Client (RealmDesk needs it).\n'; return 0
    fi
    if command -v sha256sum >/dev/null 2>&1 && ! (cd -- "$src" && sha256sum -c --quiet MANIFEST.sha256 >/dev/null 2>&1); then
        printf '\nRealmDesk addon: the bundled copy does not match its checksums; not installed.\n'; return 0
    fi
    printf '\nRealmDesk addon %s: in-game support tickets (type /desk after logging in). It is a normal addon; remove it by deleting Interface/AddOns/RealmDesk.\n' "${version:-?}"
    [[ -d $dest ]] || new=1
    question='Update it now?'; (( new )) && question='Install it now?'
    # An update from the launcher asks nothing: the addon is installed or refreshed unless the person opted out.
    if (( ! update )) && [[ $realmdesk != yes ]] && ! ask "$question" Y; then printf 'Skipped.\n'; return 0; fi
    while IFS= read -r -d '' file; do
        rel=${file#"$src"/}
        [[ $rel == MANIFEST.sha256 ]] && continue
        mkdir -p -- "$dest/$(dirname -- "$rel")" || { printf 'Could not write %s.\n' "$dest"; return 0; }
        if [[ $rel == RealmDeskConfig.lua && -e $dest/$rel ]]; then same=$((same + 1)); continue; fi   # the player's own file
        cur=$(hash_of "$dest/$rel")
        if [[ $cur == "$(hash_of "$file")" ]]; then same=$((same + 1)); continue; fi
        if [[ -f $dest/$rel ]]; then
            [[ -n $bk ]] || bk=$client/FTA-Linux/realmdesk-backup/$(date +%Y%m%d-%H%M%S)
            mkdir -p -- "$bk/$(dirname -- "$rel")" && cp -p -- "$dest/$rel" "$bk/$rel" || { printf 'Could not back up %s; left unchanged.\n' "$rel"; continue; }
        fi
        cp -f -- "$file" "$dest/$rel.new" && mv -f -- "$dest/$rel.new" "$dest/$rel" || { rm -f -- "$dest/$rel.new"; printf 'Could not write %s.\n' "$dest/$rel"; continue; }
        changed=$((changed + 1))
    done < <(find "$src" -type f -print0 | sort -z)
    if (( new )); then printf 'Installed RealmDesk %s (%d files) into Interface/AddOns/RealmDesk.\n' "${version:-?}" "$changed"
    else printf 'RealmDesk updated: %d file(s) replaced, %d already current or kept.\n' "$changed" "$same"; fi
    [[ -z $bk ]] || printf 'Replaced files kept in %s\n' "$bk"
    printf 'In game, enable RealmDesk (and AIO_Client) in the AddOns list at character selection; /reload applies an update.\n'
}
realmdesk_install || printf 'The RealmDesk addon could not be set up (the install itself is fine).\n'

# ---- Body Shape addon ----------------------------------------------------------------------------
# Body Shape (/bs or /bodyshape) is the character build sliders. The addon travels inside this installer as
# FTA-Addons/WowDecompBodyShape and is copied to Interface/AddOns/WowDecompBodyShape. It only works with this client build
# (it says so itself on any other). Its settings live in WTF (saved variables), so updating just replaces the addon's own
# files; a replaced file is first kept in FTA-Linux/bodyshape-backup/. --no-bodyshape skips it and is remembered
# (FTA-Linux/no-bodyshape) so later updates leave it out; --bodyshape installs it again.
bodyshape_install() {
    local src=$tmp/FTA-Addons/WowDecompBodyShape dest=$client/Interface/AddOns/WowDecompBodyShape marker=$client/FTA-Linux/no-bodyshape
    local file rel cur new=0 changed=0 same=0 bk="" version
    [[ -f $src/WowDecompBodyShape.toc ]] || { printf '\nBody Shape addon: not bundled with this installer.\n'; return 0; }
    if [[ $bodyshape == no ]]; then
        mkdir -p -- "$client/FTA-Linux" && : >"$marker" || true
        printf '\nBody Shape addon: not installed; later updates leave it out too (run with --bodyshape to change that).\n'; return 0
    fi
    if [[ $bodyshape == yes ]]; then rm -f -- "$marker"
    elif [[ -f $marker ]]; then
        printf '\nBody Shape addon: left out (you opted out earlier). Run the installer by hand with --bodyshape to add it.\n'; return 0
    fi
    version=$(sed -n 's/^## Version: *//p' "$src/WowDecompBodyShape.toc" | head -n 1 | tr -d '\r')
    [[ -d $dest ]] || new=1
    while IFS= read -r -d '' file; do
        rel=${file#"$src"/}
        mkdir -p -- "$dest/$(dirname -- "$rel")" || { printf 'Could not write %s.\n' "$dest"; return 0; }
        cur=$(hash_of "$dest/$rel")
        if [[ $cur == "$(hash_of "$file")" ]]; then same=$((same + 1)); continue; fi
        if [[ -f $dest/$rel ]]; then
            [[ -n $bk ]] || bk=$client/FTA-Linux/bodyshape-backup/$(date +%Y%m%d-%H%M%S)
            mkdir -p -- "$bk/$(dirname -- "$rel")" && cp -p -- "$dest/$rel" "$bk/$rel" || { printf 'Could not back up %s; left unchanged.\n' "$rel"; continue; }
        fi
        cp -f -- "$file" "$dest/$rel.new" && mv -f -- "$dest/$rel.new" "$dest/$rel" || { rm -f -- "$dest/$rel.new"; printf 'Could not write %s.\n' "$dest/$rel"; continue; }
        changed=$((changed + 1))
    done < <(find "$src" -type f -print0 | sort -z)
    printf '\nBody Shape addon %s: character build sliders (type /bs in game).\n' "${version:-?}"
    if (( new )); then printf 'Installed Body Shape %s (%d files) into Interface/AddOns/WowDecompBodyShape.\n' "${version:-?}" "$changed"
    else printf 'Body Shape updated: %d file(s) replaced, %d already current.\n' "$changed" "$same"; fi
    [[ -z $bk ]] || printf 'Replaced files kept in %s\n' "$bk"
    printf 'In game, enable Body Shape in the AddOns list at character selection (a full restart of the game is needed the first time).\n'
}
bodyshape_install || printf 'The Body Shape addon could not be set up (the install itself is fine).\n'

# ---- NetherBot Click Guard addon ----------------------------------------------------------------------------
# NetherBot Click Guard (/nbcg) keeps right-clicks meant for the world from landing on your NPCBots (hold the modifier to click one). The addon travels inside this installer as
# FTA-Addons/NetherBotClickGuard and is copied to Interface/AddOns/NetherBotClickGuard. The click-through part needs this client build
# (on any other the addon falls back to closing the bot's menu). Its settings live in WTF (saved variables), so updating just replaces the addon's own
# files (an older 1.1 that a player copied in by hand is replaced the same way); a replaced file is first kept in FTA-Linux/clickguard-backup/. --no-clickguard skips it and is remembered
# (FTA-Linux/no-clickguard) so later updates leave it out; --clickguard installs it again.
clickguard_install() {
    local src=$tmp/FTA-Addons/NetherBotClickGuard dest=$client/Interface/AddOns/NetherBotClickGuard marker=$client/FTA-Linux/no-clickguard
    local file rel cur new=0 changed=0 same=0 bk="" version
    [[ -f $src/NetherBotClickGuard.toc ]] || { printf '\nNetherBot Click Guard addon: not bundled with this installer.\n'; return 0; }
    if [[ $clickguard == no ]]; then
        mkdir -p -- "$client/FTA-Linux" && : >"$marker" || true
        printf '\nNetherBot Click Guard addon: not installed; later updates leave it out too (run with --clickguard to change that).\n'; return 0
    fi
    if [[ $clickguard == yes ]]; then rm -f -- "$marker"
    elif [[ -f $marker ]]; then
        printf '\nNetherBot Click Guard addon: left out (you opted out earlier). Run the installer by hand with --clickguard to add it.\n'; return 0
    fi
    version=$(sed -n 's/^## Version: *//p' "$src/NetherBotClickGuard.toc" | head -n 1 | tr -d '\r')
    [[ -d $dest ]] || new=1
    while IFS= read -r -d '' file; do
        rel=${file#"$src"/}
        mkdir -p -- "$dest/$(dirname -- "$rel")" || { printf 'Could not write %s.\n' "$dest"; return 0; }
        cur=$(hash_of "$dest/$rel")
        if [[ $cur == "$(hash_of "$file")" ]]; then same=$((same + 1)); continue; fi
        if [[ -f $dest/$rel ]]; then
            [[ -n $bk ]] || bk=$client/FTA-Linux/clickguard-backup/$(date +%Y%m%d-%H%M%S)
            mkdir -p -- "$bk/$(dirname -- "$rel")" && cp -p -- "$dest/$rel" "$bk/$rel" || { printf 'Could not back up %s; left unchanged.\n' "$rel"; continue; }
        fi
        cp -f -- "$file" "$dest/$rel.new" && mv -f -- "$dest/$rel.new" "$dest/$rel" || { rm -f -- "$dest/$rel.new"; printf 'Could not write %s.\n' "$dest/$rel"; continue; }
        changed=$((changed + 1))
    done < <(find "$src" -type f -print0 | sort -z)
    printf '\nNetherBot Click Guard addon %s: your bots no longer catch right-clicks; hold Shift (default) to click one, /nbcg for options.\n' "${version:-?}"
    if (( new )); then printf 'Installed NetherBot Click Guard %s (%d files) into Interface/AddOns/NetherBotClickGuard.\n' "${version:-?}" "$changed"
    else printf 'NetherBot Click Guard updated: %d file(s) replaced, %d already current.\n' "$changed" "$same"; fi
    [[ -z $bk ]] || printf 'Replaced files kept in %s\n' "$bk"
    printf 'In game, enable NetherBot Click Guard in the AddOns list at character selection; /reload applies an update. /nbcg lists the options.\n'
}
clickguard_install || printf 'The NetherBot Click Guard addon could not be set up (the install itself is fine).\n'

# ---- Dungeon Reset addon -------------------------------------------------------------------------
# "Reset for New Dungeon" in the Dungeon Finder eye menu (the server's ".lfg refresh"). It travels inside this
# installer as FTA-Addons/FTADungeonReset and every install and update brings it up to date; a replaced file is
# first kept in FTA-Linux/dungeonreset-backup/. A player who does not want it turns it off in the AddOns list.
dungeonreset_install() {
    local src=$tmp/FTA-Addons/FTADungeonReset dest=$client/Interface/AddOns/FTADungeonReset
    local file rel changed=0 same=0 bk=""
    [[ -f $src/FTADungeonReset.toc ]] || { printf '\nDungeon Reset addon: not bundled with this installer.\n'; return 0; }
    while IFS= read -r -d '' file; do
        rel=${file#"$src"/}
        mkdir -p -- "$dest/$(dirname -- "$rel")" || { printf 'Could not write %s.\n' "$dest"; return 0; }
        if [[ $(hash_of "$dest/$rel") == "$(hash_of "$file")" ]]; then same=$((same + 1)); continue; fi
        if [[ -f $dest/$rel ]]; then
            [[ -n $bk ]] || bk=$client/FTA-Linux/dungeonreset-backup/$(date +%Y%m%d-%H%M%S)
            mkdir -p -- "$bk/$(dirname -- "$rel")" && cp -p -- "$dest/$rel" "$bk/$rel" || { printf 'Could not back up %s; left unchanged.\n' "$rel"; continue; }
        fi
        cp -f -- "$file" "$dest/$rel.new" && mv -f -- "$dest/$rel.new" "$dest/$rel" || { rm -f -- "$dest/$rel.new"; printf 'Could not write %s.\n' "$dest/$rel"; continue; }
        changed=$((changed + 1))
    done < <(find "$src" -type f -print0 | sort -z)
    printf '\nDungeon Reset addon: %d file(s) written, %d already current. In the Dungeon Finder eye menu: Reset for New Dungeon.\n' "$changed" "$same"
    [[ -z $bk ]] || printf 'Replaced files kept in %s\n' "$bk"
}
dungeonreset_install || printf 'The Dungeon Reset addon could not be set up (the install itself is fine).\n'

# Load-on-demand addons are only installed when their folder is absent.
# Existing addon folders and saved variables are owned by the player.
install_optional_native_addon() {
    local name=$1 src dest staged
    src=$tmp/FTA-Addons/$name
    dest=$client/Interface/AddOns/$name
    [[ -f $src/$name.toc && ! -e $dest && ! -L $dest ]] || return 0
    mkdir -p -- "$client/Interface/AddOns" || return 1
    staged=$(mktemp -d "$client/Interface/AddOns/.$name.XXXXXX") || return 1
    if cp -a -- "$src/." "$staged/" && mv -T --no-clobber -- "$staged" "$dest" && [[ ! -d $staged ]]; then
        printf 'Optional addon installed: %s\n' "$name"
        return 0
    fi
    rm -rf -- "$staged"
    return 1
}
for optional_addon in FTAQuestTracker FTA_Resilience; do
    install_optional_native_addon "$optional_addon" || printf 'Optional addon left as-is: %s\n' "$optional_addon"
done

drive_fetch() { # drive_fetch FILE_ID OUTFILE: downloads a public Google Drive file (big files skip the scan page with confirm=t)
    curl -fsS -L --retry 3 --max-time 3600 -o "$2" "https://drive.usercontent.google.com/download?id=$1&export=download&confirm=t"
}
unpack_zip() { # unpack_zip ZIP DIR: unzip, python3 or bsdtar, whichever is installed
    if command -v unzip >/dev/null 2>&1; then unzip -q -o "$1" -d "$2" >/dev/null 2>&1
    elif command -v python3 >/dev/null 2>&1; then python3 -c 'import sys, zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])' "$1" "$2" 2>/dev/null
    elif command -v bsdtar >/dev/null 2>&1; then bsdtar -xf "$1" -C "$2" 2>/dev/null
    else return 1; fi
}

# ---- DrakeishUI interface ------------------------------------------------------------------------
# DrakeishUI is the modern interface (action bars, bags, character window, talents, map ...) and the default one of this client. It is a separate download
# (FTA-DrakeishUI.zip, 55 MB, Google Drive, see DRAKEISHUI_ID above) or a local zip given with --drakeish-file, and is copied to Interface/AddOns/DrakeishUI. A copy
# bundled in this installer as FTA-Addons/DrakeishUI is used instead when there is one. It is load-on-demand: the game loads it at login when "Interface style" is
# DrakeishUI (Interface > Game). Its saved variables live in WTF. A new install downloads it; every update (the launcher's Update button, or running this installer again) fetches the current one too and replaces only
# the files that differ, each first kept in FTA-Linux/drakeish-backup/. --no-drakeish skips it and is remembered
# (FTA-Linux/no-drakeish) so later updates leave it out. The game only finds files that exist when it starts, so it has to be restarted after this step.
drakeish_manual() {
    printf 'To add it by hand: download %s\nand extract it inside %s/Interface/AddOns, so the files are in Interface/AddOns/DrakeishUI. Or run this installer with --drakeish-file FTA-DrakeishUI.zip.\n' "${DRAKEISHUI_URL:-FTA-DrakeishUI.zip (the link is in the download notes)}" "$client"
}
drakeish_verify() { # drakeish_verify DIR: every file listed in SelectivePackageManifest.json has its sha256
    local d=$1 bad
    [[ -f $d/DrakeishUI.toc && -f $d/SelectivePackageManifest.json ]] || return 1
    [[ $(tr -d '\r' < "$d/DrakeishUI.toc" | sed -n 's/^## LoadOnDemand: *//p') == 1 ]] || return 1
    command -v sha256sum >/dev/null 2>&1 || return 1
    awk -F'"' '/"path":/ { p = $4 } /"sha256":/ { print $4 "  " p }' "$d/SelectivePackageManifest.json" > "$d/.sums" || return 1
    [[ -s $d/.sums ]] || return 1
    bad=$(cd -- "$d" && sha256sum -c --quiet .sums 2>&1 | head -3) || true
    rm -f -- "$d/.sums"
    [[ -z $bad ]]
}
drakeish_install() {
    local src="" dest=$client/Interface/AddOns/DrakeishUI marker=$client/FTA-Linux/no-drakeish dl="" free
    local file rel cur new=0 changed=0 same=0 bk="" total
    if [[ $drakeish == no ]]; then
        mkdir -p -- "$client/FTA-Linux" && : >"$marker" || true
        printf '\nDrakeishUI: not installed; later updates leave it out too (run with --drakeish to change that).\n'; return 0
    fi
    if [[ $drakeish == yes ]]; then rm -f -- "$marker"
    elif [[ -f $marker ]]; then
        printf '\nDrakeishUI: left out (you opted out earlier). Run the installer by hand with --drakeish to add it.\n'; return 0
    fi
    if [[ -f $tmp/FTA-Addons/DrakeishUI/DrakeishUI.toc ]]; then
        src=$tmp/FTA-Addons/DrakeishUI
    else
        printf '\nDrakeishUI: the modern interface (action bars, bags, character window, talents, map), the default of this client.\n'
        if [[ -f $dest/DrakeishUI.toc ]]; then printf 'Installed; fetching the current version (55 MB) and replacing only the files that differ.\n'
        else printf 'It is a separate download of 55 MB (217 MB installed) and goes into Interface/AddOns/DrakeishUI. Without it the game keeps the stock interface or ElvUI.\n'; fi
        if [[ -z $drakeish_file && -z $DRAKEISHUI_ID ]]; then
            printf 'This installer has no download link for it yet.\n'; drakeish_manual; return 0
        fi
        if [[ $drakeish != yes ]] && ! (( update )) && [[ ! -f $dest/DrakeishUI.toc ]] && ! ask 'Download and install it now?' Y; then
            printf 'Skipped. Run the installer with --drakeish to add it later.\n'; return 0
        fi
        dl=$(mktemp -d -p "$client/Data" .fta-drakeish-download.XXXXXX) || { printf 'Cannot write to %s/Data.\n' "$client"; return 0; }
        free=$(df -Pk -- "$client/Data" 2>/dev/null | awk 'NR==2 { print int($4 / 1024) }')
        if [[ -n $free ]] && (( free < 600 )); then printf 'Not enough free space in %s/Data (%s MB free, about 600 MB needed).\n' "$client" "$free"; rm -rf -- "$dl"; return 0; fi
        if [[ -n $drakeish_file ]]; then
            [[ -f $drakeish_file ]] || { printf 'Local file %s does not exist.\n' "$drakeish_file"; rm -rf -- "$dl"; return 0; }
            cp -- "$drakeish_file" "$dl/drakeish.zip" || { rm -rf -- "$dl"; return 0; }
        else
            command -v curl >/dev/null 2>&1 || { printf 'Cannot download it here: curl is not installed.\n'; drakeish_manual; rm -rf -- "$dl"; return 0; }
            printf 'Downloading (a minute or two)...\n'
            if ! drive_fetch "$DRAKEISHUI_ID" "$dl/drakeish.zip"; then
                printf 'The download failed (no network, or Google Drive refused it, for example when the daily download limit is reached).\n'; drakeish_manual; rm -rf -- "$dl"; return 0
            fi
        fi
        mkdir -p -- "$dl/x"
        if ! unpack_zip "$dl/drakeish.zip" "$dl/x"; then
            printf 'The archive could not be unpacked (it needs unzip, python3 or bsdtar, and a complete download).\n'; drakeish_manual; rm -rf -- "$dl"; return 0
        fi
        src=$dl/x/DrakeishUI
        if ! drakeish_verify "$src"; then
            printf 'The downloaded DrakeishUI does not match its own file list, so it was not installed.\n'; drakeish_manual; rm -rf -- "$dl"; return 0
        fi
    fi
    [[ -d $dest ]] || new=1
    total=$(find "$src" -type f | wc -l)
    printf 'DrakeishUI: checking %d files ...\n' "$total"
    while IFS= read -r -d '' file; do
        rel=${file#"$src"/}
        mkdir -p -- "$dest/$(dirname -- "$rel")" || { printf 'Could not write %s.\n' "$dest"; break; }
        if [[ -f $dest/$rel && $(stat -c %s -- "$dest/$rel") == "$(stat -c %s -- "$file")" ]]; then
            cur=$(hash_of "$dest/$rel")
            if [[ $cur == "$(hash_of "$file")" ]]; then same=$((same + 1)); continue; fi
        fi
        if [[ -f $dest/$rel ]]; then
            [[ -n $bk ]] || bk=$client/FTA-Linux/drakeish-backup/$(date +%Y%m%d-%H%M%S)
            mkdir -p -- "$bk/$(dirname -- "$rel")" && cp -p -- "$dest/$rel" "$bk/$rel" || { printf 'Could not back up %s; left unchanged.\n' "$rel"; continue; }
        fi
        cp -f -- "$file" "$dest/$rel.new" && mv -f -- "$dest/$rel.new" "$dest/$rel" || { rm -f -- "$dest/$rel.new"; printf 'Could not write %s.\n' "$dest/$rel"; continue; }
        changed=$((changed + 1))
    done < <(find "$src" -type f -print0 | sort -z)
    [[ -z $dl ]] || rm -rf -- "$dl"
    if (( new )); then printf 'DrakeishUI installed (%d files) into Interface/AddOns/DrakeishUI.\n' "$changed"
    else printf 'DrakeishUI updated: %d file(s) replaced, %d already current.\n' "$changed" "$same"; fi
    [[ -z $bk ]] || printf 'Replaced files kept in %s\n' "$bk"
    printf 'Restart the game completely (a /reload is not enough) so it finds the new files. DrakeishUI is the default interface; ElvUI and Tukui are switched off at login while it is selected (Interface > Game > Interface style).\n'
}
drakeish_install || printf 'DrakeishUI could not be set up (the install itself is fine).\n'

# ---- model bounds fix --------------------------------------------------------------------------------------------
# One file, Data/patch-YF.mpq (about 0.9 MB): the base client's Patch-YD.mpq has HD copies of a few world models (the Heartswood quest tree, a campfire, tents,
# fallen trees ... 17 in all) whose animation bounds are corrupt, so the game culls them from low camera angles and cannot pick them with the mouse (a quest
# tree that cannot be clicked). The pack only rewrites those bounds; it changes nothing else in the models. It travels inside this installer as FTA-Data/patch-YF.mpq.
# A different patch-YF.mpq that is already there is kept in FTA-Linux/modelfix-backup/. --no-modelfix skips it and is remembered (FTA-Linux/no-modelfix) so later updates
# leave it out; --modelfix installs it again. To remove it from this client, delete Data/patch-YF.mpq. Nothing here can make the install fail.
modelfix_install() {
    local src=$tmp/FTA-Data/patch-YF.mpq dest=$client/Data/patch-YF.mpq marker=$client/FTA-Linux/no-modelfix bk
    [[ -f $src ]] || { printf '\nModel bounds fix: not bundled with this installer.\n'; return 0; }
    if [[ $modelfix == no ]]; then
        mkdir -p -- "$client/FTA-Linux" && : >"$marker" || true
        printf '\nModel bounds fix: not installed; later updates leave it out too (run with --modelfix to change that).\n'; return 0
    fi
    if [[ $modelfix == yes ]]; then rm -f -- "$marker"
    elif [[ -f $marker ]]; then
        printf '\nModel bounds fix: left out (you opted out earlier). Run the installer by hand with --modelfix to add it.\n'; return 0
    fi
    if [[ -f $dest && $(hash_of "$dest") == "$(hash_of "$src")" ]]; then printf '\nModel bounds fix: already current (Data/patch-YF.mpq).\n'; return 0; fi
    if [[ -f $dest ]]; then
        bk=$client/FTA-Linux/modelfix-backup/$(date +%Y%m%d-%H%M%S)
        mkdir -p -- "$bk" && cp -p -- "$dest" "$bk/patch-YF.mpq" && printf 'Kept the previous patch-YF.mpq in %s\n' "$bk" || { printf 'Could not back up the old patch-YF.mpq; left unchanged.\n'; return 0; }
    fi
    cp -f -- "$src" "$dest.new" && mv -f -- "$dest.new" "$dest" || { rm -f -- "$dest.new"; printf 'Could not write %s.\n' "$dest"; return 0; }
    printf '\nModel bounds fix installed: Data/patch-YF.mpq. Quest objects such as the Heartswood tree can be clicked again; the file only corrects 17 models'"'"' bounds. Delete it to undo.\n'
}
modelfix_install || printf 'The model bounds fix could not be set up (the install itself is fine).\n'

# ---- Flamestrike fix + Christmas event pack ----------------------------------------------------------------------
# Data/patch-Z9.mpq (SpellVisual.dbc and SpellVisualKit.dbc: Flamestrike ranks 2-9 played a male voice line and stood with their hands down) is the Flamestrike
# fix proper; --no-flamestrike skips only this file and is remembered (FTA-Linux/no-flamestrike), --flamestrike installs it again.
# Data/patch-ZY.mpq is the DBC overlay and always installs, together with Data/patch-YH.mpq (the Christmas event art): ZY holds Spell.dbc (spell 2120 pointed at a
# working visual, plus the Christmas costume and boss spells), CreatureDisplayInfo, CreatureModelData, ItemDisplayInfo, Item and ItemExtendedCost. A DBC in a patch
# replaces the whole table, so ZY is built on the newest From The Ashes tables (Patch-I, the Murloc patch-ZD, the previous ZY) and has to be rebuilt whenever
# one of them changes (see data/README.md). All three travel inside this installer as FTA-Data/. A different file of the same name is kept in
# FTA-Linux/flamestrike-backup/ (Z9) or FTA-Linux/eventpack-backup/ (ZY, YH). To remove the event pack, delete patch-YH.mpq and put the previous patch-ZY.mpq back.
install_data_files() {   # install_data_files <backup dir name> <file>...   -> sets installed_n
    local bkname=$1 bk="" file src dest; shift; installed_n=0
    for file in "$@"; do
        src=$tmp/FTA-Data/$file dest=$client/Data/$file
        if [[ -f $dest && $(hash_of "$dest") == "$(hash_of "$src")" ]]; then continue; fi
        if [[ -f $dest ]]; then
            [[ -n $bk ]] || bk=$client/FTA-Linux/$bkname/$(date +%Y%m%d-%H%M%S)
            mkdir -p -- "$bk" && cp -p -- "$dest" "$bk/$file" || { printf 'Could not back up the old %s; left unchanged.\n' "$file"; continue; }
        fi
        cp -f -- "$src" "$dest.new" && mv -f -- "$dest.new" "$dest" || { rm -f -- "$dest.new"; printf 'Could not write %s.\n' "$dest"; continue; }
        installed_n=$((installed_n + 1))
    done
    [[ -z $bk ]] || printf 'Kept the previous files in %s\n' "$bk"
}
flamestrike_install() {
    local marker=$client/FTA-Linux/no-flamestrike
    [[ -f $tmp/FTA-Data/patch-Z9.mpq ]] || { printf '\nFlamestrike fix: not bundled with this installer.\n'; return 0; }
    if [[ $flamestrike == no ]]; then
        mkdir -p -- "$client/FTA-Linux" && : >"$marker" || true
        printf '\nFlamestrike fix: not installed; later updates leave it out too (run with --flamestrike to change that).\n'; return 0
    fi
    if [[ $flamestrike == yes ]]; then rm -f -- "$marker"
    elif [[ -f $marker ]]; then
        printf '\nFlamestrike fix: left out (you opted out earlier). Run the installer by hand with --flamestrike to add it.\n'; return 0
    fi
    install_data_files flamestrike-backup patch-Z9.mpq
    if (( installed_n )); then printf '\nFlamestrike fix installed: Data/patch-Z9.mpq (restart the game). Delete it to undo.\n'
    else printf '\nFlamestrike fix: already current.\n'; fi
}
flamestrike_install || printf 'The Flamestrike fix could not be set up (the install itself is fine).\n'
eventpack_install() {
    [[ -f $tmp/FTA-Data/patch-ZY.mpq && -f $tmp/FTA-Data/patch-YH.mpq ]] || { printf '\nChristmas event pack: not bundled with this installer.\n'; return 0; }
    install_data_files eventpack-backup patch-YH.mpq patch-ZY.mpq
    if (( installed_n )); then printf '\nChristmas event pack installed: Data/patch-YH.mpq and Data/patch-ZY.mpq (restart the game).\n'
    else printf '\nChristmas event pack: already current.\n'; fi
}
eventpack_install || printf 'The Christmas event pack could not be set up (the install itself is fine).\n'

# ---- missing-texture fix ----------------------------------------------------------------------
# Data/patch-YG.mpq only adds files that no other archive has, so it overrides nothing. Every install and update checks it and downloads it when it is
# missing or differs (TEXTURE_PATCH_SHA256). A different file of that name is kept in FTA-Linux/texturefix-backup/. Nothing here can make the install fail.
texturefix_manual() {
    printf 'To add it by hand: download %s\nand put patch-YG.mpq in %s/Data, or press Update again later.\n' "${TEXTURE_PATCH_URL:-patch-YG.mpq (the link is in the download notes)}" "$client"
}
texturefix_install() {
    local dest=$client/Data/patch-YG.mpq dl="" src bk
    if [[ $(hash_of "$dest") == "$TEXTURE_PATCH_SHA256" ]]; then printf '\nMissing-texture fix: already current (Data/patch-YG.mpq).\n'; return 0; fi
    printf '\nMissing-texture fix (reindeer mounts and other models that drew green):\n'
    mkdir -p -- "$client/Data" || return 1
    dl=$(mktemp -d "$client/Data/.texturefix.XXXXXX") || return 1
    src=$dl/patch-YG.mpq
    if [[ -n $texture_file ]]; then
        cp -- "$texture_file" "$src" || { printf 'Local file %s cannot be read.\n' "$texture_file"; rm -rf -- "$dl"; return 0; }
    else
        [[ -n $TEXTURE_PATCH_ID ]] && command -v curl >/dev/null 2>&1 || { printf 'Cannot download it here.\n'; texturefix_manual; rm -rf -- "$dl"; return 0; }
        printf 'Downloading (15 MB) ...\n'
        if ! drive_fetch "$TEXTURE_PATCH_ID" "$src"; then
            printf 'The download failed (no network, or Google Drive refused it).\n'; texturefix_manual; rm -rf -- "$dl"; return 0
        fi
    fi
    if [[ $(hash_of "$src") != "$TEXTURE_PATCH_SHA256" ]]; then
        printf 'The file does not match its checksum, so it was not installed.\n'; texturefix_manual; rm -rf -- "$dl"; return 0
    fi
    if [[ -f $dest ]]; then
        bk=$client/FTA-Linux/texturefix-backup/$(date +%Y%m%d-%H%M%S)
        mkdir -p -- "$bk" && cp -p -- "$dest" "$bk/patch-YG.mpq" && printf 'Kept the previous patch-YG.mpq in %s\n' "$bk" || { printf 'Could not back up the old patch-YG.mpq; left unchanged.\n'; rm -rf -- "$dl"; return 0; }
    fi
    if mv -f -- "$src" "$dest"; then printf 'Installed Data/patch-YG.mpq (restart the game). Delete it to undo.\n'; else printf 'Could not write %s.\n' "$dest"; fi
    rm -rf -- "$dl"
}
texturefix_install || printf 'The missing-texture fix could not be set up (the install itself is fine).\n'

# ---- optional login screens ----------------------------------------------------------------------
# A separate download (about 207 MB) kept on Google Drive: ten small packs, installed as
# Data/LoginScreens/login-<name>.mpq, that the launcher's Login tab chooses between. The result must match
# LOGIN_SCREENS_SHA256, and only files named login-*.mpq are copied out of it. Nothing here can make the install fail.
login_screens_manual() {
    printf 'To add them by hand: download %s\nand extract the archive inside %s/Data, so the files are in Data/LoginScreens/.\n' "$LOGIN_SCREENS_URL" "$client"
}
login_screens() {
    local have dl="" got="" x
    have=$(find "$client/Data/LoginScreens" -maxdepth 1 -name 'login-*.mpq' 2>/dev/null | wc -l)
    if (( have >= 10 )); then printf '\nLogin screens: already installed (%d) in Data/LoginScreens.\n' "$have"; return 0; fi
    printf '\nLogin screens: ten themed login and character-select screens you can pick in the launcher (Login tab).\n'
    printf 'They are a separate download of about 207 MB from Google Drive and go into Data/LoginScreens (nothing else is changed).\n'
    if [[ $login_dl != yes ]] && ! ask 'Download them now?' N; then
        printf 'Skipped. You can add them later; the launcher'\''s Login tab has a download button.\n'
        return 0
    fi
    for x in curl sha256sum; do
        command -v "$x" >/dev/null 2>&1 || { printf 'Cannot download them here: %s is not installed.\n' "$x"; login_screens_manual; return 0; }
    done
    local free; free=$(df -Pk -- "$client/Data" 2>/dev/null | awk 'NR==2 { print int($4 / 1024) }')
    if [[ -n $free ]] && (( free < 700 )); then printf 'Not enough free space in %s/Data (%s MB free, about 700 MB needed).\n' "$client" "$free"; return 0; fi
    dl=$(mktemp -d -p "$client/Data" .fta-login-download.XXXXXX) || { printf 'Cannot write to %s/Data.\n' "$client"; return 0; }
    printf 'Downloading (a few minutes)...\n'
    if ! drive_fetch "$LOGIN_SCREENS_ID" "$dl/screens.zip"; then
        printf 'The download failed (no network, or Google Drive refused it, for example when the daily download limit is reached).\n'; login_screens_manual; rm -rf -- "$dl"; return 0
    fi
    got=$(hash_of "$dl/screens.zip")
    if [[ $got != "$LOGIN_SCREENS_SHA256" ]]; then
        printf 'The downloaded file is not the expected one (sha256 %s), so it was not installed.\n' "$got"
        login_screens_manual; rm -rf -- "$dl"; return 0
    fi
    mkdir -p -- "$dl/x"
    if command -v unzip >/dev/null 2>&1; then unzip -q -o "$dl/screens.zip" -d "$dl/x" >/dev/null 2>&1 || true
    elif command -v python3 >/dev/null 2>&1; then python3 -c 'import sys, zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])' "$dl/screens.zip" "$dl/x" 2>/dev/null || true
    elif command -v bsdtar >/dev/null 2>&1; then bsdtar -xf "$dl/screens.zip" -C "$dl/x" 2>/dev/null || true
    fi
    mkdir -p -- "$client/Data/LoginScreens"
    local n=0 f
    for f in "$dl"/x/LoginScreens/login-*.mpq; do
        [[ -f $f ]] || continue
        cp -f -- "$f" "$client/Data/LoginScreens/$(basename -- "$f")" && n=$((n + 1))
    done
    rm -rf -- "$dl"
    if (( n )); then printf 'Installed %d login screens in Data/LoginScreens. Pick one in the launcher (Login tab).\n' "$n"
    else printf 'The archive could not be unpacked (it needs unzip, python3 or bsdtar).\n'; login_screens_manual; fi
    return 0
}
if (( update )); then
    printf '\nLogin screens: not touched by an update.\n'
elif [[ $login_dl != no ]]; then
    login_screens || printf 'Login screens could not be set up (the install itself is fine).\n'
fi

# ---- optional Murloc race patch ------------------------------------------------------------------
# One file, Data/patch-ZD.mpq: the Murloc playable race (model, nine skin colours, the matching game tables and character-creation
# screen). Without it a client cannot create a Murloc. It is a separate download (about 12 MB, Google Drive) that must match
# MURLOC_PATCH_SHA256, or a local file given with --murloc-file. An older copy is kept in FTA-Linux/murloc-backup/. To remove the race
# from this client, delete Data/patch-ZD.mpq. Nothing here can make the install fail.
murloc_manual() {
    printf 'To add it by hand: download %s\nand put the file patch-ZD.mpq in %s/Data.\n' "$MURLOC_PATCH_URL" "$client"
}
murloc_patch() {
    local dest=$client/Data/patch-ZD.mpq have src dl="" got
    have=$(hash_of "$dest")
    if [[ $have == "$MURLOC_PATCH_SHA256" ]]; then printf '\nMurloc race patch: already installed.\n'; return 0; fi
    if [[ $murloc_dl == yes ]]; then rm -f -- "$client/FTA-Linux/no-murloc"
    elif [[ -f $client/FTA-Linux/no-murloc ]]; then
        printf '\nMurloc race patch: left out (you opted out earlier). Run the installer by hand with --murloc to add it.\n'; return 0
    fi
    printf '\nMurloc race patch: adds the Murloc playable race (Alliance) to the character-creation screen and the game tables.\n'
    printf 'It is one 13 MB file, Data/patch-ZD.mpq; delete it to remove the race again.\n'
    [[ -f $dest ]] && printf 'A different patch-ZD.mpq is installed here; it will be kept in FTA-Linux/murloc-backup/.\n'
    (( update )) && printf 'An update installs it so the race shows up. To opt out, run the installer once with --no-murloc; updates then leave it alone.\n'
    if [[ $murloc_dl != yes ]] && ! ask 'Install it now?' Y; then printf 'Skipped.\n'; return 0; fi
    if [[ -n $murloc_file ]]; then
        [[ -f $murloc_file ]] || { printf 'Local file %s does not exist.\n' "$murloc_file"; return 0; }
        src=$murloc_file
    else
        local x
        for x in curl sha256sum; do
            command -v "$x" >/dev/null 2>&1 || { printf 'Cannot download it here: %s is not installed.\n' "$x"; murloc_manual; return 0; }
        done
        dl=$(mktemp -d -p "$client/Data" .fta-murloc-download.XXXXXX) || { printf 'Cannot write to %s/Data.\n' "$client"; return 0; }
        printf 'Downloading...\n'
        if ! drive_fetch "$MURLOC_PATCH_ID" "$dl/patch-ZD.mpq"; then
            printf 'The download failed (no network, or Google Drive refused it).\n'; murloc_manual; rm -rf -- "$dl"; return 0
        fi
        src=$dl/patch-ZD.mpq
    fi
    got=$(hash_of "$src")
    if [[ $got != "$MURLOC_PATCH_SHA256" ]]; then
        printf 'The file is not the expected one (sha256 %s), so it was not installed.\n' "$got"
        murloc_manual; [[ -z $dl ]] || rm -rf -- "$dl"; return 0
    fi
    if [[ -f $dest ]]; then
        local bk=$client/FTA-Linux/murloc-backup/$(date +%Y%m%d-%H%M%S)
        mkdir -p -- "$bk" && cp -p -- "$dest" "$bk/patch-ZD.mpq" && printf 'Kept the previous patch-ZD.mpq in %s\n' "$bk"
    fi
    # copied beside the target and renamed into place, so a running game never sees a half-written archive
    if cp -f -- "$src" "$dest.new" && mv -f -- "$dest.new" "$dest"; then
        printf 'Installed Data/patch-ZD.mpq (Murloc race). Restart the game to see it in character creation.\n'
    else
        rm -f -- "$dest.new"; printf 'Could not write %s.\n' "$dest"
    fi
    [[ -z $dl ]] || rm -rf -- "$dl"
    return 0
}
if [[ $murloc_dl == no ]]; then
    mkdir -p -- "$client/FTA-Linux" && : >"$client/FTA-Linux/no-murloc" || true
    printf '\nMurloc race patch: not installed; later updates leave it out too (run with --murloc to change that).\n'
else
    murloc_patch || printf 'The Murloc patch could not be set up (the install itself is fine).\n'
fi

# ---- character texture size ----------------------------------------------------------------------
# The game builds every character skin in a working picture whose size is the console variable componentTextureLevel: the default 8 means
# 256x256, 9 means 512x512 and 10 means 1024x1024 (this client's own 1024 atlas). Higher resolution character skins (the Murloc skins) only show their detail from 9 up.
# Once per client folder (a marker file FTA-Linux/texture-level-set records it), this adds SET componentTextureLevel "10" to WTF/Config.wtf, only if the file exists and does not
# mention the variable. Nothing already in the file is changed; later changes by the player are never overwritten. --no-texture-level skips it.
texture_level_apply() {
    local cfg=$client/WTF/Config.wtf marker=$client/FTA-Linux/texture-level-set eol=$'\n'
    [[ -f $marker ]] && return 0
    [[ -f $cfg ]] || { printf '\nCharacter textures: no WTF/Config.wtf yet (start the game once), so componentTextureLevel is left at the default. Type /console componentTextureLevel 10 in game for sharper character skins.\n'; return 0; }
    if grep -qi 'componentTextureLevel' "$cfg"; then
        printf '\nCharacter textures: componentTextureLevel is already set in Config.wtf; left alone.\n'
        : >"$marker"; return 0
    fi
    grep -q $'\r' "$cfg" && eol=$'\r\n'
    cp -p -- "$cfg" "$client/FTA-Linux/Config.wtf.before-texture-level" 2>/dev/null || true
    [[ -s $cfg && $(tail -c1 "$cfg" | od -An -c | tr -d ' ') != '\n' ]] && printf '%s' "$eol" >>"$cfg"
    printf 'SET componentTextureLevel "10"%s' "$eol" >>"$cfg" || { printf 'Could not write %s.\n' "$cfg"; return 0; }
    : >"$marker"
    printf '\nCharacter textures: set componentTextureLevel 10 in Config.wtf (1024x1024 character skins; the old file is kept as FTA-Linux/Config.wtf.before-texture-level). Undo with /console componentTextureLevel 8.\n'
}
if (( texture_level )); then
    texture_level_apply || printf 'The texture setting could not be applied (the install itself is fine).\n'
fi

# ---- system libraries ----------------------------------------------------------------------------
printf '\nChecking system libraries...\n'
if ! "$client/FTA-Linux/install-deps.sh"; then
    if (( update )); then
        printf 'Some system libraries are missing. Run FTA-Linux/install-deps.sh --install in the client folder to see and install them.\n'
    elif ask 'Install the missing system libraries now (asks for your password)?' Y; then
        "$client/FTA-Linux/install-deps.sh" --install --yes || fail 'the libraries could not be installed. Run FTA-Linux/install-deps.sh to see the exact command.'
    else
        printf 'Skipped. Run FTA-Linux/install-deps.sh --install in the client folder when you are ready.\n'
    fi
fi

# ---- menu shortcut -------------------------------------------------------------------------------
# With the launcher installed the shortcut opens it (Play is one click inside); "Play directly" starts the game
# without it. An update keeps an existing shortcut, switching it to the launcher, and never adds a new one.
apps=${XDG_DATA_HOME:-$HOME/.local/share}/applications
entry=$apps/fta-linux-client.desktop
if [[ -x $client/FTA-Linux/launcher.sh ]]; then start_script=$client/FTA-Linux/launcher.sh; else start_script=$client/FTA-Linux/play.sh; fi
write_shortcut() {
    mkdir -p -- "$apps"
    {
        printf '[Desktop Entry]\nType=Application\nName=Realmgate\n'
        printf 'Comment=Native Linux client for From The Ashes\nKeywords=From The Ashes;FTA;WoW;Linux;launcher;\n'
        printf 'Exec="%s"\nPath=%s\nTerminal=false\nCategories=Game;\n' "$start_script" "$client"
        if [[ -f $client/FTA-Linux/icon.png ]]; then
            printf 'Icon=%s/FTA-Linux/icon.png\nStartupWMClass=fta-linux-client\n' "$client"
        fi
        if [[ $start_script == */launcher.sh ]]; then
            printf 'Actions=Play;\n\n[Desktop Action Play]\nName=Play directly\nExec="%s/FTA-Linux/play.sh"\n' "$client"
        fi
    } >"$entry"
}
if (( update )); then
    if [[ -f $entry ]] && grep -qF "Exec=\"$client/FTA-Linux/" "$entry" 2>/dev/null; then
        write_shortcut
        printf 'Menu shortcut updated.\n'
    fi
elif (( shortcut )); then
    write_shortcut
    printf 'Added "Realmgate" to your applications menu.\n'
fi

printf '\nDone. Start it any time with:  %s\n' "$start_script"
(( update )) || printf 'Take pieces out again (Murloc race, RealmDesk, addon fixes, texture setting) from the launcher'"'"'s Extras tab or with FTA-Linux/optional.sh; FTA-Linux/uninstall.sh removes everything this installer added.\n'
if [[ $start_script == */launcher.sh ]]; then start_question='Open the launcher now?'; else start_question='Start the game now?'; fi
if ask "$start_question" N; then
    pause=0
    "$start_script" || true
fi
pause_and_exit 0
exit 0
__PAYLOAD__
