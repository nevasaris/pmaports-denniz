# r26 display IOMMU release for Linux in recovery

Status 2027-01-02 (final): **published and installed as r26, the current baseline.** The kernel behaviour passed its phone test as test build D2b (`7.3.3-denniz-iommu-d2b`, two supervised boots, 14 minutes of Phosh use), and the reviewed release candidate rc1 (`recovery-rc1.img`, release `7.3.3-denniz-iommu-rc1`, branch `denniz-7.3-iommu-rc1` tip `801fc143d4b4`) passed its phone test on 2027-01-02 (one supervised boot, 33 s to USB SSH; display IOMMU bound, `MMU_EN` read-back `0x1825`/`0x48` matching the request, one IOMMU group with the five display devices, touch probe PASS, Phosh on card1 native 2400 rows, 0 swiotlb, 0 IOMMU faults, 0 Oops after use, SoC peak 46.9 °C; see [IOMMU-TEST.md](IOMMU-TEST.md)). The r26 recipe and docs were committed to the `github` fork at `80a6a4d46f`; the r26 APK was built, verified, installed and its `/boot/boot.img` (`1ff31042…`, release `7.3.3-oneplus-denniz`) flashed to `recovery` with owner approval. r26 boot passed: display IOMMU bound, 0 swiotlb, 0 IOMMU faults, 0 Oops after owner use; the owner reports it works. Like r25, it runs from `recovery`, not `boot`. Every publish, install, flash and reboot step needed the owner's approval for that step.

What changes for the user: display buffers go through the MM IOMMU, so the `swiotlb buffer is full` messages are gone. Display, touch, Phosh and the rest behave as on r25. Everything r25 lacks is still missing (suspend, CPU frequency scaling, modem, cameras, video decode).

## Pins

| Item | Value |
| --- | --- |
| Base | tag `denniz-display-rc1` (`349ce2178c79`, r25) |
| Release branch | `denniz-7.3-iommu-rc1` (local, worktree `linux-iommu-rc1`), tip `801fc143d4b4` |
| Tag | `denniz-iommu-rc1` on `801fc143d4b4` (created and pushed 2027-01-02) |
| Tested tree | `t-d2b` (`20a78ca83bf8`, worktree `linux-iommu`); `git diff t-d2b denniz-7.3-iommu-rc1` shows only the review fixes: error-path/log changes, removal of the unbuilt downstream SMI source and commit wording |
| Tested image | `~/nord/denniz-iommu-build/pkg/d2b/recovery-d2b.img`, SHA-256 `f4ec713785583ba69b753dd607876c9ccd5866b82747756930a6746f47a04196` |
| rc1 test image (phone-tested 2027-01-02, PASSED) | `~/nord/denniz-iommu-build/pkg/rc1/recovery-rc1.img`, SHA-256 `77200eeeaca24c72261c07c9218f9d74406061bb116eb57bcf8ca098d6533f2d`, release `7.3.3-denniz-iommu-rc1` |
| Kernel package | `linux-oneplus-denniz` `7.3.3-r26`, release string `7.3.3-oneplus-denniz` |
| Mobile package | `oneplus-denniz-mobile` `0.1-r10`, unchanged |
| Fallback #1 | `~/nord/denniz-iommu-build/pkg/d2b/recovery-d2b.img` (`f4ec7137…`, release `7.3.3-denniz-iommu-d2b`) |
| Fallback #2 | `~/nord/denniz-known-good/2027-01-01/recovery-r25-r10.img` (`1d7a0a13…`) plus the r25 APK `~/nord/denniz-build/work/packages/edge/aarch64/linux-oneplus-denniz-7.3.3-r25.apk`; see [ROLLBACK.md](ROLLBACK.md) |

## Kernel source

15 commits on top of `denniz-display-rc1`, rebuilt from the tested branch. The test-only D1/D1b device-tree commits are folded into one device-tree commit, and two D2/D2b follow-ups are folded into the fail-closed commit. Nothing was dropped: the `MMU_EN` read-back log stays because it is the check for secure-world port ownership. Messages were updated from "not tested" to the D2b result. Branch tip `801fc143d4b4` is the tree tested on the phone as `recovery-rc1.img`.

