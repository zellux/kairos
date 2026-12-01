#!/bin/sh
# Check the M1 core services, binder, property writes, and logd round trip.
set -e
SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
busybox timeout 15 "$SCRIPT_DIR/android-shell.sh" /system/bin/sh <<'EOF'
set -e
[ "$(getprop ro.hardware)" = kindle ]
[ "$(getprop init.svc.logd)" = running ]
[ "$(getprop init.svc.servicemanager)" = running ]
[ "$(getprop logd.kernel)" = false ]
[ "$(getprop logd.auditd)" = false ]
setprop debug.kindle.smoke pass
[ "$(getprop debug.kindle.smoke)" = pass ]
service list
marker=kindle-core-smoke-$$
# logd may still be opening its sockets after init reports it running. Retry
# both the write and read so an initial dropped datagram does not fail boot QA.
i=0
found=false
while [ "$i" -lt 3 ]; do
    log -p i -t KindleSmoke "$marker"
    sleep 1
    if logcat -d -v brief -s KindleSmoke:I '*:S' | grep "$marker"; then
        found=true
        break
    fi
    i=$((i + 1))
done
[ "$found" = true ]
if [ -x /data/local/tmp/kindle_memfd_test ]; then
    /data/local/tmp/kindle_memfd_test
fi
echo 'PASS: M1 core services, property service, binder, and logd'
EOF
