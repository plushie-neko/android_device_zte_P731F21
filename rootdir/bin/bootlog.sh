#!/vendor/bin/sh
echo 0 > /sys/fs/selinux/enforce
/vendor/bin/toybox_vendor mkdir -p /cache/bootlog
while true; do
    /vendor/bin/toybox_vendor dmesg > /cache/bootlog/dmesg.txt 2>&1
    /vendor/bin/toybox_vendor ps -A > /cache/bootlog/ps.txt 2>&1
    /system/bin/getprop > /cache/bootlog/prop.txt 2>&1
    /system/bin/logcat -d > /cache/bootlog/logcat.txt 2>&1
    /vendor/bin/toybox_vendor sync
    /vendor/bin/toybox_vendor sleep 2
done
