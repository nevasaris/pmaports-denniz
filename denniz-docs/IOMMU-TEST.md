# Display IOMMU phone test

Prepared 2027-01-01; phone test started 2027-01-02. **D2b passed its supervised phone test on 2027-01-02 (two boots), and the reviewed release candidate `rc1` (`recovery-rc1.img`, release `7.3.3-denniz-iommu-rc1`, branch `denniz-7.3-iommu-rc1` tip `801fc143d4b4`) also passed its phone test on 2027-01-02: the display IOMMU works in this test build.** Earlier images: A bootlooped, C booted, D1b booted until the IOMMU probe oopsed, D1c (the fix) booted, D2 booted but failed closed. **Do not flash A or B.** Current phone state and test log are below. Background and hardware map: [IOMMU.md](IOMMU.md). Step tracking: `TODO.md` ("IOMMU").

## Phone test log (2027-01-02)

- **A (`7.3.3-denniz-iommu-a`, `62606c67…`) failed:** flashed, then bootlooped with no console and no USB; rolled back to `recovery-r25-r10.img`, phone works on r25.
- **A0 (`7.3.3-denniz-iommu`, `349ce217` rebuilt with `DRM_MSM=n`):** booted. Build/repack is fine.
- **C (`7.3.3-denniz-iommu-c`, `55bb6048…`):** the five stage-A code commits without the new device tree (`t-conly`, on top of `349ce217`) **booted** to USB SSH in about 24 s on 2027-01-02. `uname -r` = `7.3.3-denniz-iommu-c`; iommu_groups = 0; swiotlb messages = 0; display in bypass as on r25; mainline `mtk-smi`/`mtk-iommu` drivers bound no device (no DT nodes). Dmesg: `~/nord/denniz-iommu-build/results/c-dmesg.txt`. Conclusion: the stage-A C-only code commits are not the bootloop cause; the new DT (`b1fb9d29`) is the culprit. Note: `denniz_fastboot_handoff.ko` was not listed in `modules.dep` in the C tarball (copied after `modules_install`), so it had to be `insmod`ed by hand to reach fastboot; `tools/mkvariant.sh` now runs `depmod` for later variants.
- **Phone state at the D2b test (2027-01-02, historical): D2b test kernel running from `recovery`, owner supervising.** Current state is in AGENTS.md; the published baseline is r26 and the phone now runs the SIMD test image. The `boot` partition holds Magisk-patched stock Android: never plain-reboot; use reboot-to-bootloader, then `fastboot reboot recovery`. Rollback image: `recovery-r25-r10.img` (`1d7a0a13…`). Any further phone write or reboot needs separate owner approval.
- **D1 (offline only, not flashed):** `t-d1` on top of `t-conly`: the new DT's core nodes only (DISP power domain, mainline SMI common/larb0/larb1, MM IOMMU, old misplaced SMI nodes deleted, vendor M4U nodes disabled), **without** the per-display `power-domains`/`/delete-property/ mediatek,larb` edits and without the `dispsys_config` deletes. Kernel release `7.3.3-denniz-iommu-d`. Packaged at `~/nord/denniz-iommu-build/pkg/d1/`:
  - `recovery-d1.img` SHA-256 `32f88f0f67fdace52a5e2b8c5bc09c8db274eca10cc9965299e573e481e3531a`
  - `modules-7.3.3-denniz-iommu-d.tar.gz` SHA-256 `3fb5150ec53deff145a74ed7e68e50ad7d6a65f7619191dcbe72eb8b16fe3ba8`
  - `Image.gz` SHA-256 `eb1453c6739aee58826f9b3946ed8ea3cabb878d1e32ee5fd1c23f84577af53c`
  - `ramdisk` SHA-256 `17900996fc15f60be3eb2247ae19d94b0ed4c35e405cafb3a8ca54a5c21fdba5`
  - Verified offline: `check-image.sh` passes (mkbootimg args, LK DTB, recovery DTBO byte-identical to r25; ramdisk prefix original); `verify-recovery-image.py` PASS; embedded board DTB (`out/arch/arm64/kernel/chopin-board.dtb`, saved as `ref/chopin-board-d1.dtb`, SHA-256 `ce9c98cc05e956ffc0745be476cf822fd9bf55aebf46d610a2ef1197ffbc9d45`) occurs once in `Image.gz`; kernel release string is `7.3.3-denniz-iommu-d`; `denniz_fastboot_handoff.ko` is in `modules.dep`.
  - DTB diff vs rc1: adds `power-domain@10` and `iommu@1411a000`, converts real `smi_common`/`smi_larb0`/`smi_larb1` to mainline compatibles, deletes the three misplaced SMI nodes, disables the 20 vendor M4U nodes. **Do not use this image:** deleting the misplaced SMI nodes lets dtc reuse phandles `0xc6`, `0xeb` and `0x288` and renumerates 50 other implicit baseline phandles, so display `mediatek,larb` references silently retarget. Superseded by D1b below.