Review fixes amended on 2027-01-02 (old → new): `0a450cfd…` → `56d5e154…` (remove the dead downstream SMI source and fix the message), `f5022679…` → `afce77b5…` (rate-limit the failed larb-get log), `0b764655…` → `faa3bc0e…` (fail the attach on a missing direct mapping), `ac39bc80…` → `cbdd4676…` (put `private->dma_dev` on the error path and correct the message). The branch now differs from tested D2b only by those error-path/log changes, the dead-source deletion and wording; the branch tip was itself phone-tested as rc1 on 2027-01-02 (PASSED).

1. `9ea5b9f1bddc` memory: mtk-smi: leave larb ports alone until the IOMMU binds
2. `56d5e15403b3` drm/mediatek_v2: use mainline mtk-smi instead of the downstream SMI driver
3. `d86aa2c729f3` pmdomain: mediatek: mt6893: keep DISP always on (**denniz-only**, not for upstream)
4. `afce77b5a664` drm/mediatek_v2: only drop larb references that were taken
5. `c24c7640ffcb` memory: mtk-smi: report the larb port state once after configuration
6. `8e741eae1b73` iommu/mtk: give mt6893_data a hw_list for SHARE_PGTABLE (upstream bug, also in v7.4)
7. `6315df37ce9e` arm64: dts: denniz: describe the display SMI, MM IOMMU and DISP domain (D1 + D1b; tree equals the phone-tested D1c)
8. `13ddcdcd1794` iommu/mediatek: honour device-tree direct mappings
9. `faa3bc0e88ee` iommu/mediatek: harden early domain finalisation for MT6893
10. `290d7eee279e` iommu/mediatek: flush the TLB after programming a bank's first table
11. `52987b77bd9b` drm/mediatek_v2: check the LK framebuffer mapping instead of creating it
12. `f9e0cbaa3d31` drm/mediatek_v2: mi_disp: do not detach a display whose attach failed
13. `cbdd4676b9cb` drm/mediatek_v2: fail closed if the display IOMMU setup is incomplete (`ea4c2504` + `ed4027e1` + `20a78ca8`)
14. `4d30c2d3de11` drm/mediatek_v2: wait for the display IOMMU before probing an attached engine
15. `801fc143d4b4` arm64: dts: denniz: attach the display DMA engines to the MM IOMMU

`denniz_defconfig` is unchanged: `MTK_IOMMU`, `MTK_SMI` and the power-domain driver are already on in r25. 14 files, +550/−2577 (2,520 of the deletions are the unused `drivers/memory/mtk-smi-downstream.c`). Only the tip tree and the commit-7 tree (equal to `t-d1c`) were built; the other intermediate commits were not built one by one, and the series has not been bisect-tested.

## Offline checks (2027-01-02)

Built in `~/nord/denniz-iommu-rc1-build/` (copy of the D2b `make.sh`, own `out/`, `LOCALVERSION=-oneplus-denniz`):

- `make denniz_defconfig` gives exactly `ref/config-denniz_defconfig` (the r25 resolution, `DRM_MSM=m`). With `DRM_MSM` switched off for the sandbox (no Python expat, as for rc1 and D2b), the `.config` is byte-identical to the D2b build's.
- Kernel release `7.3.3-oneplus-denniz`. Embedded board DTB `out/arch/arm64/kernel/chopin-board.dtb` is byte-identical to `ref/chopin-board-d2.dtb` and D2b's (`a553785b…`) and occurs once in the Image.
- Against the D2b `vmlinux`: section sizes equal; `.head.text` identical; the remaining differences are in the release string (`init_uts_ns`, `newuname`, vmcoreinfo) and kallsyms table references. 1,591 modules, as for D2b. No compiler warning points at a line added by the branch.
- The package build keeps `DRM_MSM=m` (the r25 setting); that only adds the unused Qualcomm driver modules, as in r25.
- After the review fixes (2027-01-02): the four affected objects (`drivers/iommu/mtk_iommu.o`, `drivers/gpu/drm/mediatek/mediatek_v2/mtk_drm_drv.o`, `mtk_drm_ddp_comp.o`, `mtk_smi_stub.o`) were recompiled in the same sandbox with `make.sh`, with no errors and no new warnings in the changed lines. The full Image and package were not rebuilt after the review fixes; the full-build bullets above are from before them.

