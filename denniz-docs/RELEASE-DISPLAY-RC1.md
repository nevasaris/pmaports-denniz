# r25 native-display release for Linux in recovery

Status 2027-01-02: historical **r25 release record**. The published baseline is r26 (`RELEASE-IOMMU-RC1.md`), the phone currently runs the SIMD test image `7.3.3-denniz-simd1` (r27 recipe pending), and r25/r10 is the pinned fallback pair; see `ROLLBACK.md`.

Verified on the phone on 2026-12-31. The normal kernel package runs the native display from the `recovery` partition; this does not mean Linux boots from the `boot` partition. The package baseline is [`pmaports-denniz` `2520edc27abb`](https://github.com/nevasaris/pmaports-denniz/tree/2520edc27abbb89cbd9eb7e8f0af89d8665239da) with kernel `7.3.3-r25` and mobile `0.1-r10`.

## Kernel source

Branch `denniz-7.3-display-rc1` in `linux` (worktree `linux-display`), on top of `denniz-7.3` (`966ce0c4`):

- 13 commits cherry-picked from the tested `denniz-7.3-display` branch, with the DEBUG-logging commit and its revert dropped and two follow-up fixes folded into their originals. The tree is identical to the tested branch (`git diff denniz-7.3-display denniz-7.3-display-rc1` is empty before the last commit).
- `349ce217`: `denniz_defconfig` turns on `DRM_MEDIATEK`, `DRM_MEDIATEK_V2` and the AMS643YE05 panel, and turns off `DENNIZ_LKFB` and `DRM_SIMPLEDRM`; `denniz_display_defconfig` is removed. Resolved with `olddefconfig`, its options equal the tested run 6 config except `CONFIG_TRACE_GPU_MEM` (pulled in by `DRM_MSM=m`, which the test config had off only because the sudo-free sandbox lacks Python expat). Release string: `7.3.3-oneplus-denniz`.
- Some cherry-picked commit messages predate the phone tests. Display test runs 3–6 and the release results below record what was tested later.

## Build and installation record

1. The published branch `denniz-7.3-display-rc1` and tag [`denniz-display-rc1`](https://github.com/nevasaris/linux-denniz/tree/denniz-display-rc1) point at `349ce217` and include the LK framebuffer tag fix `966ce0c4`.
2. The [kernel recipe](../device/testing/linux-oneplus-denniz/APKBUILD) pins that tag and the full source checksum. The owner built r25 locally with pmbootstrap 3.13.1. The [mobile recipe](../device/testing/oneplus-denniz-mobile/APKBUILD) pins r10; its launcher waits up to 30 seconds for the display device at boot. Run [`test-native-ui.sh`](tests/test-native-ui.sh) against the mobile package directory to check the launcher offline.
3. With approval for each phone step, r25 replaced r24, regenerated `/boot/boot.img` and was flashed to `recovery`. The resulting image and its matching modules are the r25 fallback; see [ROLLBACK.md](ROLLBACK.md) for the exact artifact and checksum. r10 was installed separately and kept `USABLE_HEIGHT=2400` for full-height touch. The damaged bottom of the display is not cropped.

## Phone results

- Native console and Phosh display, touch, brightness, idle blank, power-key wake, Wi-Fi, USB SSH, and speaker playback passed. The previous slider/blank/wake crash was not reproduced during the release re-test.
- r10 Phosh and the thermal guard started automatically from the working recovery baseline. The guard logged 147 minutes at SoC 36.2–39.8 °C and battery 28–31 °C with no warnings; the owner confirmed at least 30 minutes were supervised.
- The old test module directory `7.3.3-denniz-disp` was removed with approval; `7.3.3-oneplus-denniz` remains installed. The recovery-display release checklist is complete.
- Normal `boot` is not a supported path for this release. The attempted image looped before Linux started. TWRP was removed when Linux recovery was restored. See [ROLLBACK.md](ROLLBACK.md) before any boot change.