- **D1b (corrected D1, flashed and booted; probe bug found):** `t-d1b` (commit `5fed70b5f565`) on top of `t-d1`/`t-conly`. Same core DT nodes as D1, except the three misplaced SMI nodes are kept with `status = "disabled"` instead of `/delete-node/`. This preserves every old numeric phandle without creating platform devices (the platform bus skips `status = "disabled"` nodes; `of_find_device_by_node()` returns NULL), removes no consumer properties, and keeps D1 diagnostic: no new `iommus`, no translated display clients. Kernel release `7.3.3-denniz-iommu-d1b`. Packaged separately at `~/nord/denniz-iommu-build/pkg/d1b/`:
  - `recovery-d1b.img` SHA-256 `3d0053794f4aff8bd987d7b3ae091873a2a0be301d99ba31233a837658e2cc91`
  - `modules-7.3.3-denniz-iommu-d1b.tar.gz` SHA-256 `ffc0748e24e2f0457650463aaa95e19785546caaab546ddda82a6d93680ddcac`
  - `Image.gz` SHA-256 `3541348d574837a425d4da4b4b729af6ebca3cc73efed00db75e711f877b3438`
  - `ramdisk` SHA-256 `159920987e71e9a18cd4989c4a9dea77678476fbfb6ba8af41e585908cd93b40`
  - Verified offline: `check-image.sh` passes (mkbootimg args, LK DTB, recovery DTBO byte-identical to r25; ramdisk prefix original); `verify-recovery-image.py` PASS; embedded `chopin-board-dtb` (`ref/chopin-board-d1b.dtb`, SHA-256 `73890231be39f2bde311114189bd2629bdde567429d4625115c973208cc06e54`) occurs once in `Image.gz`; release string `7.3.3-denniz-iommu-d1b`; `denniz_fastboot_handoff.ko` in `modules.dep`. DTB audit (`results/d1b-verify.txt`): 685 phandles, **identical map to rc1** (no phandle added, removed or renumbered); `0xc6`=`/smi_larb0@14003000`, `0xeb`=`/smi_larb1@14004000`, `0x288`=`/disp_smi_common@14002000`, all matching rc1 and disabled; no existing node changes except `status` disabled on the three old SMI nodes and 20 vendor M4U nodes, and the intended real SMI common/larb0/larb1 property conversions; two nodes added (`power-domain@10`, `iommu@1411a000`). No memory reservation, voltage, charging or thermal property changed.
  - **Phone test 2027-01-02:** flashed and booted to USB SSH in about 16 s. `uname -r` = `7.3.3-denniz-iommu-d1b`. `1411f000.smi_common` bound to `mtk-smi-common`; `14118000.smi_larb0` and `14119000.smi_larb1` bound to `mtk-smi-larb`; display and DRM bound and the picture stayed. The **deferred `mtk_iommu_probe` oopsed**: NULL read at `0x8`, `pc : mtk_iommu_probe+0x238/0x530`, `lr : mtk_iommu_probe+0x224/0x530`, kernel tainted `O`. `/sys/class/iommu` was empty and `/sys/kernel/iommu_groups` was 0; no device had an `iommu_group` link. The phone stayed reachable. Oops excerpt: `~/nord/denniz-iommu-build/results/d1b-oops.txt`.
  - **Cause (confirmed from exact D1b vmlinux):** rebuilt from `t-d1b` (`5fed70b5f565`) with the original toolchain, config and build stamp; `Image.gz` is byte-identical to `pkg/d1b/Image.gz` (SHA-256 `3541348d574837a425d4da4b4b729af6ebca3cc73efed00db75e711f877b3438`), `vmlinux` is 212,548,592 bytes, SHA-256 `b56ddbd54dd7913c2988db464d2f296e11de3481b90c98ab4076598956c38c00`. `mtk_iommu_probe` is at `0xffff800080ca52f0`; +0x238 is `0xffff800080ca5528: f9400402 ldr x2, [x0, #0x8]` in `list_add_tail` (`include/linux/list.h:206`) from `drivers/iommu/mtk_iommu.c:1421`. The Oops code bytes match and register `x0` is 0. `mt6893_data` at `0xffff800081f95218` has flags `0x6b2` with `SHARE_PGTABLE` set but `hw_list` at `+0x18` is NULL, so `list_add_tail(&data->list, data->plat_data->hw_list)` dereferences NULL. Details: `results/d1b-symbolize.txt`.
