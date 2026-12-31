# Rollback for the current denniz install

Written 2026-12-30. Replaces the archive's R20 rollback notes (`docs/RECOVERY.md` in `nord2-pmos`): those refer to package bundles in `/root` on the old install, and `userdata` has since been reflashed, so they no longer exist.

Every step that writes to the phone needs the owner's approval for that exact step.

## Known-good images

Saved on the build host in `~/nord/denniz-known-good/2026-12-30/` (mode 0700, never publish):

| File | Goes to | SHA-256 |
| --- | --- | --- |
| `recovery-boot.img` | `recovery` | `f3cadbc69c9b97f043bf699d9b7ac1702e20778bf92a8f83e65e798e0aafab14` |
| `userdata-oneplus-denniz.img` | `userdata` | `af2e1d1fb9881a363a1bd580db90643848238908e1ee9e0b0d08f0379d2228ae` |
| `oneplus-denniz-mobile-0.1-r8.apk` | package on the phone (`apk add`) | see `SHA256SUMS` there; the mobile package before the native-display launcher (r9) |

On 2026-12-30 the first 38,920,192 bytes of the phone's `recovery` partition (`/dev/sdc1`) matched `recovery-boot.img`, and so did `/boot/boot.img`. Both images come from the same `pmbootstrap` build.

The root image does **not** include `firmware-oneplus-denniz-tfa-private`, which was installed on the phone afterwards. After restoring `userdata`, the speakers stay off until that package is installed again.

## Case 1: a test kernel does not boot, or SSH is gone

Restores only `recovery`. All data on the phone stays.

1. If the phone is hot, swollen or smells, unplug USB and stop.
2. Force it off: hold **Power + Volume Up** for 10 s.
3. Enter fastboot: hold **Power + Volume Up + Volume Down**.
4. Check, read-only: `fastboot devices`, `fastboot getvar product` (expect `oplus6893`) and `fastboot getvar is-userspace` (expect `no`).
5. Check the file: `cd ~/nord/denniz-known-good/2026-12-30 && sha256sum -c SHA256SUMS`.
6. `fastboot flash recovery recovery-boot.img`
7. `fastboot reboot recovery`

Never use a plain `reboot`, and never choose a normal start from the boot menu: that starts Android from `boot`, and Android has replaced `recovery` before.

## Case 2: the root filesystem is broken

Rewriting `userdata` **erases everything on the phone**, including the SSH key setup made after the build and any user files. Only do this after Case 1 failed and the owner agrees.

1. Steps 1–5 from Case 1.
2. `fastboot -S 120M flash userdata userdata-oneplus-denniz.img`
3. `fastboot flash recovery recovery-boot.img`
4. `fastboot reboot recovery`
5. Reinstall `firmware-oneplus-denniz-tfa-private` for speaker audio.

## Rule for kernel tests

A test kernel with the same release string (`7.3.3-oneplus-denniz`) installs its modules over the good ones in `/lib/modules`. Case 1 alone would then leave the old kernel with the new modules. So either:

- give test kernels their own release string (for example `CONFIG_LOCALVERSION`), so their modules sit next to the good ones, or
- flash only `recovery` for a test, with any test modules inside its initramfs, and leave `userdata` untouched.

## Limits

- There is no independent rescue system: Linux occupies `recovery`, and this bootloader has no usable `fastboot boot`.
- There is no `userdata` backup and no verified way back to stock Android.
- `backup-from-twrp/recovery.img` (TWRP 3.7.0_11-0 from this phone) could be flashed to `recovery` as a rescue, but it replaces Linux there.
- If LK hangs in fastboot, the hardware watchdog has returned the phone to `recovery` before (see the archive's `FASTBOOT-HANDOFF.md`).

## Touch height after the native-display tests

For the native display, `/etc/denniz/mobile.conf` has `USABLE_HEIGHT=2400` (backup with the old 1680: `/etc/denniz/mobile.conf.r9-backup`). On the known-good kernel (simpledrm) Phosh then uses all 2400 rows too. To go back: `sudo cp -p /etc/denniz/mobile.conf.r9-backup /etc/denniz/mobile.conf`, then reload touch on the next boot (or `sudo denniz-touch load` after unloading). Touch is enabled at boot (`/var/lib/denniz/touch-enabled`); `sudo denniz-touch disable` stops that. The mobile package is r9; reinstall the saved r8 APK only if the launcher itself must go back.

## Data backup

The saved `userdata-oneplus-denniz.img` is the image that was flashed, not a backup of the phone's current data. On 2026-12-31 the owner decided the existing backups are enough; no new `userdata` backup is planned. Case 2 therefore loses the data on the phone.
