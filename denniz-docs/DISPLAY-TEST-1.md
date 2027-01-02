# Native display test 1: procedure

Prepared 2026-12-30, offline. Run on the phone the same evening with owner approval for each step; results at the end. Each numbered phone step needs the owner's approval for that exact step. Never leave the phone unattended during the test.

## What is tested

The `7.3.3-denniz-disp` kernel from branch `denniz-7.3-display` (`linux-display` worktree; `denniz_display_defconfig`): `mediatek_v2` takes over LK's running display, and the hands-off AMS643YE05 panel driver adopts the panel without touching power, reset, pins or sending panel commands. `denniz-lkfb` and `simpledrm` are not built. Background: `DISPLAY-PANEL.md`.

## Files (build host, `~/nord/denniz-display-build/pkg/`)

| File | Purpose | SHA-256 |
| --- | --- | --- |
| `recovery-test.img` | Test boot image for `recovery` | `c47d1eaa499bbdb96c9b8a4789cd222f74bb817cdcee6b5ce3372216f0cc2b52` |
| `modules-7.3.3-denniz-disp.tar.gz` | 1,592 test modules (incl. `denniz_fastboot_handoff`) under `usr/lib/modules/7.3.3-denniz-disp/` | `d1bf52135320f391cac8ca4aed047c92f49a09f39864530d8936eb4718fa2baf` |