- **D1c (packaged offline, then phone test passed below):** `t-d1c` (commit `d107d826e883`) on top of `t-d1b`; one-line change adds `.hw_list = &m4ulist` to `mt6893_data` in `drivers/iommu/mtk_iommu.c`. Every other `SHARE_PGTABLE` entry initialises `hw_list`; the same missing initialiser exists in upstream v7.3.3 and v7.4. Existing tags are unchanged. Kernel release `7.3.3-denniz-iommu-d1c`. Packaged separately at `~/nord/denniz-iommu-build/pkg/d1c/`:
  - `recovery-d1c.img` SHA-256 `4fa4b5ab0e85436f69e92248e671d4145aeaea62ff8db973586f6f41a9196f8b`
  - `modules-7.3.3-denniz-iommu-d1c.tar.gz` SHA-256 `6fbabc22d4546a9f166a9a47cb890c2e5a8520df00f0197a79bfd50e2f5709f7`
  - `Image.gz` SHA-256 `edb063c5982a69796498cfb4b53439c409097cf21b8a620292f2755af7d65aab`
  - `ramdisk` SHA-256 `b6be4a842d5dc3c8fcd37aeedcd96bab38ccfc0eacc98f74fd957a2e9edf163c`
  - Verified offline: `SHA256SUMS` OK; `check-image.sh` passes (mkbootimg args, LK DTB and recovery DTBO byte-identical to r25; ramdisk prefix original); `verify-recovery-image.py` PASS; module tarball has 1,592 `.ko` files, only under the release directory, with `denniz_fastboot_handoff.ko` in `modules.dep`. Compared with decompressed exact D1b `Image`, only 49 bytes differ: `mt6893_data.hw_list` is now `0xffff800083284c68` (`m4ulist`) instead of NULL, plus build release/timestamp strings, GNU build-id, initramfs timestamps, and build metadata (one kallsyms name suffix and one relocation byte from the added source line). No `.text` code changed.
  - **Phone test 2027-01-02: passed.** Booted to USB SSH; `mtk-iommu` bound on `1411a000`, `mtk-smi-common` on `1411f000`, `mtk-smi-larb` on `14118000` and `14119000`; `/sys/class/iommu` registered; 0 IOMMU groups (expected, nothing attached); the D1b Oops is gone; no new faults. Phone left on D1c under supervision.
- **D2 (offline, not flashed): display attach on D1c.** Branch `t-d2` (`5e96c023bae02d15a017beb91fcc68ab53407174`) on `t-d1c`: the four stage-B code commits, a TLB flush after the first page-table base write, a fail-closed check that covers every display DMA engine, and a new DT commit that attaches OVL0, OVL0_2L, RDMA0, WDMA0 and POSTMASK0 with LK's framebuffer identity-mapped. Review and reasoning: IOMMU.md, "Stage B review and D2". Kernel release `7.3.3-denniz-iommu-d2`. Packaged at `~/nord/denniz-iommu-build/pkg/d2/`:
  - `recovery-d2.img` SHA-256 `3014785b8c700106c4ed7dde51636bbfa30d046f80ad4a27a77ae9079dbff4d8`
  - `modules-7.3.3-denniz-iommu-d2.tar.gz` SHA-256 `9d263060653f6826fd10d3d3e76324745100a0ded1c80000040f8a1f1931ce02`
  - `Image.gz` SHA-256 `60b2a6a0aaf1f43e444683e739f0e1b4e60a9867a3da53ad42127b7e7c7704cc`
  - `ramdisk` SHA-256 `a5bac7cbcb040afcc12ec85215d4edf75cb59a52af85d79926f26a4b66c4d375`
  - Verified offline (`results/d2-verify.txt`): `SHA256SUMS` OK; `check-image.sh` passes (mkbootimg args, LK DTB and recovery DTBO byte-identical to r25; ramdisk prefix original); `verify-recovery-image.py` PASS; 1,592 `.ko` files, all under the release directory, with `denniz_fastboot_handoff.ko` in `modules.dep`; board DTB `ref/chopin-board-d2.dtb` (`a553785b…`) occurs once in the Image. DTB against D1b/D1c: the phandle map is identical (685 phandles) plus `iommu@1411a000` = `0x7100` and the framebuffer node = `0x7101`. The resolved diff changes only `iommus`, `mediatek,larb` and `memory-region` on the five engines, plus `iommu-addresses` on `mblock-16-framebuffer`, whose `reg` and `no-map` are unchanged. No memory reservation, voltage, charging or thermal property changed. Build warnings: none new in the touched files.
  - **D2 phone test (each step needs approval; rollback target: D1c or r25).** Use the steps below with X = d2 and `recovery-d2.img`, after confirming the current state.
    - Pass: boots to USB SSH; `mediatek-drm: 5 display devices in one IOMMU domain, LK framebuffer identity-mapped`; one IOMMU group holding the five devices; `larb0`/`larb1` `MMU_EN requested 0x1825 / 0x48` with equal read-back; `LK framebuffer 0x0000000078810000+0x1df0000 identity-mapped`; picture continuous; Phosh, blank/unblank and brightness work; no M4U faults; no `swiotlb buffer is full`.
    - Stop and roll back at once on: read-back 0 with a non-zero request (secure world owns the ports), `not identity-mapped`, `direct mapping … missing at attach`, a fault flood, a black or garbled screen that stays, no SSH within 90 s, or SoC above 45 °C. `display IOMMU setup incomplete, not binding` is a safe failure: LK's picture stays and there is no Phosh. Collect `dmesg`, then roll back.
  - **D2 phone test 2027-01-02: failed, safe.** Booted to USB SSH. `mtk-iommu` (`1411a000`), `mtk-smi-common` (`1411f000`) and both larbs (`14118000`, `14119000`) had no driver, no probe or error line, were not in `devices_deferred`, `waiting_for_supplier` 0; `/sys/class/iommu` empty. The five attached engines logged `deferred probe timeout, ignoring dependency` and bound untranslated; `mtk_drm_iommu_precheck` refused the display (`display IOMMU setup incomplete, not binding`), and the unbind oopsed in `mi_disp_remove_device_attributes` <- `mtk_dsi_unbind` inside `deferred_probe_work_func`. Logs: `results/d2-dmesg.txt`, `results/d2-state.txt`.
  - **D2 root cause (offline, 2027-01-02).** Three bugs; the DTB was not one of them (resolved D1b→D2 diff is exactly the intended five engines plus `iommu-addresses`, and D2b's DTB is byte-identical to D2's).
    1. *Ordering.* The IOMMU chain can only probe after the deferred-probe timeout. Its clock, the SMI common's clocks and the DISP power-domain clocks come from the MM clock device that `mtk-mmsys` registers in its probe, and mmsys (`dispsys_config`) only probes at the timeout: `mediatek-drm.7.auto`, which mmsys creates, first appears at 27.646 s, and D1b's deferred `mtk_iommu_probe` ran at 27.5 s. [Inference] What holds mmsys back is fw_devlink: its `mboxes` name `gce_mbox_sec@10228000` (`mediatek,mailbox-gce-sec`), for which the tree has no driver; every other mandatory supplier of the node is bound. The chain then needs several rounds (mmsys, power controller, SMI common, larbs, IOMMU), while each display engine stops waiting for its `iommus` after one (`driver_deferred_probe_check_state()` returns `-ENODEV` once the timeout has passed). D2's "Failure" reasoning assumed the IOMMU would be ready before the timeout.
    2. *Check too wide.* The fail-closed check also counted `mediatek-drm.7.auto`: blocks without their own component driver use the DRM master as their device, and the master carries `dispsys_config`'s node with its leftover `iommus` on the disabled vendor M4U. This would have refused the display even with the IOMMU working.
    3. *Why nothing else probed.* `mi_disp_feature_attach_display()` had failed (debugfs not mounted) and cleared its device; `mtk_dsi_bind()` ignores that, and the detach in `mtk_dsi_unbind()` passed NULL to `sysfs_remove_groups()` (fault at `0x30` = `kobj->sd`). The Oops killed the one `deferred_probe_work_func` worker. The IOMMU, SMI common and larbs were still on the *active* deferred list behind the DSC device, so they were never retried; `devices_deferred` prints only the *pending* list, and the timeout work hung in `flush_work()` before printing `deferred probe pending`. This matches every symptom in `d2-state.txt` (`drivers/base/dd.c`: `deferred_probe_work_func`, `deferred_devs_show`, `deferred_probe_timeout_work_func`).
    - Read-only check that would confirm the [Inference] in point 1, on r25, D1c or D2b: `ls /sys/class/devlink | grep -i gce_mbox_sec`, `cat` the `status` of any link to `14116000.dispsys_config`, `ls /sys/bus/platform/devices/10228000.gce_mbox_sec/driver` (expected absent), and the timestamps of `deferred probe timeout` versus `mediatek-drm: Adding component match`. D2b does not depend on why the IOMMU is late.
