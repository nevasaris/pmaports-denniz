# Rollback for the current denniz install

Updated 2027-01-02. Use this instead of the archive's older instructions, which refer to files on an earlier installation.

Get the owner's explicit approval for each phone write or reboot. The published baseline is **r26** (`linux-oneplus-denniz 7.3.3-r26`, kernel tag `denniz-iommu-rc1`, package commit `80a6a4d46f`) with `oneplus-denniz-mobile 0.1-r11`. The phone currently runs the SIMD-fix test image `7.3.3-denniz-simd1` (r27 candidate, own modules) from `recovery`; the r27 recipe is published but its APK is not built or installed yet. Linux boots from `recovery` with its root in `userdata`. Use `fastboot reboot recovery`, not a normal reboot: `boot` holds Magisk-patched stock Android. The experimental r25 normal `boot` image looped before Linux started; do not retry the TWRP swap until normal boot is independently verified.

## Rollback chain (latest first)

| Step | Artifact (private under `~/nord/`) | Release string / modules | SHA-256 |
| --- | --- | --- | --- |
| r27 | package `linux-oneplus-denniz 7.3.3-r27`; after install its `/boot/boot.img` | `7.3.3-oneplus-denniz`; overwrites r26/r25 modules | recipe published, APK not built yet |
| r26 | `denniz-iommu-build/pkg/r26/boot-r26.img` | `7.3.3-oneplus-denniz`; same modules directory as r25/r27 | `1ff31042f5eb4552012ec5307d456666689bd8b279ba438dbb01ae0118635964` |
| D2b | `denniz-iommu-build/pkg/d2b/recovery-d2b.img` | own release `7.3.3-denniz-iommu-d2b`, own modules | `f4ec713785583ba69b753dd607876c9ccd5866b82747756930a6746f47a04196` |
| r25/r10 pair | `denniz-known-good/2027-01-01/recovery-r25-r10.img` + `userdata-r25-r10.img` + saved r25 APK + `firmware-oneplus-denniz-tfa-private-1-r0.apk` | `7.3.3-oneplus-denniz` r25, mobile r10 | recovery `1d7a0a13808d922a7ad2e9d81ad0eca2c2f5f05e995c00396ddabed55c9cf6f2`; userdata `5f92f74f94ebc8a74522528222c08fb3f1b0015f6b0442595cf5d724d1336100`; tfa APK `cceee67a904fd8d4ae5789741672d17bf7e1f39cd1f0bc7d076eb9eae4e1acaf` |

Check the r25/r10 manifest before use: `cd ~/nord/denniz-known-good/2027-01-01 && sha256sum -c SHA256SUMS`.

**Module-directory rule:** r27, r26 and r25 all use release string `7.3.3-oneplus-denniz`, so installing a newer one overwrites `/lib/modules/7.3.3-oneplus-denniz/`. On the current install that directory holds r26 modules, so the r26 image boots with them today. After r27 is installed, rolling back to r26 needs the r26 APK reinstalled (keep it beside `boot-r26.img`), or use D2b, whose modules live in `/lib/modules/7.3.3-denniz-iommu-d2b/`. The test image `7.3.3-denniz-simd1` has its own modules directory and does not overwrite them.

**The r25 recovery and userdata images are a pair.** The recovery command line pins the filesystem UUIDs, so the older `~/nord/denniz-display-build/rc1-img/recovery-r25.img` (`a0afa559…`) cannot boot the 2027-01-01 root. Use `recovery-r25-r10.img` with its paired `userdata-r25-r10.img` and matching `linux-oneplus-denniz 7.3.3-r25` modules. The saved `userdata` image is an install image, not a backup of current phone data; it contains r25, mobile r10, device 0.5-r0, Wi-Fi firmware 1-r1 and Mesa `999926.3.3-r0`, but the speaker firmware was installed separately and the image has the old `USABLE_HEIGHT=1680` setting. Test images that reuse the same ramdisk and command line also pair with the current userdata.

## Case 1: a test kernel does not boot, or SSH is gone

Restores only `recovery`; does not rewrite `userdata`.

