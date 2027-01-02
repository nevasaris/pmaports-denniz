# r27 SIMD clobber fix for Linux in recovery

Status 2027-01-02: **prepared and published as a package recipe; test image phone-tested (PASSED); r27 APK not built or installed yet.** The fix was tested on the phone as test image `7.3.3-denniz-simd1` (`recovery-simd1.img`, branch `denniz-7.3-simd-fix` tip `72761da06e61`). r27 is that kernel built as the normal package with release `7.3.3-oneplus-denniz`, so r27 itself needs its own supervised install test. Like r25 and r26, it runs from `recovery`, not `boot`. Every install, flash and reboot step needs the owner's approval for that step.

What changes for the user: the display vblank hard IRQ no longer clobbers userspace SIMD registers, so the intermittent `systemd --user` crashes (`strextendv_with_separator`) are gone. Display, display IOMMU, touch, Phosh and the rest behave as on r26. Everything r25 lacks is still missing (suspend, CPU frequency scaling, modem, cameras, video decode). See [SIMD-CLOBBER.md](SIMD-CLOBBER.md) for cause, evidence and phone test.

## Pins

| Item | Value |
| --- | --- |
| Base | tag `denniz-iommu-rc1` (`801fc143d4b4`, r26) |
| Release branch | `denniz-7.3-simd-fix` (worktree `linux-iommu-rc1`), tip `72761da06e619ef8951020956ecc627084a87cf0` |
| Tag | `denniz-simd-rc1` (tag object `5d3474d3e0db9acab337f0fba8c0356ffe83eb98`) on `72761da06e61` (created and pushed 2027-01-02) |
| Source tarball | `linux-denniz-simd-rc1.tar.gz`, SHA-512 `6849ac4432fe9c4f4d73ebca98176f364ecb5c0ed97eed7c336221cd2d5ca27d251198244523723e2a82018045f8997317c8a00978a8ee48225839cd08934645`, embedded commit `72761da06e61` |
| Kernel package | `linux-oneplus-denniz` `7.3.3-r27`, release string `7.3.3-oneplus-denniz` |
| Mobile package | `oneplus-denniz-mobile` `0.1-r11` (installed; touch now starts at boot) |
| Test image (phone-tested 2027-01-02, PASSED) | `~/nord/denniz-iommu-build/pkg/simd1/recovery-simd1.img`, SHA-256 `641451a552f494f81513370a320f76a002a7a9bba2425b51db3fe5e91ec5d20a`, release `7.3.3-denniz-simd1` |
| Register test | `~/nord/denniz-iommu-build/tools/vreg-test/denniz-vreg-test`, SHA-256 `4fd9a87d160fd174bb098ca41e4b9320ebb3e71199ab5f2cf6850c2fae313767` |
| Rollback #1 | r26 image `~/nord/denniz-iommu-build/pkg/r26/boot-r26.img`, SHA-256 `1ff31042f5eb4552012ec5307d456666689bd8b279ba438dbb01ae0118635964` (same release string as r27) |
| Fallback #2 | `~/nord/denniz-iommu-build/pkg/d2b/recovery-d2b.img` (`f4ec7137…`, own release string `7.3.3-denniz-iommu-d2b`) |
| Fallback #3 | r25/r10 pair `~/nord/denniz-known-good/2027-01-01/recovery-r25-r10.img` (`1d7a0a13…`) plus the saved r25 APK; see [ROLLBACK.md](ROLLBACK.md) |

## Kernel source

One commit on top of `denniz-iommu-rc1`: `72761da06e61` `drm/mediatek_v2: keep mtk_drm_crtc.c free of FP/SIMD`. `mtk_drm_crtc.o` was built without `-mgeneral-regs-only` because of the `46.1` float `MSYNC_MIN_FPS`; the vblank hard IRQ then zeroed `v31` (`movi v31.4s, #0`) without SIMD save/restore. The float is replaced by integer tenths (`461`) and an integer ns threshold (`21691974`, equal to the old comparison), and the Makefile override is removed. `denniz_defconfig` is unchanged; no config change is needed.