- **D2b (offline, not flashed): D2 with the three fixes.** Branch `t-d2b` (`20a78ca83bf8`) on `t-d2`; DT unchanged.
  - `8e96f87b` mi_disp: do not detach a display whose attach failed (fixes the Oops; a fail-closed refusal no longer kills deferred probing).
  - `696ed05b` mediatek_v2: `mtk_ddp_comp_init()` returns `-EPROBE_DEFER` (`waiting for its IOMMU`) while the component's own `iommus` names an available IOMMU and the device has no IOMMU group. While an engine has no driver, the IOMMU's registration configures it (`__iommu_probe_device()` calls the bus `dma_configure`), so its next retry binds translated. If the IOMMU never probes, the five stay in `devices_deferred`, the display does not bind and LK's picture stays. Nodes whose `iommus` name the disabled vendor M4U are unaffected.
  - `20a78ca8` mediatek_v2: the fail-closed check skips blocks owned by the DRM master; the DMA device and all display DMA engines are still checked.
  - Kernel release `7.3.3-denniz-iommu-d2b`. Packaged at `~/nord/denniz-iommu-build/pkg/d2b/`:
    - `recovery-d2b.img` SHA-256 `f4ec713785583ba69b753dd607876c9ccd5866b82747756930a6746f47a04196`
    - `modules-7.3.3-denniz-iommu-d2b.tar.gz` SHA-256 `bdd5f008e06b60eca5c248f8eeff4bb4217f70cf3f2535972a2f891eb5952efe`
    - `Image.gz` SHA-256 `e0daf267c266e701d452e87f88c866c9fcd5876086cf2eb274fb298635f82457`
    - `ramdisk` SHA-256 `814ee1ad76070dee8b1fbedceae9e828e000400a49cb7cb7f9ba3768e2bd33ca`
  - Verified offline (`results/d2b-verify.txt`): `SHA256SUMS` OK; `check-image.sh` passes (mkbootimg args, LK DTB and recovery DTBO byte-identical to r25; ramdisk prefix original); `verify-recovery-image.py` PASS; 1,592 `.ko`, all under the release directory, `denniz_fastboot_handoff` in `modules.dep`; board DTB `ref/chopin-board-d2b.dtb` byte-identical to D2's (`a553785b…`) and present once in the Image; both new strings present. No new build warnings in the touched code.
  - Expected on the phone: the display binds later than on r25 (after the IOMMU, a few deferred rounds past the timeout), with a few repeated `deferred probe timeout, ignoring dependency` lines from the five engines before that. Pass criteria, stop conditions and steps are as for D2 with X = d2b and `recovery-d2b.img`. A refusal by the check is now a clean safe failure (no Oops); collect `dmesg` and `cat /sys/kernel/debug/devices_deferred`.


