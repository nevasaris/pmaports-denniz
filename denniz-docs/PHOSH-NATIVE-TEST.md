# Phosh on the native display: procedure

Prepared 2026-12-31, offline; run the same day (results at the end). Every phone step needs the owner's approval for that exact step, and the owner must be with the phone throughout.

## What changes

`oneplus-denniz-mobile` `0.1-r9` (pmaports-denniz `3086a3fc`): `display_card()` prefers the native `mediatek-drm` card and falls back to simpledrm; `denniz-ui-prepare` only rebinds simpledrm for simpledrm; `denniz-ui-session` skips the 1680-row panel description on a 2400-row display. The simpledrm path behaves as in r8. Offline test: `denniz-docs/tests/test-native-ui.sh <mobile dir>` (5 cases; fails on r8, passes on r9).

The owner chose to skip the damaged-area limit for now: on the native display Phosh uses all 2400 rows, so touch must use all rows too (`USABLE_HEIGHT=2400`). The bottom 30 % shows nothing useful.

The phone runs the test kernel `7.3.3-denniz-disp` (`recovery-run3b.img`) from display test run 3.

## Steps

1. **Build (owner, needs sudo).** Already copied into the build checkout. Run:
   `python3 -B ~/nord/denniz-port/pmbootstrap-3.13.1/pmbootstrap.py --aports ~/nord/denniz-build/pmaports --config ~/nord/denniz-build/pmbootstrap.cfg --work ~/nord/denniz-build/work build oneplus-denniz-mobile`
   Expect `oneplus-denniz-mobile-0.1-r9.apk` in `~/nord/denniz-build/work/packages/edge/aarch64/`.
2. **Install r9 (phone change).** Copy the APK to `/tmp`, check its SHA-256, run `apk add --simulate`, which must show only `oneplus-denniz-mobile (0.1-r8 -> 0.1-r9)`, then install it. Undo: install the saved r8 APK (`~/nord/denniz-known-good/2026-12-30/oneplus-denniz-mobile-0.1-r8.apk`).
3. **Use all rows (phone change).** Back up `/etc/denniz/mobile.conf`, then set `USABLE_HEIGHT=2400`. Undo: restore the backup.
4. **Touch on the test kernel (phone change, owner watches the screen).** `sudo denniz-touch probe`: it checks supplies and temperature, asks for `yes`, powers the touch chip, checks the chip ID and counts interrupts. It must end with `PASS`. Then `sudo denniz-touch test` and drag down slowly: reports should reach about 2399.
5. **Start Phosh (phone change).** `sudo denniz-ui start`. Expected: `renderer gpu on /dev/dri/card1 (native, 2400 rows)` in `journalctl -t denniz-ui`, Phosh on screen, `denniz-guard` running. The owner checks the picture and touch; I watch temperatures, the DSI interrupt rate and `dmesg`. Stop with `sudo denniz-ui stop`.

## Stop rules

- Guard limits apply (SoC 60 °C, battery 42 °C). Stop earlier on anything unexpected.
- Phosh fails to start or the picture is wrong: `sudo denniz-ui stop`, collect `journalctl -t denniz-ui` and `dmesg`, no retries with changes on the phone.
- Lost SSH: `ROLLBACK.md`, Case 1.

## Result, 2026-12-31

All steps ran with owner approval for each.

- r9 built by the owner (`3170c0b6…`, signed `pmos@local-6b352c7a`), installed: only `oneplus-denniz-mobile 0.1-r8 -> 0.1-r9`; the installed scripts match the reviewed ones.
- `/etc/denniz/mobile.conf`: `USABLE_HEIGHT=2400` (backup `/etc/denniz/mobile.conf.r9-backup` with 1680).
- `denniz-touch probe` on the test kernel: PASS. FT3518 ID `54 52` read 6 times without errors, 0 interrupts in 3 s untouched, `usable_height` 2400, axes 0–1079 x 0–2399. The probe's review line (`mt6360-led: Failed to locate of_node` at 1.66 s) is unrelated to touch.
- `denniz-ui start`: `renderer gpu on /dev/dri/card1 (native, 2400 rows)`, compositor up, `denniz-guard` active. **Owner: Phosh is on screen, touch works and lands where it should, animations look smooth.**
- Health: DSI TE 59/s; 0 frames/s while the screen is idle (command mode only sends changed frames); no vblank timeouts, underruns, oops or Phosh warnings; CPU 38.7–40.8 °C, battery 30 °C, 26 min uptime.

Phone state after the test: test kernel `7.3.3-denniz-disp` in `recovery`, mobile r9, full-height touch, Phosh running with the guard. Still a test build (AGENTS.md): don't leave it unattended.
