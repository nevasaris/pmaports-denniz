# Nord 2 display panel: what it is and what a native driver needs

Findings from 2026-12-30. Offline research only: nothing was run on the phone. This is step 1 of section 4 in `TODO.md`.

## Summary

- The panel is a **Samsung AMS643YE05**: a 1080 x 2400 AMOLED driven over **MIPI DSI in command mode**, with **DSC** compression. A second variant, **AMS643YE01**, uses the same pins and supplies. LK reports YE05 on this phone.
- OnePlus publishes the Android driver for both variants, and the init sequence, timings and DSC settings are identical in its Android 11 and Android 13 kernels.
- Our kernel has no driver for this panel. Today Linux keeps LK's display running (`denniz-lkfb`), and the CPU pushes a frame to the panel **2 times per second** by default.
- Panel power comes partly from a **FAN53870** power chip on I2C8 (`0x35`). That chip also powers the cameras and has no driver in our kernel. Changing its voltages needs the owner's approval first (AGENTS.md hard rule).

## Sources

| Source | What it gave | Trust |
| --- | --- | --- |
| Saved stock `dtbo` partition (private backup, `backup-from-twrp/dtbo.img`) | Panel names, GPIOs and supply in 8 of 9 board entries | Stock Android data from this phone |
| Saved live device tree from TWRP (`live-fdt.dtb`) | `atag,videolfb` from LK naming `oplus20615_samsung_ams643ye05_1080p_dsi_cmd`; DSI controller node | LK data is reliable; the rest includes TWRP's overlay (its MT6360 supply mapping is wrong for this phone) |
| [OnePlus kernel, `oneplus/mt6893_t_13_nord_2_5g`, commit `634e3bd8`](https://github.com/OnePlusOSS/android_kernel_oneplus_mt6893/blob/634e3bd86b7e384235b34ff5fbd3b5b97a7dad7a/drivers/gpu/drm/panel/oplus20615_samsung_ams643ye05_1080p_dsi_cmd.c) | Driver: power order, init commands, modes, DSC, brightness | Vendor GPL source; same as the `oneplus/MT6893_R_11.0` branch in all parts listed below |
| `linux/drivers/soc/mediatek/denniz-lkfb.c` (our kernel) | How the display works today | Our code, phone-tested |

Backups stay private and out of Git. The values below are hardware facts and vendor GPL code, not blobs.

## Panel facts

| Item | Value |
| --- | --- |
| Model | Samsung AMS643YE05 (alternative: AMS643YE01) |
| Vendor compatible | `oplus20615_samsung_ams643ye05_1080p_dsi_cmd` |
| Link | DSI0 (`0x1400e000`), 4 lanes, RGB888, command mode (`LPM`, `EOT_PACKET`, non-continuous clock), data rate 600 Mbit/s per lane |
| Modes | 1080 x 2400, labelled 60 Hz (clock 163530 kHz) and 90 Hz (clock 251505 kHz). Both: h 1080+40+10+20, v 2400+20+2+8. The "60 Hz" numbers work out to about 58.5 Hz; in command mode the real rate follows TE, so measure it |
| DSC | Version 1.1, single port, 8 bpc, 8 bpp (`bit_per_pixel = 128` in 1/16 units), slice 540 x 30, RCT on, block prediction on. Full parameters in the vendor `ext_params.dsc_params`; the panel gets the matching PPS with DCS `0x9E` |
| Tearing effect | Enabled with DCS `0x35 0x00`; TE pin muxed on GPIO 41 (pinctrl `lcm_dsi_te`) |
| Brightness | DCS `0x51`, 2 bytes, normal range 1–2047 (minimum 4); values above 2047 are high-brightness mode. DCS `0x53 0x20` enables dimming |

## Power and pins

| Signal | Value | Notes |
| --- | --- | --- |
| Reset | GPIO 42, active low pulse | Vendor: high, 10 ms, low, 2 ms, high, 10 ms |
| `pm-enable` | GPIO 41 | Listed in DT, not used by the driver code. Same pin as the TE mux; check before using |
| Bias | GPIO 29 | Driver sets it high once in probe; power-off leaves it on ("not reset fan53870, which influences camera") |
| `VMC` | MT6359 LDO, 3.0 V | Probably the panel's analog supply |
| FAN53870 LDO 5 | 1.504 V | LDO 1 instead on PCB version 3. Probably the panel core supply. I2C8 address `0x35`; no driver in our kernel |

Vendor power-on order: `VMC` on, 5 ms, FAN53870 LDO to 1.504 V, reset pulse. Then the init sequence. Power-off: display off (`0x28`), 10 ms, sleep in (`0x10`), 120 ms, reset low, 10 ms, FAN53870 LDO off, 5 ms, `VMC` off, 110 ms.

## Init sequence (vendor `lcm_panel_init`)

In order: DSC PPS (`0x9E` + 128 bytes), `0xC2 0x14`, `0x9D 0x01` (DSC on), sleep out `0x11`, 10 ms, Samsung level-2 unlock `0xF0 0x5A 0x5A` with a power setting (`0xB0 0x01 0x63`, `0x63 0x13`), lock `0xF0 0xA5 0xA5`, 85 ms, colour gamut ("seed", DCI-P3 by default), 20 ms, TE on `0x35 0x00`, column/page address `0x2A 0 0 0x04 0x37` / `0x2B 0 0 0x09 0x5F`, frequency settings (`0xF2`, `0x60`, `0xF7`), dimming `0x53 0x20`, ACL off `0x55 0x00`, display on `0x29`. Exact bytes are in the vendor file.

## How the display works today

LK sets up the whole pipeline: two 540 px pipes, merge, DSC, DSI0, panel. Linux leaves clocks and power domains on and draws into LK's framebuffer at `0x78810000` through `simpledrm`. Because the panel is in command mode, it only shows a new frame when one is pushed, so `denniz-lkfb` triggers a frame from the CPU (default 2 Hz). There is no brightness control, no screen off and no suspend support.

## What the kernel has

- `drivers/gpu/drm/mediatek/mediatek_v2`: a vendor-style MediaTek display driver from the upstream chopin work (includes Xiaomi `mi_disp`). **Disabled** (`CONFIG_DRM_MEDIATEK` and `CONFIG_DRM_MEDIATEK_V2` not set).
- `mt6893.dtsi` describes the display blocks, DSI, DSC and MIPI TX with vendor compatibles (`mediatek,mt6873-*`, `mediatek,mt6885-*`).
- `mt6893-oneplus-denniz.dts` has three panel nodes under `&dsi0`, all Xiaomi leftovers (`k10a_*`, `l16_36_02_0b_dsc_vdo`). They need replacing.
- No FAN53870 driver and no AMS643YE05 panel driver.

## Review and decisions (2026-12-30)

Independent read-only review by GPT-6.3 Astra; the four main claims below were checked against our tree.

**Driver path: `mediatek_v2` first, mainline later.** The upstream chopin board really ran it natively: `chopin_defconfig:988-994` enables `DRM_MEDIATEK_V2` and the K10A panel, and commits `df67734c9937` (scanout buffer cleared before first scanout) and `6d763b8e3473` (skip disable commit on shutdown) come from that work. V2 already has dual-pipe routing, DSC and command-mode TE triggering. The mainline-style MT6893 route lacks merge and DSC, and its DSC code hardcodes 540 x 20 slices instead of 540 x 30. Plan: a small Nord 2 panel driver for v2, 60 Hz only at first.

**Blockers before any native test:**

1. **Leftover Xiaomi `atag,videolfb`** in `mt6893-oneplus-denniz.dts:213` names the K10A panel and an old framebuffer address, not the reserved `0x78810000` region (`:518-521`). V2 reads this tag, maps that memory and can free its pages. Replace or remove it and keep the existing reservation. Memory-map change: needs owner approval.
2. `mt6893.dtsi:4555` has `force_no_prim_dual_pipe`, but LK runs two 540 px pipes. `&dsi0` is `disabled` in the board file (`:3505`). Reconcile both.
3. TE: GPIO 41 can be DSI_TE, but the inherited TE interrupt points at GPIO 8. Verify the routing. Never drive GPIO 41 as an output (`pm-enable` in the vendor DT uses the same pin).
4. Don't copy the vendor probe: it sets the bias GPIO and FAN53870 voltage before the panel is marked prepared (vendor file lines 1901-1925).
5. `denniz-lkfb` and the native driver must never run at the same time; `denniz-lkfb` keeps scheduling work and touches FIFO and logo state even with refresh stopped.

**First phone test, when the blockers are done:** a supervised read-only register snapshot of both pipes, DSC, DSI, mutex, clocks and address translation, and confirm TE and frame-done. Then take over with: panel power, reset, bias and PHY left as LK set them; automatic ESD recovery, idle transitions and panel re-init turned off; bounded waits; one controlled frame before continuous refresh. Use a separate known-good fallback image. A kernel hang cannot be fixed over SSH, so the rollback path must be settled first.

**Damaged panel:** keep scanout and DSC at the full 1080 x 2400. Black out the bottom 720 rows and limit the desktop and touch together. Don't invent a 1680-row mode.

## Register snapshot (phone, read-only, 2026-12-30)

Raw values: `display-regs-2026-12-30.txt`, read with `regread.py` (read-only `mmap` of `/dev/mem`, aligned 32-bit reads). The phone stayed responsive. Only blocks in LK's active pipeline with addresses known from `mt6893.dtsi` or `denniz-lkfb.c` were read; the pipe-1 OVL addresses were skipped because they are only guessed.

| Block | Finding |
| --- | --- |
| MUTEX0 routing | MOD0 `0x261f7bf7`: OVL0, OVL0_2L, RDMA0, COLOR0, CCORR0, AAL0, GAMMA0, DITHER0, POSTMASK0 and the same for pipe 1, DSC0, DSI0, PWM0. Not routed: WDMA, RSZ, MERGE0/1 (MOD0), DSC1, DSI1, DP. MOD1 `0x3`: meaning on MT6893 unclear [GUESS: merge or DSC wrapper] |
| OVL0_2L | Layer 0 scans out `0x78810000` (our framebuffer), 540 x 2400 |
| OVL0 | Layer 1 scans out `0x79206000` (LK logo overlay) |
| Addresses | OVL uses physical addresses, so the IOMMU is bypassed or identity-mapped for this path [GUESS which] |
| RDMA0/1 | 540 x 2400 each |
| DSC | Enabled; picture 1080 x 2400, slice 540 x 30, 80 slices per frame: matches the vendor `dsc_params` |
| DSI0 | Command mode (`MODE_CTRL` 0), 4 lanes, non-continuous clock, 2400 lines, line width 360 (1080 compressed 3:1). `EXT_TE_EN` set, rising edge. `INTSTA` showed `CMD_DONE`, `TE_RDY` and `FRAME_DONE` |
| TE pin | GPIO 41 in mode 1 = `DSI_TE` (hardware input to DSI). GPIO 8 is a plain GPIO input; the GPIO 8 TE interrupt in our DT is a Xiaomi leftover |

## Open questions

1. FAN53870: minimal regulator driver, or leave LK's setting on and never switch it? First tests leave it untouched.
2. Pipe-1 OVL base addresses (needed before v2 touches pipe 1) and the meaning of MUTEX MOD1 bits 0–1 on MT6893.
3. V2 maintenance debt (for example SMI stubs): what must be cleaned up before it can stay enabled?