## D2b phone test result (2027-01-02): PASSED

Supervised by the owner, two boots of `recovery-d2b.img` (`f4ec7137…`, branch `t-d2b` `20a78ca83bf8`, release `7.3.3-denniz-iommu-d2b`). Raw evidence is in `~/nord/denniz-iommu-build/results/`; those files contain MAC addresses, so refer to them by path and do not quote them.

Both boots:

- `mtk-iommu` on `1411a000`, SMI common on `1411f000`, larb0 `14118000` and larb1 `14119000` bound.
- One DMA IOMMU group holding OVL0, OVL0_2L, RDMA0, WDMA0 and POSTMASK0.
- `MMU_EN` read-back larb0 `0x1825`, larb1 `0x48`, equal to the request, so the secure world does not hold these ports.
- Log line: `5 display devices in one IOMMU domain, LK framebuffer identity-mapped`.

After 14 min of Phosh use (apps, scrolling, brightness, 3 screen off/on cycles, Wi-Fi connect): 0 `swiotlb` lines, 0 IOMMU faults, 0 Oops, `phoc` not restarted. The owner reports everything looks OK. GPU test passed (200 frames). SoC peaked at 49.9 °C (guard limits: SoC 60, battery 42; r25 peaked at 49.2 °C earlier).

Side findings from the test sessions:

- The restored r25/r10 `userdata` had `USABLE_HEIGHT=1680`. Set to 2400 on the phone; backup at `/etc/denniz/mobile.conf.bak-1680`.
- `denniz-ui` and `denniz-touch` were not enabled after the restore, and there was no saved Wi-Fi. Since then `denniz-ui` is enabled and mobile r11 auto-starts touch at boot.
- Boot 1: the `systemd-backlight` unit failed; boot 2: OK.
- `denniz-ui stop` hits a SIGTERM timeout (known).

### Bisect summary

- **A:** bootlooped with no console. Deleted SMI nodes renumbered phandles; the IOMMU probe would also have crashed.
- **A0** (rc1 rebuilt and repacked): booted. Build and repack are fine.
- **C** (stage-A code, no new DT): booted.
- **D1:** packaged, never flashed (phandle renumbering found).
- **D1b:** booted, SMI bound, IOMMU probe NULL Oops (`hw_list` missing for `SHARE_PGTABLE`).
- **D1c:** booted, IOMMU registered, no Oops.
- **D2:** booted, display unbound. Three causes: IOMMU probe ordering against the deferred-probe timeout, a fail-closed check that was too wide, and an `mi_disp` unbind Oops that killed the deferred-probe worker.
- **D2b:** fixed all three. Passed.
- Image B must not be used.

### Next

- Release candidate `rc1` passed its phone test on 2027-01-02 (`recovery-rc1.img`, branch `denniz-7.3-iommu-rc1` tip `801fc143d4b4`; see below and `RELEASE-IOMMU-RC1.md`).
- Published 2027-01-02: tag `denniz-iommu-rc1` pushed, checksum/APKBUILD committed to the `github` fork at `80a6a4d46f`, r26 APK built, installed and tested; see RELEASE-IOMMU-RC1.md.

## rc1 test image (phone test passed 2027-01-02)

Packaged 2027-01-02 in `~/nord/denniz-iommu-build/pkg/rc1/`, built from the reviewed branch `denniz-7.3-iommu-rc1` tip `801fc143d4b4` with `LOCALVERSION=-denniz-iommu-rc1` on the command line only (tree/config unchanged):

- Release string: `7.3.3-denniz-iommu-rc1` (own modules directory `/usr/lib/modules/7.3.3-denniz-iommu-rc1/`; does not overwrite r25 or D2b modules).
- `recovery-rc1.img` — SHA-256 `77200eeeaca24c72261c07c9218f9d74406061bb116eb57bcf8ca098d6533f2d`
- `modules-7.3.3-denniz-iommu-rc1.tar.gz` — SHA-256 `c9c97bcdcfa65c9fd9216e59824e39d3705fd3ad3aa83403282c451f17804391`
- `Image.gz` — SHA-256 `a9794e504968b1eb25beaf85b69982ee91eb121df7f6db9d89780590c19e4ce1`
- `ramdisk` — SHA-256 `35d18a9e627b82c8e1ce15ca1e8c860709192ae286b8d50efb912f3f8ed1e8d9`

