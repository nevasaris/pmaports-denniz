#!/bin/sh
# Offline test for denniz-touch's good-probe rules (no phone needed).
# A good probe on this phone stays valid for a rebuilt driver file; "enable" needs only
# a running, verified driver; "load" without any earlier good probe still stops.
set -u
here=$(cd "$(dirname "$0")" && pwd)
pkg=$here/../../device/testing/oneplus-denniz-mobile
T=$(mktemp -d "${TMPDIR:-/tmp}/denniz-touch-test.XXXXXX")
trap 'rm -rf "$T"' EXIT
fail=0
ok() { echo "ok   $*"; }
bad() { echo "FAIL $*"; fail=1; }

# Fake /sys, /proc, state and tools.
mkdir -p "$T/sys/devices/platform/11015000.i2c0/i2c-0" "$T/sys/bus/i2c/devices/0-0038" "$T/sys/bus/i2c/drivers/edt_ft5x06" \
	"$T/proc/sys/kernel/random" "$T/state" "$T/bin" "$T/sys/class/regulator"
ln -s "$T/sys/devices/platform/11015000.i2c0/i2c-0" "$T/sys/bus/i2c/devices/i2c-0"
echo 11111111-2222-3333-4444-555555555555 > "$T/proc/sys/kernel/random/boot_id"
: > "$T/proc/interrupts"
printf 'driver-build-A' > "$T/driver.ko"
for r in LDO1:disabled:1800000 LDO3:enabled:3000000 VTP:disabled:3000000; do
	d=$T/sys/class/regulator/regulator.${r%%:*}; mkdir -p "$d"
	echo "${r%%:*}" > "$d/name"; IFS=: read -r _ s v <<EOF
$r
EOF
	echo "$s" > "$d/state"; echo "$v" > "$d/microvolts"
done
cat > "$T/bin/modinfo" <<EOF
#!/bin/sh
echo "$T/driver.ko"
EOF
# modprobe "loads" the driver: module dir, driver bound, chip ID, build ID note.
cat > "$T/bin/modprobe" <<EOF
#!/bin/sh
mkdir -p "$T/sys/module/edt_ft5x06/notes"
printf 'driver-build' > "$T/sys/module/edt_ft5x06/notes/.note.gnu.build-id"
ln -sfn "$T/sys/bus/i2c/drivers/edt_ft5x06" "$T/sys/bus/i2c/devices/0-0038/driver"
echo "54 52" > "$T/sys/bus/i2c/devices/0-0038/chip_id"
EOF
printf '#!/bin/sh\n' > "$T/bin/dmesg"
printf '#!/bin/sh\necho 0\n' > "$T/bin/id"
chmod +x "$T/bin/"*

# The library reads temperatures and the bus from the fake tree; keep it but override the paths.
run() {
	PATH="$T/bin:$PATH" DENNIZ_SYS="$T/sys" DENNIZ_STATE="$T/state" DENNIZ_PROC="$T/proc" \
	DENNIZ_LIB="$pkg/denniz-lib.sh" sh "$pkg/denniz-touch" "$@" 2>&1
}
unload() { rm -rf "$T/sys/module/edt_ft5x06" "$T/sys/bus/i2c/devices/0-0038/driver"; }

out=$(run load); case "$out" in *"no good probe on this phone"*) ok "load without any probe stops" ;; *) bad "load without probe: $out" ;; esac

# An earlier good probe of another (older) driver file.
echo "$(printf 'old-build' | sha256sum | cut -d' ' -f1) 00000000-0000-0000-0000-000000000000" > "$T/state/touch-probed"
out=$(run load); case "$out" in *"touch is on for this boot"*) ok "load accepts a probe from another driver file" ;; *) bad "load after kernel update: $out" ;; esac
[ "$(wc -l < "$T/state/touch-probed")" = 2 ] && ok "load remembers this boot" || bad "touch-probed: $(cat "$T/state/touch-probed")"

out=$(run enable); case "$out" in *"touch loads at every boot"*) ok "enable with the driver running" ;; *) bad "enable: $out" ;; esac
[ -e "$T/state/touch-enabled" ] && ok "enable flag written" || bad "no enable flag"

unload; rm -f "$T/state/touch-enabled"
out=$(run enable); case "$out" in *"not running"*) ok "enable without a running driver stops" ;; *) bad "enable while off: $out" ;; esac

[ $fail = 0 ] && echo PASS || { echo FAIL; exit 1; }
