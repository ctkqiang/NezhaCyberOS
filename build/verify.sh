#!/bin/sh
set -eu

repo=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
errors=0
tmp="$repo/.verify.$$"

cleanup() {
    rm -f -- "$tmp"
}
trap cleanup EXIT INT TERM

fail() {
    printf 'FAIL %s\n' "$*" >&2
    errors=$((errors + 1))
}

required="
auto/config
config/boot/live.cmdline
config/includes.chroot/etc/nezha/opsec.conf
config/includes.chroot/etc/nezha/persist.conf
config/includes.chroot/etc/nezha/firefox-policies.json
config/includes.chroot/etc/skel/.config/hypr/hyprland.conf
config/includes.chroot/etc/skel/.config/hypr/hyprlock.conf
config/includes.chroot/etc/skel/.config/hypr/hypridle.conf
config/includes.chroot/etc/skel/.config/waybar/config.jsonc
config/includes.chroot/etc/skel/.config/waybar/style.css
config/includes.chroot/etc/skel/.config/fuzzel/fuzzel.ini
config/includes.chroot/etc/skel/.config/foot/foot.ini
config/includes.chroot/etc/skel/.config/fcitx5/profile
config/includes.chroot/etc/skel/.zshrc
config/includes.chroot/etc/skel/.zprofile
config/includes.chroot/usr/local/sbin/nezha-persist
config/includes.chroot/usr/local/sbin/nezha-identity
config/includes.chroot/usr/local/sbin/nezha-bluetooth
config/includes.chroot/usr/local/sbin/nezha-smoke
config/includes.chroot/usr/local/bin/nezha-status
config/includes.chroot/usr/local/bin/nezha-session-menu
config/includes.chroot/usr/local/bin/nezha-firefox-proxy
config/includes.chroot/usr/local/bin/firefox-esr
build/build.sh
build/container.sh
build/detect.sh
build/virtualbox.sh
build/test-qemu.sh
docs/index.html
docs/assets/site.css
docs/assets/site.js
docs/assets/nezha-hero.jpg
docs/assets/nezha-hero.webp
docs/assets/nezha-mark.svg
README.md
README.zh-CN.md
LICENSE
"

for path in $required; do
    [ -e "$repo/$path" ] || fail "missing $path"
done

for path in \
    auto/config \
    build/build.sh \
    build/container.sh \
    build/detect.sh \
    build/virtualbox.sh \
    build/test-qemu.sh \
    build/verify.sh \
    config/hooks/*.hook.chroot \
    config/includes.chroot/usr/local/bin/* \
    config/includes.chroot/usr/local/sbin/*; do
    [ -x "$repo/$path" ] || fail "not executable: $path"
done

for path in "$repo"/build/*.sh "$repo"/config/hooks/*.hook.chroot \
    "$repo"/config/includes.chroot/usr/local/bin/* \
    "$repo"/config/includes.chroot/usr/local/sbin/*; do
    [ -f "$path" ] || continue
    shebang=$(head -n 1 "$path")
    case "$shebang" in
        '#!/bin/sh'|'#!/usr/bin/env sh')
            sh -n "$path" || fail "shell syntax: ${path#$repo/}"
            ;;
        '#!/bin/zsh'|'#!/usr/bin/env zsh')
            if command -v zsh >/dev/null 2>&1; then
                zsh -n "$path" || fail "zsh syntax: ${path#$repo/}"
            fi
            ;;
    esac
done

for path in \
    config/includes.chroot/etc/nezha/firefox-policies.json \
    config/includes.chroot/etc/skel/.config/waybar/config.jsonc; do
    if command -v python3 >/dev/null 2>&1; then
        python3 -m json.tool "$repo/$path" >/dev/null 2>&1 || fail "invalid JSON: $path"
    elif command -v jq >/dev/null 2>&1; then
        jq empty "$repo/$path" >/dev/null 2>&1 || fail "invalid JSON: $path"
    fi
done

: > "$tmp"
for path in "$repo"/config/package-lists/*.list.chroot; do
    package=""
    while IFS= read -r package || [ -n "$package" ]; do
        [ -n "$package" ] || { fail "blank line in ${path#$repo/}"; continue; }
        case "$package" in
            \#*) fail "comments are not supported in package lists: ${path#$repo/}" ;;
            *[!a-z0-9+.:-]*) fail "invalid package name '$package' in ${path#$repo/}" ;;
            *) printf '%s\n' "$package" >> "$tmp" ;;
        esac
    done < "$path"
done

duplicates=$(sort "$tmp" | uniq -d)
if [ -n "$duplicates" ]; then
    fail "duplicate packages: $duplicates"
fi

cmdline=$(cat "$repo/config/boot/live.cmdline")
for token in boot=live noswap username=nezha; do
    case " $cmdline " in
        *" $token "*) ;;
        *) fail "boot cmdline missing $token" ;;
    esac
done
case "$cmdline" in
    *locales=zh_CN.UTF-8*) ;;
    *) fail "boot cmdline does not default to zh_CN.UTF-8" ;;
esac

if grep -Rqs 'windowrulev2\|layerrulev2' "$repo/config/includes.chroot/etc/skel/.config/hypr"; then
    fail "removed Hyprland rule keywords are present"
fi

for token in 'permissions.default.geo' 'media.peerconnection.enabled' 'geo.enabled'; do
    grep -q "$token" "$repo/config/includes.chroot/etc/nezha/firefox-policies.json" ||
        fail "Firefox policy missing $token"
done

if [ ! -s "$repo/config/includes.chroot/usr/share/backgrounds/nezha/nezha-lotus.png" ]; then
    fail "wallpaper asset is missing or empty"
fi

for path in AGENTS.md CLAUDE.md .cursorrules .cursor .claude .codex .continue .windsurf; do
    [ -e "$repo/$path" ] && fail "assistant/editor metadata must not be published: $path"
done

if [ -d "$repo/.git" ]; then
    if git -C "$repo" ls-files | grep -qE '(^|/)(AGENTS|CLAUDE)\.md$|(^|/)\.(cursor|claude|codex)/'; then
        fail "assistant/editor metadata is tracked by git"
    fi
fi

if command -v shellcheck >/dev/null 2>&1; then
    shellcheck -S error \
        "$repo"/build/*.sh \
        "$repo"/config/hooks/*.hook.chroot \
        "$repo"/config/includes.chroot/usr/local/bin/* \
        "$repo"/config/includes.chroot/usr/local/sbin/* || fail "shellcheck reported errors"
fi

if [ "$errors" -ne 0 ]; then
    printf '\n%d check(s) failed\n' "$errors" >&2
    exit 1
fi

printf 'repository checks passed\n'
