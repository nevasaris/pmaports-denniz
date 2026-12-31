#!/bin/sh
# Usage (as root on the phone): wake-cycles.sh N
# N idle-blank / Shift-key-wake cycles with Phosh running; reports phoc crashes and temperatures.
# Exits 1 when Phosh stops or the phone gets warm, so callers can stop too.
# Needs denniz-shiftkey.py (tests/shiftkey.py) in /tmp.
[ "$(id -u)" = 0 ] || { echo "run as root (e.g. sudo systemd-run ...)" >&2; exit 2; }
crashes() { coredumpctl list --no-pager 2>/dev/null | grep -c /usr/bin/phoc; }
dpms() { cat /sys/class/drm/card1-DSI-1/dpms; }
hot() { for z in /sys/class/thermal/thermal_zone*; do cat "$z/temp"; done | sort -n | tail -1; }
bl() { cat /sys/class/backlight/ams643ye05-denniz/brightness; }
c0=$(crashes)
for i in $(seq 1 "$1"); do
	w=0; while [ "$(dpms)" = On ] && [ $w -lt 120 ]; do sleep 2; w=$((w + 2)); done
	off=$(dpms); bl_off=$(bl)
	sleep 5
	python3 -I /tmp/denniz-shiftkey.py
	sleep 3; on=$(dpms); bl_on=$(bl)
	sleep 12
	h=$(hot)
	echo "$(date +%T) cycle $i: blank after ${w}s ($off, bl $bl_off) -> wake ($on, bl $bl_on); phoc crashes +$(( $(crashes) - c0 )); ui $(systemctl is-active denniz-ui.service); max $h mC"
	[ "$(systemctl is-active denniz-ui.service)" = active ] || { echo "Phosh stopped"; exit 1; }
	[ "$h" -lt 55000 ] || { echo "too warm, stopping"; exit 1; }
done