## To publish (owner approval needed) — done 2027-01-02

All four steps below were completed on 2027-01-02. Historical procedure:

1. Astra (`gpt-6.3-astra`) review of `git diff denniz-display-rc1 denniz-7.3-iommu-rc1` and the 15 commit messages: done.
2. Create tag `denniz-iommu-rc1` on `801fc143d4b4` and push branch and tag to `github.com/nevasaris/linux-denniz` (`origin` in `linux`): done 2027-01-02.
3. Fill the checksum: in `device/testing/linux-oneplus-denniz/`, run `pmbootstrap checksum linux-oneplus-denniz` and check that only the tarball line changed. Check the tarball's tree: unpack it and diff against the branch (expect no difference).
4. Commit the APKBUILD and this file on `oneplus-denniz` (say AI-assisted) and push to the fork (`github`), never to Nura.

The recipe change (`pkgrel=26`, `_tag=denniz-iommu-rc1`, tarball checksum filled) is committed on the `github` fork at `80a6a4d46f`.

## Phone-test image (built offline 2027-01-02, phone test PASSED 2027-01-02)

Built and packaged offline from worktree `linux-iommu-rc1` at branch `denniz-7.3-iommu-rc1` tip `801fc143d4b4` (clean tree). Built with `LOCALVERSION=-denniz-iommu-rc1` on the `make.sh` command line only; the committed tree and `.config` are unchanged. This gives the test image release string **`7.3.3-denniz-iommu-rc1`**, distinct from r25 and the r26 package (`7.3.3-oneplus-denniz`), so its modules go to `/usr/lib/modules/7.3.3-denniz-iommu-rc1/` and leave r25's modules intact.

Package: `~/nord/denniz-iommu-build/pkg/rc1/`

- `recovery-rc1.img` — SHA-256 `77200eeeaca24c72261c07c9218f9d74406061bb116eb57bcf8ca098d6533f2d`
- `modules-7.3.3-denniz-iommu-rc1.tar.gz` — SHA-256 `c9c97bcdcfa65c9fd9216e59824e39d3705fd3ad3aa83403282c451f17804391`
- `Image.gz` — SHA-256 `a9794e504968b1eb25beaf85b69982ee91eb121df7f6db9d89780590c19e4ce1`
- `ramdisk` — SHA-256 `35d18a9e627b82c8e1ce15ca1e8c860709192ae286b8d50efb912f3f8ed1e8d9`
- `SHA256SUMS` verifies all four.

Offline checks passed (`~/nord/denniz-iommu-build/results/rc1-verify.txt`): `check-image.sh` passes (mkbootimg args, LK DTB and recovery DTBO byte-identical to r25 and D2b; ramdisk prefix is the original r25/r10 ramdisk); `verify-recovery-image.py` PASS; embedded board DTB equals `ref/chopin-board-d2.dtb` (`a553785b…`) byte-for-byte and occurs once in the Image; release string is `7.3.3-denniz-iommu-rc1`; 1,592 `.ko` files all under `usr/lib/modules/7.3.3-denniz-iommu-rc1/` with rc1 vermagic, and `denniz_fastboot_handoff` is in `modules.dep`; the ramdisk segment has the same entries as D2b modulo the release path and no `lib`/`usr`/`usr/lib` entries. Image size matches D2b (40,357,888 bytes).

Status 2027-01-02: **built, installed and phone-tested as the published r26 baseline (PASSED, see [IOMMU-TEST.md](IOMMU-TEST.md)).** Branch and tag were pushed to the kernel fork; the recipe and docs are on the `github` fork at `80a6a4d46f`. The r26 package build and release-string notes elsewhere in this file are unchanged.

## Build, install and test

Host, no approval needed:

1. **Mandatory before installing r26.** Copy the r25 APK to `~/nord/denniz-known-good/2027-01-01/` and add it to `SHA256SUMS` there, so the r25 fallback does not depend on the pmbootstrap work directory.
2. `pmbootstrap build linux-oneplus-denniz`. Check the APK's `kernel.release` is `7.3.3-oneplus-denniz` and its DTB equals `a553785b…`.