1. If the phone is hot, swollen or smells, unplug USB and stop.
2. Force it off: hold **Power + Volume Up** for 10 s.
3. Enter fastboot: hold **Power + Volume Up + Volume Down**.
4. Check, read-only: `fastboot getvar product` must report `oplus6893`; `fastboot getvar is-userspace` must report `no`.
5. Pick a rollback target from the chain above and check it against the manifest/hashes. For r26, confirm the installed modules match the image: if r27 was installed, reinstall the r26 APK first or use D2b instead. If the installed root or module version is unknown, stop rather than guessing.
6. With approval, flash only `recovery` with the chosen image, for example:
   - r26: `fastboot flash recovery ~/nord/denniz-iommu-build/pkg/r26/boot-r26.img`, then reboot recovery and expect `7.3.3-oneplus-denniz`.
   - D2b: `fastboot flash recovery ~/nord/denniz-iommu-build/pkg/d2b/recovery-d2b.img`, then reboot recovery and expect `7.3.3-denniz-iommu-d2b`.
   - r25 pair: go to Case 2 instead.
7. With separate approval, run `fastboot reboot recovery`. USB SSH should return with the expected `uname -r`.

If modules were installed over the target kernel with the same release string, stop and repair the module set before treating this as a rollback.

## Case 2: the root filesystem is broken, or restoring the r25/r10 pair

Rewriting `userdata` **erases everything on the phone**, including the SSH key setup and any user files. Only do this after Case 1 failed and the owner agrees.

1. Follow steps 1–4 from Case 1. On the host run `cd ~/nord/denniz-known-good/2027-01-01 && sha256sum -c SHA256SUMS`.
2. With explicit approval for data loss, run `fastboot -S 120M flash userdata userdata-r25-r10.img`.
3. With separate approval, run `fastboot flash recovery recovery-r25-r10.img` from that directory. Use the paired recovery image.
4. With separate approval, run `fastboot reboot recovery`.
5. After USB SSH returns, with approval reinstall `firmware-oneplus-denniz-tfa-private-1-r0.apk`, set `USABLE_HEIGHT=2400` in `/etc/denniz/mobile.conf`, and run `denniz-ui enable` (STOCK-CAPTURE.md, Step 5). The root image alone does not include speaker firmware and still has the 1680-row setting.

## Older fallback: R20 (r24)

Saved on the build host in `~/nord/denniz-known-good/2026-12-30/` (mode 0700, never publish). These files are not the current r25/r10 or r26 baseline and must not be mixed with the current root:

| File | Goes to | SHA-256 |
| --- | --- | --- |
| `recovery-boot.img` | `recovery`, with r24 modules only | `f3cadbc69c9b97f043bf699d9b7ac1702e20778bf92a8f83e65e798e0aafab14` |
| `linux-oneplus-denniz-7.3.3-r24.apk` | package on the phone (`apk add`) | see `SHA256SUMS` there |
| `userdata-oneplus-denniz.img` | `userdata` | `af2e1d1fb9881a363a1bd580db90643848238908e1ee9e0b0d08f0379d2228ae` |
| `oneplus-denniz-mobile-0.1-r8.apk` | package on the phone (`apk add`) | see `SHA256SUMS` there |

That root image did not include `firmware-oneplus-denniz-tfa-private`. After restoring it, speakers stay off until the matching package is installed.

## Rule for kernel tests

A test kernel with the same release string (`7.3.3-oneplus-denniz`) installs its modules over the good ones in `/lib/modules`. Case 1 alone would then leave the old kernel with the new modules. So either:

- give test kernels their own release string (for example `CONFIG_LOCALVERSION`), so their modules sit next to the good ones, or
- flash only `recovery` for a test, with any test modules inside its initramfs, and leave `userdata` untouched.

Do not leave a test kernel running unattended. Each phone write or reboot needs its own approval.

## Limits

- There is no independent rescue system: Linux occupies `recovery`, and this bootloader has no usable `fastboot boot`.
- There is no backup of the phone's current `userdata`; the saved images are install images. On 2026-12-31 the owner accepted that existing backups are enough; no new userdata backup is planned. Case 2 loses current phone data.
- Return to stock Android was verified on 2027-01-01; stock booted and formatted `userdata` itself. `boot` is not used to start Linux, and the saved TWRP image is not installed. Installing TWRP replaces the only verified Linux boot path; starting stock Android, if `boot` is restored, can also replace Linux in `recovery`. See STOCK-CAPTURE.md for the full return path.
- If LK hangs in fastboot, the hardware watchdog has returned the phone to `recovery` before (see the archive's `FASTBOOT-HANDOFF.md`).

## Touch height after restoring userdata

The r25 native display uses all 2400 rows. The saved `userdata-r25-r10.img` install image still has the older 1680-row setting. After Case 2, set `USABLE_HEIGHT=2400` and reload touch over SSH; confirm the current setting separately before assuming it. Do not look for the 2026-12-30 `mobile.conf.r9-backup`: it was on the userdata wiped during the stock session.
