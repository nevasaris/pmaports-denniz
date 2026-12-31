# Release candidate 1: native display in the normal kernel package

Prepared 2026-12-31, offline. Goal: the phone runs the native display from the normal `linux-oneplus-denniz` package, not a hand-made test image. Steps 1–4 done the same day (published, packaged, built by the owner, installed and flashed); step 5 partly done, see `TODO.md`.

## Kernel source

Branch `denniz-7.3-display-rc1` in `linux` (worktree `linux-display`), on top of `denniz-7.3` (`966ce0c4`):

- 13 commits cherry-picked from the tested `denniz-7.3-display` branch, with the DEBUG-logging commit and its revert dropped and two follow-up fixes folded into their originals. The tree is identical to the tested branch (`git diff denniz-7.3-display denniz-7.3-display-rc1` is empty before the last commit).
- `349ce217`: `denniz_defconfig` turns on `DRM_MEDIATEK`, `DRM_MEDIATEK_V2` and the AMS643YE05 panel, and turns off `DENNIZ_LKFB` and `DRM_SIMPLEDRM`; `denniz_display_defconfig` is removed. Resolved with `olddefconfig`, its options equal the tested run 6 config except `CONFIG_TRACE_GPU_MEM` (pulled in by `DRM_MSM=m`, which the test config had off only because the sudo-free sandbox lacks Python expat). Release string: `7.3.3-oneplus-denniz`.
- Some cherry-picked commit messages still say "Not tested on the phone." from when they were written; they were tested later in display test runs 3–6. The tag message should say so.

## Steps

1. **Done 2026-12-31, with owner approval:** branch `denniz-7.3-display-rc1` and annotated tag `denniz-display-rc1` pushed to `nevasaris/linux-denniz`; both point at `349ce217`. The branch also published base commit `966ce0c4` (LK videolfb DT fix). Original plan: Push `denniz-7.3-display-rc1` to `nevasaris/linux-denniz` and create an annotated tag (proposed name `denniz-display-rc1`) on its tip. Nura is not involved.
2. **Done:** pmaports-denniz commit with `_tag=denniz-display-rc1`, `pkgrel=25`, tarball SHA-512 `287298f329455690…` (tarball checked: commit `349ce217`, top dir `linux-denniz-denniz-display-rc1`). Copied into the build checkout. Original plan: In `pmaports-denniz` `device/testing/linux-oneplus-denniz/APKBUILD`: `_tag=denniz-display-rc1`, `pkgrel=25`, and the SHA-512 of the downloaded tag tarball. Copy into the build checkout.
3. **Build (owner, sudo).** `pmbootstrap … build linux-oneplus-denniz` (same arguments as for the mobile package).
4. **Install (phone, owner approval per step).** Copy the r25 APK, check it, `apk add --simulate` must show only `linux-oneplus-denniz (7.3.3-r24 -> 7.3.3-r25)`, install. That replaces `/usr/lib/modules/7.3.3-oneplus-denniz` and regenerates `/boot/boot.img`. Then fastboot: flash the new `/boot/boot.img` to `recovery` and boot it.
5. **Re-test, cold boot first:** console picture, touch at boot, Phosh, brightness slider, idle blank and power-key wake, the original crash sequence (slider, then blank, then power-key wake, a few times), Wi-Fi, USB SSH, speaker audio, thermals and charge inhibit over at least 30 minutes, `dmesg` for errors.
6. **Afterwards:** remove the test modules `/usr/lib/modules/7.3.3-denniz-disp`, record the results, and mark the release done in `TODO.md`. Only after that is the phone no longer on a test build.

## Rollback

- Kernel package: reinstall the saved `linux-oneplus-denniz-7.3.3-r24.apk` (`~/nord/denniz-known-good/2026-12-30/`, in `SHA256SUMS`). That restores the R20 modules and `/boot/boot.img`.
- Boot image: `ROLLBACK.md` Case 1 with the known-good `recovery-boot.img` (`f3cadbc6…`), which matches r24.
- The native display needs `USABLE_HEIGHT=2400` and mobile r9; both already in place (see `ROLLBACK.md` for going back to 1680).
