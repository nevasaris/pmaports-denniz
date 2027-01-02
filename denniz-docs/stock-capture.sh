#!/system/bin/sh
# Read-only data capture on rooted stock OxygenOS 11 (DN2103).
# Run as root on the phone:
#   adb push stock-capture.sh /data/local/tmp/
#   adb shell su -c 'sh /data/local/tmp/stock-capture.sh base'
#   adb pull /data/local/tmp/capture ~/nord/stock-capture/
# Phases: base, after-suspend (see STOCK-CAPTURE.md).
# Only reads files; never writes to sysfs, procfs or debugfs.
# The output contains device-specific data (device tree atags, boot args,
# calibration). Keep it private; never commit it.
set -u
phase=${1:?phase: base or after-suspend}
O=/data/local/tmp/capture/$phase
mkdir -p "$O" || exit 1
log() { echo "$*" | tee -a "$O/_log.txt"; }

# Copy one readable file, size-capped, with a timeout so a blocking
# debugfs/procfs read cannot hang the run.
grab() {
	f=$1
	[ -f "$f" ] && [ -r "$f" ] || return 0
	case ${f##*/} in
	kmsg|trigger*|*reset*|*reboot*|*trace_pipe*|*sysrq*|*kcore*|*pagemap*|mem|*eeprom*|nvmem) return 0 ;;
	esac
	d=$O/files$(dirname "$f")
	mkdir -p "$d"
	timeout 3 head -c 1048576 "$f" > "$d/${f##*/}" 2>/dev/null || true
}

walk() {
	[ -e "$1" ] || { log "absent: $1"; return 0; }
	find "$1" -xdev -type f 2>/dev/null | while read -r f; do grab "$f"; done
}

log "phase $phase $(date)"
uname -a > "$O/uname.txt"
dmesg > "$O/dmesg.txt" 2>&1
getprop | grep -viE 'serial|imei|meid|iccid|imsi|mac|addr|uuid|ssid|\.sn\]|cid\]' > "$O/getprop-filtered.txt"

if [ "$phase" = base ]; then
	# Boot handoff and live tree from the stock kernel (no TWRP overlay).
	cp /sys/firmware/fdt "$O/live-fdt-stock.dtb" 2>/dev/null
	cat /proc/cmdline > "$O/cmdline.txt"
	cp /proc/config.gz "$O/" 2>/dev/null
	cat /proc/iomem > "$O/iomem.txt"
	cat /proc/modules > "$O/modules.txt"
	ls -l /dev/block/by-name/ > "$O/by-name.txt" 2>&1
	# Priority 1: CPU DVFS, EEM and PTP tables chosen by stock code.
	walk /proc/cpufreq
	walk /proc/eem
	walk /proc/eemg
	walk /proc/cpuhvfs
	walk /proc/mcupm
	walk /sys/devices/system/cpu
	# Priority 3: clocks, regulators, pins.
	for f in clk/clk_summary regulator/regulator_summary gpio \
		pinctrl/pinctrl-devices pinctrl/pinctrl-handles pinctrl/pinctrl-maps; do
		grab /sys/kernel/debug/$f
	done
	walk /sys/kernel/debug/pinctrl
	walk /sys/class/regulator
	# Thermal and power supply (read-only).
	walk /sys/class/thermal
	walk /sys/class/power_supply
	# Priority 5: audio routing and vendor configs for offline reading.
	command -v tinymix >/dev/null && tinymix > "$O/tinymix.txt" 2>&1
	cat /proc/asound/cards > "$O/asound-cards.txt" 2>/dev/null
	dumpsys display > "$O/dumpsys-display.txt" 2>&1
	dumpsys SurfaceFlinger --display-id > "$O/sf-displays.txt" 2>&1
fi

# Priority 2: suspend state (both phases; compare base with after-suspend).
cat /proc/interrupts > "$O/interrupts.txt"
walk /sys/power
for f in suspend_stats wakeup_sources; do grab /sys/kernel/debug/$f; done
walk /sys/kernel/debug/spm
walk /proc/spm_fs
walk /sys/kernel/debug/lpm
cat /sys/kernel/debug/wakeup_sources > "$O/wakeup_sources.txt" 2>/dev/null

log "done: $(find "$O" -type f | wc -l) files in $O"