Offline verification passed (`~/nord/denniz-iommu-build/results/rc1-verify.txt`): `SHA256SUMS` OK; `check-image.sh` passes (mkbootimg args, LK DTB and recovery DTBO identical to r25 and D2b; ramdisk prefix original r25/r10 bytes); `verify-recovery-image.py` PASS; board DTB equals `ref/chopin-board-d2.dtb` (`a553785b…`) byte-for-byte once in the Image; 1,592 `.ko` files all under the rc1 release directory with rc1 vermagic and `denniz_fastboot_handoff` in `modules.dep`; ramdisk segment entries match D2b modulo the release path and contain no `lib`/`usr`/`usr/lib` entry. Image size 40,357,888 bytes, same as D2b.

### rc1 phone test result (2027-01-02): PASSED

Supervised by the owner, one boot of `recovery-rc1.img` (`77200eee…`, release `7.3.3-denniz-iommu-rc1`, built from branch `denniz-7.3-iommu-rc1` tip `801fc143d4b4`). Raw evidence is in `~/nord/denniz-iommu-build/results/rc1-dmesg.txt` and `rc1-after-use-dmesg.txt`; those files contain MAC addresses, so refer to them by path and do not quote them raw.

- Booted to USB SSH in 33 s.
- Drivers bound: `mtk-iommu` on `1411a000`, `mtk-smi-common` on `1411f000`, larb0 and larb1.
- One DMA IOMMU group holding OVL0, OVL0_2L, RDMA0, WDMA0 and POSTMASK0.
- `MMU_EN` read-back larb0 `0x1825`, larb1 `0x48`, equal to the request.
- Log line: `5 display devices in one IOMMU domain, LK framebuffer identity-mapped`.
- Touch probe PASS (FT3518); Phosh on card1, native 2400 rows, GPU renderer.
- The owner used the phone (screen off/on once) and reports everything OK. After use: 0 `swiotlb` lines, 0 IOMMU faults, 0 Oops, `phoc`/`phosh` not restarted, backlight unit active.
- Notes: SoC peaked at 46.9 °C during use (guard limit 60 °C). The `systemd --user` crash in `strextendv_with_separator` repeated (new core dump `215da28f…`); later root-caused to the display IRQ clobbering userspace SIMD and fixed in the `7.3.3-denniz-simd1` test image (r27 recipe pending; see SIMD-CLOBBER.md). Deferred probe timeout lines for the 5 display engines remain, as in D2b.
- rc1 was phone-tested with its distinct test release string (`7.3.3-denniz-iommu-rc1`); the published r26 package will use `7.3.3-oneplus-denniz` and needs its own supervised install test.

Rollback remains `recovery-r25-r10.img` (`1d7a0a13…`) or `recovery-d2b.img` (`f4ec7137…`), whose module directories are untouched.

Every phone write, reboot and package install below needs the owner's explicit approval for that step. Do not leave a test kernel running unattended.

## Before starting

At the start of the D2 test the phone had been returned to Linux r25/r10 and verified live by USB SSH on 2027-01-02 (`7.3.3-oneplus-denniz`); that install was the rollback target for the D2/D2b/rc1 tests. The current baseline is r26; see AGENTS.md and ROLLBACK.md for current state. Confirm display, touch and Phosh before any separately approved test; the return-to-Linux live verification covered kernel/SSH, not those checks.

Rollback image: `~/nord/denniz-known-good/2027-01-01/recovery-r25-r10.img`, SHA-256 `1d7a0a13808d922a7ad2e9d81ad0eca2c2f5f05e995c00396ddabed55c9cf6f2`. It pairs only with `userdata-r25-r10.img` (the command line pins filesystem UUIDs). The test images below reuse its ramdisk and command line, so they pair with the same `userdata`.

## The two images

Both are built from kernel branch `denniz-7.3-iommu` (local, not pushed) on top of the rc1 tag `denniz-display-rc1` (`349ce217`). Files are in `~/nord/denniz-iommu-build/pkg/` (private).

| Image | Kernel release | Git tag | `recovery` image SHA-256 | Modules tarball SHA-256 |
| --- | --- | --- | --- | --- |
| A | `7.3.3-denniz-iommu-a` | `iommu-stage-a` (`b1fb9d29e253`) | `62606c67b412260239e85175552ba8b61dd3bc6093388005c9390850250e600f` | `214aa5420fcc37c2eb744bdb02287c4b02679571dfb0801d6d92bab29bd0fab1` |
| B | `7.3.3-denniz-iommu-b` | `iommu-stage-b` (`fe50284baaeb`) | `6543d6239a2c3f505c2d0382af59b4b6f07d86d372a4e7721d635abe575ce58e` | `ca70b760c6be2ec3b733af22da0b9ec265508f56b803895d6ce5b9e8d95d115a` |

Paths: `pkg/a/recovery-iommu-a.img`, `pkg/a/modules-7.3.3-denniz-iommu-a.tar.gz`, `pkg/b/recovery-iommu-b.img`, `pkg/b/modules-7.3.3-denniz-iommu-b.tar.gz`. Each directory has a `SHA256SUMS`.