## Phone test (2027-01-02, PASSED)

- On r26, `denniz-vreg-test --cpu 0 --seconds 60`: 3568 `v31` corruptions in 60 s = 3568 display IRQs on CPU0.
- On test image `7.3.3-denniz-simd1`: 0 corruptions with 3569 display IRQs.
- 20/20 fresh `systemd --user` starts succeeded, 0 new core dumps.
- Display IOMMU, touch and Phosh OK.

## Publish

1. Tag `denniz-simd-rc1` on `72761da06e61` and push branch `denniz-7.3-simd-fix` and the tag to `github.com/nevasaris/linux-denniz`: done 2027-01-02.
2. Tarball from the tag: SHA-512 recorded in `device/testing/linux-oneplus-denniz/APKBUILD`; `git get-tar-commit-id` gives `72761da06e61`. Done.
3. Commit the APKBUILD and docs (`SIMD-CLOBBER.md`, this file) on `oneplus-denniz` and push to the `github` fork, never to Nura: done 2027-01-02.

## Build, install and test

Host, no approval needed:

1. `cd ~/nord/denniz-build/pmaports && PYTHONPATH=~/nord/denniz-build/pmb-patched python3 /usr/bin/pmbootstrap -c ~/nord/denniz-build/pmbootstrap.cfg build linux-oneplus-denniz` (the updated APKBUILD is already copied into that checkout).
2. Check the APK's `kernel.release` is `7.3.3-oneplus-denniz` and its DTB equals `a553785b…`.

Phone, each step with approval:

1. Confirm current state (`uname -r`, `/boot/boot.img` checksum, `USABLE_HEIGHT=2400`). r27 has the same release string as r25/r26, so its modules go into `7.3.3-oneplus-denniz` and overwrite r26's.
2. Install the r27 APK (`apk add`), which regenerates `/boot/boot.img`. Copy it to the host, run `verify-recovery-image.py` on it, and record its SHA-256.
3. `fastboot flash recovery <r27 boot.img>`, then `fastboot reboot recovery`. **Never plain-reboot into `boot`**: it holds Magisk stock Android.
4. Pass: `uname -r` prints `7.3.3-oneplus-denniz`; display IOMMU bound as on r26 (0 `swiotlb`, 0 IOMMU faults, 0 Oops); Phosh and touch (auto-started by mobile r11) work; `denniz-vreg-test --cpu 0 --seconds 60` shows 0 mismatches; repeated `systemd --user` starts produce no new cores. Supervise the test.

## Rollback

The r27 package uses release `7.3.3-oneplus-denniz`, the same string as r25/r26, so installing r27 overwrites the `7.3.3-oneplus-denniz` modules. The `7.3.3-denniz-simd1` test modules and the D2b modules (`7.3.3-denniz-iommu-d2b`) are untouched.

Fallback #1 — r26 image (`7.3.3-oneplus-denniz`, same release string; r27 modules remain in place unless an r26 APK is reinstalled), each step with approval:

1. `fastboot flash recovery ~/nord/denniz-iommu-build/pkg/r26/boot-r26.img` (SHA-256 `1ff31042f5eb4552012ec5307d456666689bd8b279ba438dbb01ae0118635964`), then `fastboot reboot recovery`.

Fallback #2 — D2b (`7.3.3-denniz-iommu-d2b`, own release string and own modules), each step with approval:

1. `fastboot flash recovery ~/nord/denniz-iommu-build/pkg/d2b/recovery-d2b.img` (`f4ec7137…`), then `fastboot reboot recovery`.

Fallback #3 — r25/r10 baseline (`7.3.3-oneplus-denniz`, modules overwritten), as in [ROLLBACK.md](ROLLBACK.md): flash `~/nord/denniz-known-good/2027-01-01/recovery-r25-r10.img` (`1d7a0a13…`), reinstall the saved r25 APK over USB SSH and reflash the resulting `/boot/boot.img` if needed.

If SSH does not come back after flashing a recovery image, use ROLLBACK.md, Case 1 and then Case 2.
