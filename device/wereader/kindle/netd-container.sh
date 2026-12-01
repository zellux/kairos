#!/system/bin/sh
# Never allow Android routing/firewall management on the host network.
[ "$(/system/bin/getprop ro.boot.private_network)" = 1 ] || exit 1
exec /system/bin/netd