**Image A (describe only).** Mainline `mtk-smi` replaces chopin's downstream SMI driver. New device-tree nodes: the DISP power domain, SMI common at `0x1411f000`, display larbs 0/1 at `0x14118000`/`0x14119000`, and the MM IOMMU at `0x1411a000`. chopin's three SMI nodes on top of OVL2_2L/RDMA0 are gone, and the driverless vendor `m4u` nodes are disabled. The DISP domain is kept always on (a deliberate departure from stock, which gates the SMI clocks with the screen off and restores M4U state from the secure world; this kernel has no such restore). The display blocks become DISP-domain consumers, and no display device is attached to the IOMMU. Each larb logs its requested and read-back `MMU_EN` mask the first time it is configured. Display DMA should stay in bypass exactly as on r25. Expected side effect: display devices no longer wait for the 22 s deferred-probe timeout.

**Image B (attach the display).** Everything in A, plus:

- OVL0, OVL0_2L, RDMA0, WDMA0 and POSTMASK0 are attached to the MM IOMMU.
- LK's framebuffer reservation (`0x78810000` + `0x1df0000`) is identity-mapped for them through `iommu-addresses`.
- `mtk_iommu` now sets up its page table when the domain is allocated, so the core can install that mapping before the first attach.
- The display driver only checks the mapping and logs `LK framebuffer ... identity-mapped`.

- `mtk_iommu` also reserves IOVA [4 KiB, 1 GiB) in region 0 (the vendor driver keeps display IOVAs above 1 GiB for secure camera), checks direct mappings at attach, and never frees the shared page-table domain.
- Mainline `mtk-smi` is the only writer of the larb `MMU_EN` bits; v2's CMDQ port writes are skipped.
- Fail closed: before the first larb resume, mediatek_v2 checks that all five display devices (including its DMA device OVL0_2L) have one translated domain and group, and that LK's framebuffer is identity-mapped. If not, it refuses to bind (logs `display IOMMU setup incomplete, not binding`) and the ports stay in LK's bypass; LK's last picture stays, USB SSH should still work.

Goal: the `swiotlb buffer is full` messages disappear.

The display port IDs, larb numbers and larb assignments in the device tree match both the stock A.20 live tree and the factory F.52 tree.

Shared between both images, checked offline:

- Built from `denniz_defconfig` with one test-only change: `DRM_MSM` is off. Its header generator needs libexpat, which the build sandbox lacks; it is a Qualcomm driver with no use on this phone.
- `verify-recovery-image.py` passes on both images.
- Compared with `recovery-r25-r10.img`, the `mkbootimg` arguments (including the command line), the LK DTB and the recovery DTBO are byte-identical.
- The ramdisk is the original bytes unchanged, plus a root-owned segment `usr/lib/modules/<release>/` with `dm-mod`, `xts`, `uinput` and the module index. The segment has no `lib` entry.
- The kernel's embedded board DTB matches the reviewed device-tree diff. Tools: `~/nord/denniz-iommu-build/tools/` (`pack.sh`, `mkramdisk.sh`, `check-image.sh`, `fdt-resolve.py`).
- Modules: 1,591 from the tree plus `denniz_fastboot_handoff.ko` (built for each kernel). They install next to the r25 modules and do not replace them, because the release string differs.

Run A first. Run B only after A passes.

## Steps for one image (X = a or b)

1. On the host: `cd ~/nord/denniz-iommu-build/pkg/X && sha256sum -c SHA256SUMS`, then `cd ~/nord/denniz-known-good/2027-01-01 && sha256sum -c SHA256SUMS`.
2. On the phone over USB SSH, record the baseline. Save these outputs privately under `~/nord/`:
   - `uname -r` (must be `7.3.3-oneplus-denniz`)
   - `ls /sys/kernel/iommu_groups | wc -l`
   - `dmesg | grep -ciE 'swiotlb'`
3. With approval: copy `modules-7.3.3-denniz-iommu-X.tar.gz` to the phone and unpack it with `sudo tar -xzf … -C /`. Check that `/usr/lib/modules/7.3.3-denniz-iommu-X/` exists and `/usr/lib/modules/7.3.3-oneplus-denniz/` is untouched.
4. With approval: reboot to bootloader fastboot (`sudo systemctl reboot --force --reboot-argument=bootloader`, or Power + Volume Up + Volume Down). Check `fastboot getvar product` is `oplus6893` and `fastboot getvar is-userspace` is `no`.
5. With approval: `fastboot flash recovery ~/nord/denniz-iommu-build/pkg/X/recovery-iommu-X.img`.
6. With separate approval: `fastboot reboot recovery`. Watch the screen: LK logo, then the console or Phosh.
7. If USB SSH returns within about 90 s, collect (below). Touch will be off: the new kernel is a new driver file, so `denniz-touch load` needs a supervised `denniz-touch probe` first, as after the r25 install.
8. Start Phosh if it did not start itself (`denniz-ui start`). The owner uses it for a few minutes: apps, scrolling, brightness, a power-key off/on.
9. Roll back (below) when done, pass or fail.

## What to collect