How `recovery-test.img` was made: the known-good `recovery-boot.img` (`f3cadbc6…`) unpacked; kernel replaced with the test `Image.gz` (embedded DT = the new denniz DTB); ramdisk = the original ramdisk bytes unchanged, zero padding, then a second root-owned cpio segment holding only `usr/lib/modules/7.3.3-denniz-disp/` with `dm-mod`, `xts` and `uinput` (the initramfs modules) and their index. LK DTB, recovery DTBO and every `mkbootimg` argument are byte-identical to the known-good image. `verify-recovery-image.py` passes. Note: the initramfs has `lib -> usr/lib`, so the extra segment must not contain a `lib` entry (the kernel's unpacker would replace the symlink); it doesn't.

USB networking is built into the kernel (gadget, NCM, RNDIS), so SSH does not depend on modules. The known-good kernel's modules in `/usr/lib/modules/7.3.3-oneplus-denniz/` are not touched.

## Steps

1. **Read-only pre-checks (SSH).** `/lib` is a symlink to `usr/lib`; `/usr/lib/modules/7.3.3-denniz-disp` does not exist; at least 200 MB free on `/`; temperatures normal; note `uname -r` and `sha256sum /boot/boot.img` (`f3cadbc6…`).
2. **Install the test modules (phone change).** Copy the tarball to `/tmp`, check its SHA-256 on the phone, then `sudo tar -xzf /tmp/modules-7.3.3-denniz-disp.tar.gz -C /`. Check that only `/usr/lib/modules/7.3.3-denniz-disp` appeared and the `7.3.3-oneplus-denniz` directory is unchanged. Undo: `sudo rm -r /usr/lib/modules/7.3.3-denniz-disp`.
3. **Stop the desktop and go to fastboot (phone change).** `sudo denniz-ui stop`, `sync`, then `sudo systemctl reboot --force --reboot-argument=bootloader`. Expect `fastboot devices`, `product: oplus6893`, `is-userspace: no`. If that path fails, use the buttons (force off with Power + Volume Up for 10 s, then Power + Volume Up + Volume Down).
4. **Flash and boot the test image (phone change).** On the host: `sha256sum -c SHA256SUMS`, `fastboot flash recovery recovery-test.img`, `fastboot reboot recovery`.
5. **Observe (owner watches the screen).** Expected: the last LK picture stays, then the console or a changed picture once v2 takes over. SSH should answer within about 60 s. Read-only checks over SSH: `uname -r` = `7.3.3-denniz-disp`; `dmesg` for `mediatek`, `mtk_drm`, `dsi`, `ams643`, `CHOPIN-DTB`, oops or warnings; `ls /sys/class/drm`; thermal zones and charger state as in earlier tests. Don't start Phosh in this step.
6. **Return to the known-good kernel (phone change),** whatever the result: fastboot as in step 3, `fastboot flash recovery ~/nord/denniz-known-good/2026-12-30/recovery-boot.img`, `fastboot reboot recovery`, then check `uname -r` = `7.3.3-oneplus-denniz`. The test modules can stay installed; they are not used by the known-good kernel.

## Stop rules

- No SSH 3 minutes after step 4: don't wait longer. Force off, fastboot with the buttons, and do step 6.
- Heat, smell or swelling: unplug USB, step away, don't rely on poweroff.
- Any kernel oops, a stuck screen with SSH alive, or display errors: collect `dmesg` once over SSH, then step 6. Don't retry with changes on the phone.
- Black screen alone is not dangerous (command-mode panel; no power or voltage changes in this kernel), but it ends the test: step 6.

## Result, 2026-12-30 (run 1)

All six steps ran. Private logs: `~/nord/denniz-display-build/test1-logs/` (`dmesg.txt`, `interrupts.txt`, `regs-after-takeover.txt`).

- Step 3: the first reboot attempt did nothing, because the backgrounded command died with the SSH session. Run in the foreground, the phone reached fastboot in about 8 s, both from the known-good kernel and from the test kernel (handoff module loaded on both).
- Step 4/5: the test kernel booted and SSH was up in about 20 s. `mediatek_v2` bound all components, the panel driver logged "adopted LK's panel state, hands-off mode", `card1-DSI-1` was `connected`/`enabled` at 1080x2400, and fbcon switched to `mediatekdrmfb`. No oops; temperatures 37–38 °C; charging.
- **Owner saw the console on the top 70 % with no flicker, but it froze.** A line written to `/dev/tty1` never appeared.
- The DSI interrupt count stayed 0. Register diff against LK's state: `DSI_INTEN` still 0, so v2 never enabled DSI interrupts. MUTEX0 MOD0 went from `0x261f7bf7` to `0x261ffff7`; by the MT6885 table that adds RSZ0 and WDMA1, a pipe-1 block. OVL0_2L layer 0 now scans out IOVA `0xf0100000`, v2's own buffer; the first frame showed, so translation works.
- Harmless messages: `failed to attach primary display(DSI intf)` is Xiaomi's `mi_disp`; the `cmdq` stack dumps at 1.5 s are the GCE node's own self-test channel, not the display's.
- The thermal guard (`denniz-guard`) was inactive in the test boot; it seems tied to Phosh, which wasn't started.
- Step 6: known-good image flashed back. `uname -r` is `7.3.3-oneplus-denniz`, `recovery` matches `f3cadbc6…`, and `denniz-lkfb` runs. The test modules stay in `/usr/lib/modules/7.3.3-denniz-disp`.

Conclusion: takeover without touching panel power works, and the panel accepted a frame from v2. Later frames don't complete. Leads for offline debugging: DSI interrupts never enabled; the extra mutex modules; the command-mode trigger loop (GCE `CLIENT_TRIG_LOOP`) not running.

## Run 2 plan (prepared 2026-12-31, offline)

Offline findings after run 1:

- `DSI_INTEN` = 0 is by design: v2's DSI probe writes 0 there (`mtk_dsi.c:8988`), and in command mode it tracks frames through GCE hardware events, not CPU interrupts. Adopting LK's link (`dsi->output_en` set at probe) skips DSI re-init.
- The trigger loop (GCE channel 3, `CLIENT_TRIG_LOOP0`) is started at probe (`mtk_drm_first_enable`). Each turn waits on GCE events. The display event table (`disp_wait_dsi0_te` = `0x93`, `disp_mutex0_eof` = `0x80`, …) is identical to the stock OnePlus tree, so the numbers are right.
- The two extra MUTEX0 bits match RSZ0 (pulled in by the `MTK_DRM_OPT_RPO` helper) and WDMA1 (source not found). The helper options came from chopin's video-mode setup.

Changes (branch `denniz-7.3-display`), after two read-only reviews by GPT-6.3 Astra:

- `23a19525` turns off IDLE_MGR and its sub-options, ESD_CHECK_RECOVERY/SWITCH, RPO and DYN_MIPI_CHANGE in the denniz DT.
- `39fcbf31` adds `.dirty = drm_atomic_helper_dirtyfb` to v2's framebuffer. Without it fbdev-dma draws the console straight into memory and never commits, so a command-mode panel never gets a new frame. **Leading explanation for the run 1 freeze.**
- `a85b28cd` gives `&disp_mutex0` the stock `mediatek,mt6885-disp-mutex` data. Ours was chopin's `mt6873`, under which v2 meant DSC0 + PWM0 (bits 10/15) but switched on RSZ0 + WDMA1 on this hardware. LK's live mask only decodes coherently with MT6885. MMSYS and DSC already use MT6885; the other blocks stay `mt6873` (changing DSI also changes shadow and FIFO behaviour).
- `3fc899f9` (verbose `DDPINFO`) was reverted in `dd04ccbd`: with `.dirty` set and `console=tty0 ignore_loglevel`, every log line would damage fbcon and cause another commit, a self-sustaining storm.

Image: `recovery-run2.img`, SHA-256 `42ea8beba50da50149b6ec3081f1937333cf72ac829c82f5544eace4c95e6cba` (same ramdisk, DTB/DTBO and `mkbootimg` arguments as run 1; verifier passes; reserved memory unchanged). The modules from run 1 are still installed and match, so step 2 is skipped. `recovery-test2.img` and `recovery-test3.img` are superseded.

Steps: as run 1, steps 3–6, with `recovery-run2.img` in step 4. Step 5 tests the console only:

- Owner watches; record `/proc/interrupts` (DSI, mutex, RDMA, GCE lines), then write one line to `/dev/tty1`, wait 5 s, and record `/proc/interrupts` again. The owner says whether the line appeared.
- Read-only, only the blocks read safely before: DSI0 and MUTEX (`MOD0` expected to stay `0x261f7bf7`, since v2 ORs into LK's mask). No GCE register reads (a gated block can hang the bus).
- Watch for a commit storm: the interrupt counts climbing fast with no text written, or rising temperature. If so, go straight to step 6.
- Temperatures by SSH throughout; the thermal guard only runs with Phosh.
- Save `dmesg`.

Phosh is **not** part of run 2: `denniz-lib.sh` only accepts a `simple-framebuffer` card, and `denniz-ui-prepare` tries a simpledrm rebind. It needs its own native-DRM launch path, with thermal supervision, as a separate step.

## Known risks

- v2 re-routes LK's two 540 px pipes into one pipe at its first modeset (`force_no_prim_dual_pipe` kept; chopin ran this way). Possible black or garbled picture.
- v2 core reprograms DSI and the MIPI PHY on takeover; the panel driver doesn't, but v2 itself may. [GUESS] at worst the panel shows its last frame or goes dark until the next LK boot.
- The software reboot-to-fastboot path depends on `denniz_fastboot_handoff` loading on the test kernel; it is built for it, but untested there. The button route always works.

## Result, 2026-12-31 (run 2)

All steps ran with owner approval for each. Private logs: `~/nord/denniz-display-build/run2-logs/`.

- `recovery-run2.img` booted (`7.3.3-denniz-disp`), SSH up in about 20 s, and the panel was adopted hands-off again.
- **The console updates on the native driver.** Text scrolled, and the owner saw all three `DENNIZ RUN2 TEST` lines written to `/dev/tty1`. The mutex, RDMA and GCE interrupt counts kept rising.
- MUTEX0 MOD0 stayed at LK's `0x261f7bf7`, so the MT6885 mutex data fixed the stray RSZ0/WDMA1 bits.
- New problem: `vblank wait timed out on crtc 0` from `drm_fb_helper_damage_work`, 167 times in about 3 minutes. Each console commit waits for a vblank, which in command mode comes from the DSI TE interrupt, and the adoption path leaves `DSI_INTEN` at 0. Each warning damages the console again, so it repeats about once a second. That also caps the update rate.
- The owner saw LK's fastboot messages on top of the console: OVL0 layer 1 still scans out LK's overlay at `0x79206000` (v2 draws on OVL0_2L, now at IOVA `0xf0100000`). `denniz-lkfb` cleared that buffer; v2 doesn't.
- No oops; temperatures 37–39 °C.
- Known-good image restored: `7.3.3-oneplus-denniz`, `recovery` matches `f3cadbc6…`, `denniz-lkfb` running.

Next (run 3): enable the DSI interrupts on the adoption path (TE_RDY for vblank), and disable or clear LK's overlay layer at takeover.

## Run 3 plan (prepared 2026-12-31, offline)

Changes on top of run 2 (branch `denniz-7.3-display`):

- `008e9a60` enables v2's normal DSI interrupt set once (command mode: TE_RDY + buffer underrun + input-unfinished) on the adoption path of `mtk_output_dsi_enable()`. Probe clears `DSI_INTEN`, and adoption skips the full init that would set it. TE_RDY drives the DRM vblank, so this should end the `vblank wait timed out` loop and the 1 Hz update rate. It logs `adopted link: enabling DSI interrupts`.
- `da55462c` clears LK's logo/fastboot overlay buffer (`0x79206000`, 4320 x 2400 bytes, inside the framebuffer reservation) once at panel probe, as `denniz-lkfb` does on every known-good boot, so the still-enabled OVL0 layer 1 is transparent. It's a memory write only, controlled by the module parameter `clear_lk_logo`. Why v2's own `mtk_crtc_all_layer_off()` didn't switch that layer off (OVL0 `SRC_CON` read `0x102` after takeover) is unresolved.

Image: `recovery-run3.img`, SHA-256 `deb876e0418a2fb206a5a579d392e98bd76c45ea3975efd25c5368abf0d1d68e` (same ramdisk, DTB/DTBO and `mkbootimg` arguments; verifier passes; reserved memory unchanged; modules on the phone still match).

Steps: as run 2 (console only). Watch for: no `vblank wait timed out`, the DSI interrupt count rising at about 60/s while frames are being sent (TE), no LK overlay on screen, the `/dev/tty1` test lines appearing, and no underrun messages (`MTK_DRM_OPT_DSI_UNDERRUN_AEE` is on). If underrun or IRQ messages flood the log, go to step 6.

### Run 3 plan, revised after review (GPT-6.3 Astra)

- `0a8cb7e7` narrows `008e9a60`: clear stale TE, frame-done and underrun status, then enable **only** TE_RDY with a masked CPU write. The underrun path can dump registers and keep scheduling recovery every 200 ms with ESD recovery off. Note: the handler reads raw status, so an underrun latched while TE fires is still handled.
- `1b997319` adds the `wmb()` before `memunmap()` in the overlay clear, as in `denniz-lkfb`.
- Likely root cause of the overlay [GUESS, from review]: v2's first-enable config never runs on this boot path (the CRTC state has no mode yet, so `mtk_drm_crtc_first_enable()` returns early), so `mtk_crtc_all_layer_off()` never ran. The normal config then OR-ed the start bit 8 into LK's `0x2`, giving exactly the `0x102` seen. A cleaner fix later: queue `mtk_ddp_comp_layer_off()` for OVL0 layer 1 once on adoption. Run 3 keeps the proven buffer clear.
- Image: `recovery-run3b.img`, SHA-256 `ecf6a78025e4541b8a75e597ea38f0d01081e8e1fd246eacb705f81ed2623a83` (supersedes `recovery-run3.img`; verifier passes; reserved memory unchanged).
- Measure the DSI interrupt count over 5 s **at idle** and **while writing text**. Expected: about 60/s, no `vblank wait timed out`, text appears promptly, no underrun flood, no LK overlay.

## Phosh blanking, observed 2026-12-31 (run 3 kernel)

With Phosh on the native display, idle blanking (`idle-delay`) turned the DRM display off (`dpms Off`, DSI interrupts 0/s), and a short power-key press turned it back on (TE 59/s, frames flowing, no errors). The hands-off panel driver sent nothing either way, so **the panel kept showing its last frame while "off"**: a command-mode panel needs DCS display off. Also seen while Phosh drew: `swiotlb buffer is full (sz: 2097152 bytes)`, 46 times. [GUESS] the display device isn't attached to the IOMMU (the `need larb device` messages), so DMA mapping falls back to the small bounce buffer. Not dangerous; to investigate.

## Run 4 plan (prepared 2026-12-31, offline): display off/on and brightness

- `33a3da4d` (panel driver, `dcs_control`, default on):
  - DCS `0x28` from `unprepare`, which v2 calls after the last frame and before stopping the link, as the vendor driver does.
  - `0x29` from `enable`, only after our own `0x28`, so nothing is sent at boot.
  - Brightness through `.set_backlight_cmdq` (`0x51`, 11 bits, minimum 4, capped at 2047 below HBM) and a backlight device `/sys/class/backlight/ams643ye05-denniz` that calls `mtk_drm_setbacklight()` (v2's frame-safe GCE path).
  - No sleep in/out, reset, GPIO or regulator.
- Image: `recovery-run4.img`, SHA-256 `f158cbc317ca2f26cd0aa3dda59bf5c9000310d07da91ad92182dd34f38feec0` (verifier passes; reserved memory unchanged; modules on the phone still match).

Steps, each with owner approval: stop Phosh, fastboot, flash `recovery-run4.img`, boot; `sudo denniz-touch load` (this driver file already had a good probe); `sudo denniz-ui start`. Tests:

1. Brightness: write 1500, then 300, then 1023 to `/sys/class/backlight/ams643ye05-denniz/brightness`. The owner reports each change.
2. Screen off: leave the phone idle until Phosh blanks; `dmesg` should show `display off (DCS 0x28)` and the owner should see the panel go dark.
3. Screen on: a short power-key press; `dmesg` should show `display on (DCS 0x29)` and the picture should return.

Stop rules as before. If the panel stays dark after 0x29 with SSH alive, collect `dmesg` and use `ROLLBACK.md` Case 1 with `recovery-run3b.img` or the known-good image.

## Result, 2026-12-31 (run 4)

The owner flashed `recovery-run4.img` themselves. The phone booted it (`recovery` matched `f158cbc3…`); reachable over Wi-Fi at `its LAN address` (same host key as USB). The backlight device `ams643ye05-denniz` was present (max 2047). Tests were run on the console, before Phosh:

- **Brightness works.** 1500, 300 and 1023 were written 8 s apart. The owner saw brighter, clearly dimmer, then medium. No errors; TE 59/s.
- **Display off/on works from the second cycle on.** The first `fb0` blank after boot turned the DRM display off (0 interrupts) but the panel core logged `Skipping unprepare of already unprepared panel`: v2 adopted LK's link without calling `drm_panel_prepare()`, so no `0x28` was sent. On the second cycle `display off (DCS 0x28)` / `display on (DCS 0x29)` were sent. **The owner saw the panel go dark and come back cleanly.**
- Fix for the first cycle: `ad0a51b6` sets `drm_panel.prepared/enabled` at probe. Image `recovery-run5.img`, SHA-256 `98af06cbd4794b6ac7c77945d6a1ec85e9c8681a6e1d40227d1934cb3192d9da` (verifier passes; reserved memory unchanged), also copied to the laptop's `~/Downloads/nura-denniz/display-run4/`.

## Result, 2026-12-31 (run 5)

The owner flashed `recovery-run5.img` (`recovery` matched `98af06cb…`).

- **The first display off after boot now darkens the panel.** `display off (DCS 0x28)` without a "Skipping unprepare" warning, then `display on (DCS 0x29)`. The owner confirmed dark, then a clean picture.
- Phosh (r9) with touch: **the brightness slider works** (the owner saw it; the level was 110 afterwards), and **idle blanking darkens the panel**, with a short power-key press to wake.
- **`phoc` crashed (SIGSEGV, core dump) about 7 s after a wake.** Symbolized with `phoc-dbg-0.59.0-r1` (build ID `6d2f36bf…` matches): `handle_drm_event` → `handle_page_flip` → `phoc_output_handle_frame` → `phoc_output_layer_surface_for_each_surface` → `wlr_surface_send_frame_done` → `wl_resource_post_event`. The trace points to a use-after-free of a layer-shell surface's frame callback inside phoc [suspected, not proven]. The page-flip event looked normal and v2 logged no double or stale event, so a kernel cause is unlikely but not excluded. [GUESS] Trigger: with the new backlight device, the brightness restored on wake shows Phosh's brightness OSD, a short-lived layer surface. Several wakes on the run 3 kernel (no backlight device) didn't crash.
- Also seen: `gsd-power` `assertion 'max > min' failed` and a failed keyboard-backlight dim (no keyboard light on this phone).

## Run 6 plan (prepared 2026-12-31, offline): PRIME imports through the IOMMU

Cause of `swiotlb buffer is full (sz: 2097152 bytes)` with Phosh: v2 allocates its own buffers on `private->dma_dev` (the first OVL, which has `iommus` and gets IOVAs such as `0xf0100000`), but imported dma-bufs with `drm_gem_prime_import()`, which maps them for `drm->dev` (`mediatek-drm.7.auto`, no IOMMU). Those mappings bounced through swiotlb, which takes at most 256 KiB per request, so 2 MiB Panfrost segments failed. Its "contiguous IOVA" segment-size setup was also applied to `drm->dev`. v2's own contiguity check in `mtk_gem_prime_import_sg_table()` is compiled out (`IF_ZERO`). [GUESS] The failures were client buffers offered for direct scanout, so phoc fell back to compositing and nothing visible broke.

- `d8b05b8a`: `mtk_gem_prime_import()` imports with `drm_gem_prime_import_dev()` against `private->dma_dev`, as mainline mediatek-drm does, and `private->dma_dev` gets the large segment size.
- Image: `recovery-run6.img`, SHA-256 `4b8fd1bdb9d8fe17d655e6589df65fa0bcc07b772ffa5174996b378797c7481f` (verifier passes; reserved memory unchanged; modules on the phone still match).
- Test: flash and boot it; touch now loads at boot; start Phosh; owner uses it for a few minutes (open apps, scroll). Expected: no `swiotlb` messages, no IOMMU faults (`m4u`/`iommu` errors in `dmesg`), normal picture. Then a power-key off/on.

## Result, 2026-12-31 (run 6)

Flashed from SALAS over USB with owner approval; `recovery` matched `4b8fd1bd…`; touch loaded at boot (enabled earlier). Phosh started; the owner used it for a few minutes (apps, scrolling, power-key off/on): **display OK**, `display off/on (DCS 0x28/0x29)` logged.

- **`swiotlb buffer is full (sz: 2097152 bytes)` still appeared (44 times), now from `14001000.disp_ovl`.** So `d8b05b8a` took effect (imports now target `private->dma_dev`, the OVL0_2L device), but that device bounces too.
- Cause, checked on the phone (r25; display IOMMU works since r26, see [IOMMU.md](IOMMU.md)): **there is no working IOMMU.** The `m4u@…` nodes (`mediatek,iommu_v0`, vendor) have no driver bound (our kernel has mainline `CONFIG_MTK_IOMMU`, which doesn't match that compatible), and there are 0 IOMMU groups. The display runs in M4U bypass with physical addresses, as LK left it. **Correction:** `0xf0100000` in run 1 was a physical address, not an IOVA. In bypass the display reaches only the low 4 GiB, so Panfrost buffers above that are bounced, and 2 MiB segments exceed swiotlb's 256 KiB per-request limit. Those imports fail; [GUESS] phoc composites the affected clients itself, so nothing visible breaks.
- `d8b05b8a` stays (it matches mainline and is right once an IOMMU exists), but on its own it doesn't remove the messages. The real fix is IOMMU (M4U/SMI larb) bring-up for the display: a separate, larger project.
- Firefox's crash reporter triggered at 10:01:29 (no core dump); timing doesn't match the swiotlb messages, so [GUESS] it isn't related. No phoc crash, 37.5 °C.
