#!/bin/sh
# Round A (idle-dim on) and round B (idle-dim off), 3 wake cycles each, as a detached root job:
#   sudo systemd-run --unit=denniz-wake-ab --collect sh /tmp/denniz-wake-ab.sh
# Wi-Fi drops while the screen is blank, so results go to /var/tmp/denniz-wake-ab.log.
# Round B only runs if round A finished; idle-dim is restored either way.
[ "$(id -u)" = 0 ] || { echo "run as root" >&2; exit 2; }
log=/var/tmp/denniz-wake-ab.log
U=$(id -u nevasaris)
G() { runuser -u nevasaris -- env XDG_RUNTIME_DIR=/run/user/$U DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$U/bus gsettings "$@"; }
key=org.gnome.settings-daemon.plugins.power
{
	echo "start $(date +%T), phoc crashes before: $(coredumpctl list --no-pager 2>/dev/null | grep -c /usr/bin/phoc)"
	G set $key idle-dim true
	echo "== round A: idle-dim $(G get $key idle-dim)"
	if sh /tmp/denniz-wake-cycles.sh 3; then
		G set $key idle-dim false
		echo "== round B: idle-dim $(G get $key idle-dim)"
		sh /tmp/denniz-wake-cycles.sh 3 || echo "round B stopped early"
	else
		echo "round A stopped early; round B skipped"
	fi
	G set $key idle-dim true
	echo "end $(date +%T), idle-dim restored to $(G get $key idle-dim), phoc crashes after: $(coredumpctl list --no-pager 2>/dev/null | grep -c /usr/bin/phoc)"
} > "$log" 2>&1