```sh
uname -r
dmesg | grep -iE 'iommu|m4u|smi|larb|MMU_EN|swiotlb|genpd|power-controller|scpsys|domain|LK framebuffer|deferred probe|mediatek-drm'
cat /sys/kernel/debug/devices_deferred 2>/dev/null
ls /sys/kernel/iommu_groups; for g in /sys/kernel/iommu_groups/*; do echo "$g: $(ls $g/devices)"; done
cat /sys/kernel/debug/pm_genpd/pm_genpd_summary 2>/dev/null | head -40
ls /sys/bus/platform/drivers/mtk-smi-larb /sys/bus/platform/drivers/mtk-smi-common /sys/bus/platform/drivers/mtk-iommu 2>/dev/null
dmesg | grep -E 'card[01]|mediatek-drm|\[drm\]' | head
journalctl -b -u denniz-ui --no-pager | tail -20
cat /sys/class/thermal/thermal_zone*/temp | sort -n | tail -3
```

Record when the DRM card registers: r25 logged `card1` at about 24 s, just after the deferred-probe timeout at 22.5 s.

## Pass criteria

Image A (describe only; no groups or IOMMU interrupts are expected, since nothing is attached):

- Boots to USB SSH on `7.3.3-denniz-iommu-a`, with the picture the same as r25 (display still in bypass).
- Bound: `mtk-smi-common` on `1411f000`, `mtk-smi-larb` on `14118000` and `14119000`, `mtk-iommu` on `1411a000`, and the power controller.
- The DISP domain stays on (always-on); no `failed to power on domain` errors.
- Audio works. The power controller now registers only after the MM clocks resolve, so audio waits for it too; check speaker playback and that no audio or display device is left in `/sys/kernel/debug/devices_deferred`.
- No `deferred probe timeout` lines for the display.
- Phosh, brightness and blank/unblank work as on r25.
- `swiotlb` messages are still expected.

Image B: all of A, plus:

- `mediatek-drm: 5 display devices in one IOMMU domain, LK framebuffer identity-mapped`.
- `mtk-smi-larb ... larb0: MMU_EN requested 0x…, read back 0x…` with read-back equal to requested (non-zero), likewise larb1. Read-back 0 with a non-zero request means the secure world holds the ports: stop and report.
- An IOMMU group exists with the display devices in it.
- `dmesg` shows `LK framebuffer 0x0000000078810000+0x1df0000 identity-mapped`.
- No `not identity-mapped` line and no M4U translation faults.
- Picture continuous from LK through the handover to Phosh.
- No `swiotlb buffer is full` during a few minutes of Phosh use.

## Stop and roll back at once if

- The screen goes black or garbled and stays that way, or the phone resets.
- USB SSH does not return within about 90 s.
- The phone gets hot (SoC above 45 °C), or `dmesg` floods with IOMMU faults.

## Rollback (each step with approval)

Keeps `userdata`; see [ROLLBACK.md](ROLLBACK.md), Case 1.

1. If the phone is hot, unplug USB and stop. Otherwise force it off: hold Power + Volume Up for 10 s.
2. Enter fastboot: Power + Volume Up + Volume Down. Check `product` and `is-userspace` as in step 4.
3. `cd ~/nord/denniz-known-good/2027-01-01 && sha256sum -c SHA256SUMS`
4. `fastboot flash recovery recovery-r25-r10.img`
5. `fastboot reboot recovery`. Pass: USB SSH on `7.3.3-oneplus-denniz`, Phosh and touch as before.
6. Optional, with approval: `sudo rm -r /usr/lib/modules/7.3.3-denniz-iommu-X` once that kernel is no longer needed.

## Known risks

- **DISP domain power-on at probe.** The mainline power-domain driver powers on every domain it registers, including DISP, which LK already switched on. [GUESS] That sequence is harmless on an already-on domain (Chromebooks boot with the display on too), but it is untested here. If it fails, the whole power controller fails to probe and audio goes too.
- **DISP domain power-off.** DISP is `MTK_SCPD_ALWAYS_ON` in this kernel, so genpd never powers it off (a failed or deferred early probe could otherwise queue a power-off that `pd_ignore_unused` does not stop). This departs from stock and costs some idle power.
- **Larb port numbering.** Checked in review against the vendor `mt_iommu_port.h`: the display port IDs and the larb0/1 remaps are correct. On M4U1, larbs 2/3 reuse larb 0/1 IDs; irrelevant while only M4U0 is described.
- **Secure world.** Stock has secure M4U banks and secure camera support. [GUESS] TEE may own some ports or bank registers.
- **Image B handover.** If a port starts translating before the framebuffer mapping exists, the picture breaks. The ordering argument:
  - The core allocates the default domain (now with its page table) and maps the reserved region before it attaches any device.
  - Attach initialises the M4U and sets the larb port mask.
  - A port translates only after its larb is configured, on larb runtime resume. mediatek_v2's CMDQ `iommu_enable` writes are disabled, so mtk-smi is the only writer. The first resume comes from `mtk_crtc_ddp_prepare()`, after the fail-closed check in bind.
  - An already-active larb does not pick up a newly attached port until its next resume. All five devices attach at their own probe, before mediatek_v2 binds, so this does not apply at boot.
- **Shared page-table lifetime.** The first domain allocated becomes the shared page table and is not cleared if freed. This is unchanged upstream behaviour, now reached slightly earlier.
