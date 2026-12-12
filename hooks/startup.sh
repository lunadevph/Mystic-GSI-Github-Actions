#!/system/bin/sh
# Example startup hook for Mystic GSI.
# Injected into /system/bin/mystic-startup.sh and launched by init on boot_completed.
# Edit this file (or point startup_hook_path at your own script) before running the workflow.

log -t mystic-startup "Mystic GSI startup hook is running"

# Examples of things you can do here:
#   setprop mystic.startup.ready 1
#   mkdir -p /data/mystic
#   echo "booted" > /data/mystic/boot.log

exit 0
