#!/usr/bin/env bash
# Inject a custom debloat list into MysticGSI's patch configs before building.
# MysticGSI removes apps listed in patches/<sdk>/<rom>/config.json under
# "debloat"; built-in lists only exist for some ROM types. This makes debloat
# work for any ROM type.
set -euo pipefail

MYSTIC_DIR="${MYSTIC_DIR:-$(pwd)/mysticgsi}"
PYTHON="${PYTHON:-${MYSTIC_DIR}/.venv/bin/python}"
DEBLOAT_APPS="${DEBLOAT_APPS:-}"
DEBLOAT_PARTITION="${DEBLOAT_PARTITION:-system}"
DEBLOAT_FOLDERS="${DEBLOAT_FOLDERS:-app,priv-app}"
ROM_TYPE="${TYPE:-auto}"
DEBLOAT="${DEBLOAT:-true}"
NO_DEBLOAT="${NO_DEBLOAT:-false}"

die() {
  echo "error: $*" >&2
  exit 1
}

if [ -z "${DEBLOAT_APPS}" ]; then
  echo "No custom debloat list supplied; using MysticGSI's built-in patch lists."
  exit 0
fi
if [ "${DEBLOAT}" = "false" ] || [ "${NO_DEBLOAT}" = "true" ]; then
  echo "::warning::debloat_apps supplied but debloat is disabled; ignoring custom list."
  exit 0
fi

partitions="$(printf '%s' "${DEBLOAT_PARTITION}" | tr ',' '\n' \
  | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | grep -v '^$' | paste -sd, - || true)"
[ -n "${partitions}" ] || die "DEBLOAT_PARTITION must list at least one partition"

for partition in ${partitions//,/ }; do
  case "${partition}" in
    system | product | system_ext) ;;
    *) die "invalid DEBLOAT_PARTITION '${partition}' (allowed: system, product, system_ext)" ;;
  esac
done

[ -x "${PYTHON}" ] || die "${PYTHON} is not executable; run setup-mysticgsi.sh first"
[ -d "${MYSTIC_DIR}/patches" ] || die "${MYSTIC_DIR}/patches not found"

rom_type="${ROM_TYPE%%:*}"
echo "::group::Inject custom debloat list"
echo "Partitions: ${partitions}"
echo "Folders   : ${DEBLOAT_FOLDERS}"
echo "Apps      : ${DEBLOAT_APPS}"
echo "ROM type  : ${rom_type}"

"${PYTHON}" - "${MYSTIC_DIR}/patches" "${DEBLOAT_APPS}" "${partitions}" "${DEBLOAT_FOLDERS}" "${rom_type}" <<'PY'
import json
import os
import sys

patch_root, apps_arg, partitions_arg, folders_arg, requested = sys.argv[1:]
patterns = [item.strip() for item in apps_arg.split(",") if item.strip()]
partitions = [item.strip() for item in partitions_arg.split(",") if item.strip()]
folders = [item.strip() for item in folders_arg.split(",") if item.strip()]
if not patterns or not partitions or not folders:
    raise SystemExit(0)

sdks = sorted(
    name
    for name in os.listdir(patch_root)
    if name.isdigit() and os.path.isdir(os.path.join(patch_root, name))
)
if not sdks:
    raise SystemExit("no numbered patch SDK directories found")

# An explicit vendor type is used directly. For auto/generic/custom, cover
# the two generic patch targets because the real type is detected at build time.
if requested in ("auto", "generic", "custom"):
    roms = ("generic", "custom")
else:
    roms = (requested,)

updated = 0
for sdk in sdks:
    for rom in roms:
        directory = os.path.join(patch_root, sdk, rom)
        os.makedirs(directory, exist_ok=True)
        path = os.path.join(directory, "config.json")
        config = {}
        if os.path.isfile(path):
            with open(path, encoding="utf-8") as handle:
                config = json.load(handle)

        debloat = config.setdefault("debloat", {})
        for partition in partitions:
            target = debloat.setdefault(partition, {})
            for folder in folders:
                entries = target.setdefault(folder, [])
                for pattern in patterns:
                    if pattern not in entries:
                        entries.append(pattern)

        with open(path, "w", encoding="utf-8") as handle:
            json.dump(config, handle, indent=4, ensure_ascii=False)
            handle.write("\n")
        updated += 1

print(f"Added {len(patterns)} pattern(s) to {updated} patch config(s).")
PY

echo "::endgroup::"