Phone, each step with approval:

1. Confirm the current state (`uname -r`, `/boot/boot.img` checksum, `USABLE_HEIGHT=2400`). This procedure was written while the phone ran D2b from `recovery`; r26's modules go into `7.3.3-oneplus-denniz`, the same directory as r25's.
2. Install the r26 APK (`apk add`), which regenerates `/boot/boot.img` as for r25. Copy it to the host, run `verify-recovery-image.py` on it, and record its SHA-256.
3. `fastboot flash recovery <r26 boot.img>`, then `fastboot reboot recovery`. **Never plain-reboot into `boot`**: it holds Magisk stock Android.
4. Pass, as for D2b: `mtk-iommu` on `1411a000`, one IOMMU group with OVL0, OVL0_2L, RDMA0, WDMA0 and POSTMASK0; `MMU_EN` read-back `0x1825`/`0x48`; `mediatek-drm: 5 display devices in one IOMMU domain, LK framebuffer identity-mapped`; Phosh, touch, brightness and screen off/on work; after 10+ minutes of use 0 `swiotlb` lines, 0 IOMMU faults, 0 Oops; SoC under the guard limits. Supervise the test.

## Rollback

D2b has its own release string, so its modules sit at `/lib/modules/7.3.3-denniz-iommu-d2b/`. Do not delete that directory while D2b may still be needed as a fallback. r26 has the same release string as r25 (`7.3.3-oneplus-denniz`), so installing r26 overwrites r25's `/lib/modules/7.3.3-oneplus-denniz/`; flashing `recovery-r25-r10.img` alone would run the r25 kernel with r26 modules (see ROLLBACK.md, "Rule for kernel tests"). The r25 path therefore needs both the r25 image and an r25 APK reinstall.

**Mandatory host pre-install step:** before installing r26, copy the saved r25 APK to `~/nord/denniz-known-good/2027-01-01/` and add it to `SHA256SUMS` there (same as Build, install and test, host step 1). Do not rely on the pmbootstrap work directory.

Note: the offline phone-test image above (`recovery-rc1.img`, release `7.3.3-denniz-iommu-rc1`) uses its own release string, so testing it does not overwrite r25's `/usr/lib/modules/7.3.3-oneplus-denniz/`; the r25-overwrite caveat applies to installing the r26 package with release `7.3.3-oneplus-denniz`.

Fallback #1 — D2b (`7.3.3-denniz-iommu-d2b`, own release string and own modules), each step with approval:

1. `fastboot flash recovery ~/nord/denniz-iommu-build/pkg/d2b/recovery-d2b.img`, then `fastboot reboot recovery`. The image is SHA-256 `f4ec713785583ba69b753dd607876c9ccd5866b82747756930a6746f47a04196` and uses the same ramdisk and command line as r25, so it pairs with the same userdata.
2. Pass: `uname -r` is `7.3.3-denniz-iommu-d2b`, display IOMMU works as in IOMMU-TEST.md, and USB SSH returns. Keep `/lib/modules/7.3.3-denniz-iommu-d2b/` while this fallback may be needed.

Fallback #2 — r25 baseline (`7.3.3-oneplus-denniz`, same release string as r26; modules overwritten), each step with approval:

1. `fastboot flash recovery ~/nord/denniz-known-good/2027-01-01/recovery-r25-r10.img`, then `fastboot reboot recovery`.
2. Over USB SSH, reinstall the saved r25 APK (`apk add --allow-untrusted` with the file), then reflash the resulting `/boot/boot.img` or the saved `recovery-r25-r10.img`.
3. Pass: `uname -r` is `7.3.3-oneplus-denniz`, Phosh and touch as before, `swiotlb` lines back (expected on r25).

apk 3 pins a package installed from a local file: `apk add --allow-untrusted <file>` records a checksum entry in `/etc/apk/world` (`linux-oneplus-denniz><hash`), so a later repository package will not replace it. To unpin, replace that world line with plain `linux-oneplus-denniz` (or run `apk add linux-oneplus-denniz` from the configured repository), then run `apk fix linux-oneplus-denniz`.

If SSH does not come back after flashing a recovery image, use ROLLBACK.md, Case 1 and then Case 2.
