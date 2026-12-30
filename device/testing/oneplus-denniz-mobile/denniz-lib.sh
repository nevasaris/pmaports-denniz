# Shared by the denniz-* tools. POSIX sh.
RENDERER=gpu USABLE_HEIGHT=1680 SCALE=2 UI_HZ=30 IDLE_HZ=2 MAX_SOC=60 MAX_BATTERY=42
SYS=${DENNIZ_SYS:-/sys}		# tests use a fake tree
STATE=${DENNIZ_STATE:-/var/lib/denniz}
CONF=${DENNIZ_CONF:-/etc/denniz/mobile.conf}
[ -r "$CONF" ] && . "$CONF"

MIN_ZONES=15			# of 17 SoC zones; single reads can fail

say() { echo "$*"; }
die() { echo "STOP: $*" >&2; exit 1; }
need_root() { [ "$(id -u)" = 0 ] || die "run this with sudo"; }

# Sets SOC, SOC_ZONE, BATTERY (millidegrees, empty when unreadable) and ZONES (readable SoC zones).
read_temps() {
	SOC='' SOC_ZONE='' BATTERY='' ZONES=0
	for _z in "$SYS"/class/thermal/thermal_zone*; do
		_t=$(cat "$_z/temp" 2>/dev/null) || continue
		case "$_t" in ''|*[!0-9-]*) continue ;; esac
		_n=$(cat "$_z/type" 2>/dev/null)
		case "$_n" in
			bq28z610*) BATTERY=$_t ;;
			*)
				ZONES=$((ZONES + 1))
				if [ -z "$SOC" ] || [ "$_t" -gt "$SOC" ]; then SOC=$_t SOC_ZONE=$_n; fi ;;
		esac
	done
}

show_temps() {
	read_temps
	say "SoC ${SOC:-?} mC ($SOC_ZONE, $ZONES zones), battery ${BATTERY:-?} mC"
}

# Prints why the phone is too hot or cannot be watched. Fails when all is well.
# $1, $2: limits in degrees C.
too_hot() {
	read_temps
	if [ -z "$BATTERY" ]; then echo "battery temperature unreadable"
	elif [ "$ZONES" -lt "$MIN_ZONES" ]; then echo "only $ZONES SoC zones readable"
	elif [ "$SOC" -ge $(($1 * 1000)) ]; then echo "SoC zone $SOC_ZONE at $SOC mC, limit $1 C"
	elif [ "$BATTERY" -ge $(($2 * 1000)) ]; then echo "battery at $BATTERY mC, limit $2 C"
	else return 1; fi
}

# Every LVTS controller must be armed and healthy (PHASE-3C-FIX.md). Prints the problem and fails otherwise.
lvts_ok() {
	_found=0
	for _f in $(find "$SYS/devices/platform" -name hwp_status 2>/dev/null); do
		while read -r _line; do
			_found=$((_found + 1))
			case " $_line " in
				*" armed=1 "*) ;;
				*) echo "LVTS controller not armed: $_line"; return 1 ;;
			esac
			case " $_line " in
				*" degraded=1 "*|*" polled=1 "*|*" setup_failed=1 "*)
					echo "LVTS controller unhealthy: $_line"; return 1 ;;
			esac
		done < "$_f"
	done
	[ "$_found" = 7 ] || { echo "expected 7 LVTS controllers, found $_found"; return 1; }
}

# The DRM card that drives the panel: the native mediatek_v2 driver when it is there
# (test kernels with DRM_MEDIATEK_V2), otherwise the bootloader framebuffer (simpledrm).
display_card() {
	_fb=''
	for _c in "$SYS"/class/drm/card*; do
		case "${_c##*/}" in *-*) continue ;; esac
		case "$(readlink -f "$_c/device/driver")" in
			*/mediatek-drm) echo "/dev/dri/${_c##*/}"; return ;;
			*/simple-framebuffer) _fb="/dev/dri/${_c##*/}" ;;
		esac
	done
	[ -n "$_fb" ] || return 1
	echo "$_fb"
}

# simpledrm or native, for a card printed by display_card.
display_kind() {
	case "$(readlink -f "$SYS/class/drm/${1##*/}/device/driver")" in
		*/simple-framebuffer) echo simpledrm ;;
		*) echo native ;;
	esac
}

panel_hz() {
	_p=$SYS/module/denniz_lkfb/parameters/hz
	[ -w "$_p" ] || return 0
	[ "$(cat "$_p")" = "$1" ] || echo "$1" > "$_p"
}

# Number of the touch chip's I2C bus.
touch_bus() {
	for _b in "$SYS"/bus/i2c/devices/i2c-*; do
		case "$(readlink -f "$_b")" in */11015000.i2c0/*) echo "${_b##*i2c-}"; return ;; esac
	done
	return 1
}

# off         driver not inserted
# unbound     inserted, but it has no chip: it refused the chip ID, or failed earlier
# unverified  bound by a driver that does not check the chip ID (R7 and older)
# on          bound, and the driver itself read the right chip ID before use
touch_state() {
	[ -d "$SYS/module/edt_ft5x06" ] || { echo off; return; }
	_d=$SYS/bus/i2c/devices/$(touch_bus)-0038
	case "$(readlink -f "$_d/driver")" in */edt_ft5x06) ;; *) echo unbound; return ;; esac
	if [ "$(cat "$_d/chip_id" 2>/dev/null)" = "54 52" ]; then echo on; else echo unverified; fi
}
