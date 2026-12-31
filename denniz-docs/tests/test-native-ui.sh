#!/bin/sh
# Offline test of the native-DRM launch path against fake /sys trees. Usage: test-native-ui.sh MOBILE_DIR
set -eu
M=$1
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

mkdir -p "$T/bin" "$T/dev/dri"
ln -s /dev/null "$T/dev/dri/card1"
# Advance the fake boot one step per sleep, without wall-clock delays.
printf '%s\n' '#!/bin/sh' 'printf "." >> "$DENNIZ_DEV/polls"' 'if [ -d "$DENNIZ_SYS/late-card" ]; then' \
	'mv "$DENNIZ_SYS/late-card" "$DENNIZ_SYS/class/drm/card1"' \
	'elif [ -d "$DENNIZ_SYS/class/drm/card1" ] && [ ! -c "$DENNIZ_DEV/dri/card1" ]; then' \
	'ln -s /dev/null "$DENNIZ_DEV/dri/card1"' 'fi' > "$T/bin/sleep"
chmod +x "$T/bin/sleep"

mk_sys() { # $1 kind (native|simpledrm), $2 rows
	S=$T/$1-$2/sys
	mkdir -p "$S/bus/platform/drivers/panfrost" "$S/bus/platform/drivers/mediatek-drm" \
		"$S/bus/platform/drivers/simple-framebuffer" "$S/class/graphics/fb0" "$S/module/simpledrm/parameters"
	echo "1080,$2" > "$S/class/graphics/fb0/virtual_size"
	echo 0 > "$S/module/simpledrm/parameters/usable_height"
	: > "$S/bus/platform/drivers/simple-framebuffer/bind"; : > "$S/bus/platform/drivers/simple-framebuffer/unbind"
	mkdir -p "$S/devices/gpu" "$S/devices/disp" "$S/devices/fb"
	ln -s "$S/bus/platform/drivers/panfrost" "$S/devices/gpu/driver"
	mkdir -p "$S/class/drm"
	mkdir "$S/class/drm/card0"; ln -s "$S/devices/gpu" "$S/class/drm/card0/device"
	if [ "$1" = native ]; then
		ln -s "$S/bus/platform/drivers/mediatek-drm" "$S/devices/disp/driver"
		mkdir "$S/class/drm/card1" "$S/class/drm/card1-DSI-1"; ln -s "$S/devices/disp" "$S/class/drm/card1/device"
	else
		ln -s "$S/bus/platform/drivers/simple-framebuffer" "$S/devices/fb/driver"
		mkdir "$S/class/drm/card1" "$S/class/drm/card1-DSI-1"; ln -s "$S/devices/fb" "$S/class/drm/card1/device"
	fi
	echo "$S"
}

run() { # $1 sys, $2 script, $3 conf
	env PATH="$T/bin:$PATH" DENNIZ_SYS="$1" DENNIZ_DEV="$T/dev" DENNIZ_LIB="$M/denniz-lib.sh" \
		DENNIZ_CONF="$3" XDG_RUNTIME_DIR="$T/run" XDG_CONFIG_HOME="$T/config" sh "$2"
}

sed 's|exec /usr/bin/phoc|env; : phoc|' "$M/denniz-ui-session" > "$T/session"

# 1. Native, conf USABLE_HEIGHT=1680: card1 chosen, no rebind, note about touch, no 1680-row panel overlay.
S=$(mk_sys native 2400); cp "$M/mobile.conf" "$T/c1680"
out=$(run "$S" "$M/denniz-ui-prepare" "$T/c1680" 2>&1) || fail "prepare native: $out"
echo "$out" | grep -q "touch is limited to 1680" || fail "no touch note: $out"
[ "$(cat "$S/module/simpledrm/parameters/usable_height")" = 0 ] || fail "native touched simpledrm"
out=$(run "$S" "$T/session" "$T/c1680" 2>&1) || fail "session native: $out"
echo "$out" | grep -q "^WLR_DRM_DEVICES=/dev/dri/card1$" || fail "wrong card: $out"
echo "$out" | grep -q "^G_RESOURCE_OVERLAYS=" && fail "overlay on 2400 rows"
grep -q "^\[output:DSI-1\]" "$T/run/denniz/phoc.ini" || fail "output name"
grep -q "^phys_height = 151$" "$T/run/denniz/phoc.ini" || fail "phys height: $(cat "$T/run/denniz/phoc.ini")"
echo "$out" | grep -q "on /dev/dri/card1 (native, 2400 rows)" || fail "say line: $out"

# 2. Native, conf USABLE_HEIGHT=2400: no touch note.
sed 's/^USABLE_HEIGHT=.*/USABLE_HEIGHT=2400/' "$M/mobile.conf" > "$T/c2400"
out=$(run "$S" "$M/denniz-ui-prepare" "$T/c2400" 2>&1) || fail "prepare native 2400: $out"
echo "$out" | grep -q "touch is limited" && fail "unexpected touch note"

# 3. simpledrm at 1680 rows: unchanged behaviour, overlay set, no rebind.
S=$(mk_sys simpledrm 1680)
out=$(run "$S" "$M/denniz-ui-prepare" "$T/c1680" 2>&1) || fail "prepare simpledrm: $out"
[ "$(cat "$S/module/simpledrm/parameters/usable_height")" = 0 ] || fail "needless rebind"
rm -rf "$T/run"
out=$(run "$S" "$T/session" "$T/c1680" 2>&1) || fail "session simpledrm: $out"
echo "$out" | grep -q "^WLR_DRM_DEVICES=/dev/dri/card1$" || fail "simpledrm card: $out"
echo "$out" | grep -q "^G_RESOURCE_OVERLAYS=/mobi/phosh/gmobile/devices/display-panels=/usr/share/denniz/display-panels$" || fail "overlay missing"
grep -q "^phys_height = 105$" "$T/run/denniz/phoc.ini" || fail "simpledrm phys height"

# 4. simpledrm at 2400 rows with conf 1680: rebind to 1680 as before.
S=$(mk_sys simpledrm 2400)
out=$(run "$S" "$M/denniz-ui-prepare" "$T/c1680" 2>&1) || fail "prepare simpledrm 2400: $out"
[ "$(cat "$S/module/simpledrm/parameters/usable_height")" = 1680 ] || fail "no rebind"
echo "$out" | grep -q "display: 2400 -> 1680 rows" || fail "rebind message"

# 5. Only the GPU exists at startup; DRM registration and the device node arrive separately.
S=$(mk_sys native 2560)
mv "$S/class/drm/card1" "$S/late-card"
rm "$T/dev/dri/card1"
out=$(run "$S" "$M/denniz-ui-prepare" "$T/c2400" 2>&1) || fail "late DRM: $out"
[ "$(cat "$T/dev/polls")" = '..' ] || fail "did not wait for both DRM registration and device node"

# 6. No display card at all: exactly 30 one-second retries, then return to the console.
S=$T/empty/sys; mkdir -p "$S/class/drm"
: > "$T/dev/polls"
out=$(run "$S" "$M/denniz-ui-prepare" "$T/c1680" 2>&1) && fail "prepare without card succeeded"
echo "$out" | grep -q "no display card .* after 30 s" || fail "wrong timeout error: $out"
[ "$(wc -c < "$T/dev/polls")" -eq 30 ] || fail "wrong retry count"

for f in "$M"/denniz-*; do case "$f" in *.service|*.conf|*.c) ;; *) sh -n "$f" || fail "syntax $f" ;; esac; done
echo "PASS: 6 cases"
