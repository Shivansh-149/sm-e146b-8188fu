#!/system/bin/sh
rmmod 8188eu 2>/dev/null
rmmod rtl8188fu 2>/dev/null
rm -f /dev/.rtl8188eu_ready /data/local/tmp/rtl8188eu-auto.log /data/local/tmp/8188fu.log
