#!/usr/bin/env bash
# Verify the addon's .toc file:
#   - required metadata is present and Interface is 16001 (WoW Forever),
#   - every file it lists exists,
#   - every .lua file in the addon folder is listed (no forgotten files).
set -euo pipefail

addon_dir="Roguenator"
toc="$addon_dir/Roguenator.toc"
status=0

err() { echo "::error file=$toc::$*"; status=1; }

[ -f "$toc" ] || { err "missing $toc"; exit 1; }

# Strip CRs so a Windows-edited .toc doesn't trip the checks.
content="$(tr -d '\r' < "$toc")"

for key in Interface Title Version SavedVariablesPerCharacter; do
    grep -qE "^## ${key}:" <<<"$content" || err "missing '## ${key}:' line"
done

interface="$(sed -nE 's/^## Interface:[[:space:]]*//p' <<<"$content" | head -n1)"
[ "$interface" = "16001" ] || err "expected '## Interface: 16001', got '${interface}'"

listed="$(grep -vE '^[[:space:]]*(#|$)' <<<"$content" | sed -E 's/[[:space:]]+$//' | tr '\\' '/')"

while IFS= read -r file; do
    [ -n "$file" ] || continue
    [ -f "$addon_dir/$file" ] || err "lists '$file' but $addon_dir/$file does not exist"
done <<<"$listed"

while IFS= read -r path; do
    rel="${path#"$addon_dir"/}"
    grep -qxF "$rel" <<<"$listed" || err "$path is not listed in the .toc, so the client will never load it"
done < <(find "$addon_dir" -name '*.lua' -type f | sort)

if [ "$status" -eq 0 ]; then
    echo "TOC OK: $(grep -c . <<<"$listed") files listed, interface $interface"
fi
exit "$status"
