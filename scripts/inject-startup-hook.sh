#!/usr/bin/env bash
# Inject a shell script into MysticGSI's patch tree so init runs it at boot.
# MysticGSI still does the actual image build; this only stages hook files.
set -euo pipefail

MYSTIC_DIR="${MYSTIC_DIR:-$(pwd)/mysticgsi}"
STARTUP_HOOK_PATH="${STARTUP_HOOK_PATH:-hooks/startup.sh}"
HOOK_NAME="mystic-startup.sh"
RC_NAME="mystic-startup.rc"

die() {
  echo "error: $*" >&2
  exit 1
}

[ -f "${STARTUP_HOOK_PATH}" ] || die "startup hook not found: ${STARTUP_HOOK_PATH}"
[ -s "${STARTUP_HOOK_PATH}" ] || die "startup hook is empty: ${STARTUP_HOOK_PATH}"
[ -d "${MYSTIC_DIR}/patches/all" ] || die "${MYSTIC_DIR}/patches/all not found"

echo "::group::Inject startup hook"
echo "Hook  : ${STARTUP_HOOK_PATH}"
echo "Target: /system/bin/${HOOK_NAME}"

count=0
for sdk_dir in "${MYSTIC_DIR}"/patches/all/*; do
  [ -d "${sdk_dir}/system" ] || continue

  mkdir -p "${sdk_dir}/system/bin" "${sdk_dir}/system/etc/init"
  cp "${STARTUP_HOOK_PATH}" "${sdk_dir}/system/bin/${HOOK_NAME}"
  chmod 755 "${sdk_dir}/system/bin/${HOOK_NAME}"

  cat > "${sdk_dir}/system/etc/init/${RC_NAME}" <<'RC'
# Injected by Mystic-GSI-Github-Actions.
service mystic_startup /system/bin/sh /system/bin/mystic-startup.sh
    class late_start
    user root
    group root shell
    oneshot
    disabled

on property:sys.boot_completed=1
    start mystic_startup
RC
  count=$((count + 1))
done

[ "${count}" -gt 0 ] || die "no patch SDK directories found under ${MYSTIC_DIR}/patches/all"
echo "Injected into ${count} SDK patch set(s)."
echo "::endgroup::"
