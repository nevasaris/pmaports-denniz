# Stock Android capture session

Status 2027-01-02: capture session completed 2027-01-01; phone returned to Linux r25/r10 and later moved to r26, then the SIMD test image (current state: AGENTS.md). Steps 0–4 and the main captures are recorded below; lower-priority items not exercised remain open. Step 5 return to Linux was verified live by USB SSH (`7.3.3-oneplus-denniz`). After the restore, `USABLE_HEIGHT=2400` was set and `denniz-ui` enabled; mobile r11 auto-starts touch. Speaker firmware was not re-verified in that live check. Every phone step needs the owner's separate approval (AGENTS.md).

## Why

Some data only exists while the stock OxygenOS kernel is running: the CPU OPP tables and EEM voltages it actually uses, suspend traces, and live clock, regulator and pin state. The CPU bin is already known offline (`L1_DIRECT` from the TWRP-era `live-fdt.dtb`, see `CPUFREQ-PREFLIGHT.md` and TODO.md), so stock is not needed for that.

Already available offline, no flash needed: vendor firmware, modules, init scripts and mixer paths in the private backup's `super.img`, `vendor_boot.img` and `dtbo.img`.

## What it costs

- **`userdata` is wiped twice**: once for Android, once to return to Linux. The Linux root, SSH key setup and the installed tfa speaker firmware are lost. The owner accepted on 2026-12-31 that there is no new `userdata` backup.
- Return to stock was verified on 2027-01-01 (stock booted and formatted `userdata` by itself); the phone was then returned to Linux r25/r10 (later r26; see [ROLLBACK.md](ROLLBACK.md) for the current rollback chain).
- Android may overwrite `recovery` with stock recovery on first boot. Owner decision 2027-01-01: acceptable, fastboot stays available and the return path flashes `recovery` again.
- The stock recovery image is not in the backup. The saved `recovery.img` is TWRP 3.7.0_11-0, which booted on this phone on 2026-12-31. Owner decision 2027-01-01: put TWRP in `recovery` for the stock session, so Android has a working wipe path.

## Facts this plan relies on

- The phone was on **OxygenOS 11 A.20** when the backup was taken (archive `docs/FIRST-BOOT.md`).
- The private backup `~/Projects/oneplusnord2-5g/backup-from-twrp/` holds 61 verified partition images from that build, all except `userdata`.
- Project docs record writes to `recovery`, `userdata` and `boot` only. During the capture session `boot` held the Magisk-patched stock image; Linux boots from `recovery`. Check [AGENTS.md](../../AGENTS.md) for current state.
- If `super`, `vbmeta*`, `dtbo`, `vendor_boot` and the firmware partitions are still the stock images, restoring stock means writing **only `boot`** plus wiping `userdata`/`metadata`. Step 1 checks this.

## Step 0: offline preparation

1. Done 2027-01-01 (owner chose a fresh build): `~/nord/denniz-known-good/2027-01-01/` holds `userdata-r25-r10.img` (`5f92f74f…`) and `recovery-r25-r10.img` (`1d7a0a13…`). Installed packages: kernel r25, mobile r10, device 0.5-r0, Wi-Fi firmware 1-r1, Mesa `999926.3.3-r0`. The kernel is byte-identical to rc1 `vmlinuz-r25`. The recovery verifier passes. Header, DTB and DTBO match `recovery-r25.img`; only the initramfs and the command line differ. **They are a pair:** the command line pins the filesystem UUIDs, so `recovery-r25.img` cannot boot this root.
2. Check `sha256sum --check SHA256SUMS` in the backup directory.
3. Done 2027-01-01: `~/nord/magisk-v31.1/Magisk-v31.1.apk` from the official `topjohnwu/Magisk` v31.1 release; SHA-256 `89cefac0a318afa39fb3880c45c87b036c05bc1ebf02a7a715b7f8d7c26ac6e7` matches the release digest.

## Step 1: read-only partition check (from Linux r25)

```sh
PHONE=user@host sh denniz-docs/check-partitions.sh ~/Projects/oneplusnord2-5g/backup-from-twrp
```

This reads each partition over USB SSH with `sudo sha256sum` and prints `SAME`, `DIFF` or `MISSING`. It prints no hashes. Reading `super` (11 GB) takes several minutes. Expected: `DIFF` on `boot`, `recovery` and some `volatile` partitions, and `SAME` on every `firmware` partition. **Stop if any `firmware` partition is `DIFF` or `MISSING`.**

Result 2027-01-01: **PASS.** All 31 `firmware` partitions are `SAME`, including `super`, `vbmeta*`, `dtbo`, `vendor_boot`, `lk*`, `tee*`, `mcupm*`, `sspm*` and `spmfw`. `DIFF` appeared on volatile partitions only: `boot`, `boot_para`, `cache`, `expdb`, `metadata`, `nvcfg`, `nvdata`, `persist`, `protect1/2`, `oplusreserve1/2`. `recovery` showed `MISSING` because udev on r25 makes no `by-partlabel/recovery` link (`sdc1`, `PARTNAME=recovery`). The root image's own GPT names its partitions `primary`, which also shows up under `by-partlabel`. Its content was verified on 2026-12-31. Restoring stock therefore needs only `boot` plus the wipe.

## Step 2: flash stock `boot` and wipe (each line needs approval)

In bootloader fastboot, first check: `fastboot getvar product` → `oplus6893`, `fastboot getvar unlocked` → `yes`.

```sh
fastboot flash boot ~/Projects/oneplusnord2-5g/backup-from-twrp/boot.img
fastboot flash recovery ~/Projects/oneplusnord2-5g/backup-from-twrp/recovery.img
fastboot erase metadata
fastboot erase userdata
fastboot reboot
```

[ASSUMPTION] Stock `fs_mgr` formats the erased `userdata` and `metadata` on first boot. If Android instead asks for a wipe, it reboots into TWRP: use Wipe → Format Data, then reboot to System. Fastboot (Power + Volume Up + Volume Down) stays available in every case; Step 5 returns to Linux from there.

The earlier TWRP → System loop (TODO.md, 2026-12-31) happened with the broken candidate in `boot`; with stock `boot` restored that cause is gone.

Pass: Android setup screen. Skip accounts and Wi-Fi. Enable USB debugging.

Result 2027-01-01, each line with owner approval: the handoff reboot (`systemctl reboot --force --reboot-argument=bootloader`) reached bootloader fastboot in 8 s; `product` `oplus6893`, `unlocked` `yes`, `is-userspace` `no`. Stock `boot` (hash checked) and TWRP `recovery` (hash checked) flashed `OKAY`. `erase metadata` and `erase userdata` returned `OKAY`; fastboot noted the f2fs partition type. After `fastboot reboot`, **stock booted and formatted `userdata` by itself**. TWRP was not needed. USB `adb` is authorized. Build `DN2103_11_A.20`, Android 11, kernel `4.14.186+`, verified boot state `orange`, `/data` f2fs with `inlinecrypt` (107 GB).

## Step 3: root

1. `adb install` the Magisk APK. Push the backup `boot.img`, patch it in the app, pull the patched image and record its SHA-256.
2. With approval: `fastboot flash boot magisk_patched.img`, then `fastboot reboot`.
3. [ASSUMPTION] An unlocked LK boots a hash-mismatched but well-formed AVB image. If it loops, flash the backup `boot.img` again. That restores Step 2.

Result 2027-01-01, with owner approval: Magisk v31.1 patched the backup `boot.img` on the phone into `~/nord/magisk-patched/magisk_patched-31100_ugyEc.img` (`19472c2c…`). `avbtool info_image` parses its relocated footer; the hash descriptor still describes the stock image. Flashed `OKAY` from bootloader fastboot. **LK booted it** (hash mismatch accepted when unlocked); `adb` returned in 24 s. `magisk -v` reports `31.1:MAGISK:R`. Once the owner granted Shell in Magisk, `su -c id` returned `uid=0(root)`, context `u:r:magisk:s0`.

## Step 4: capture

```sh
adb push denniz-docs/stock-capture.sh /data/local/tmp/
adb shell su -c 'sh /data/local/tmp/stock-capture.sh base'
```

Suspend phase: unplug USB, press power to blank, wait 3 minutes, wake, plug in again, then run:

```sh
adb shell su -c 'sh /data/local/tmp/stock-capture.sh after-suspend'
adb pull /data/local/tmp/capture ~/nord/stock-capture/
```

The capture contains device-specific data (the full device tree with atags, boot arguments, calibration values). Keep it in `~/nord/` only. Record only derived summaries in these docs.

Base capture 2027-01-01, with owner approval: 932 files (6.1 MB), kept private in `~/nord/stock-capture/`. Root-owned output must be pulled through `adb exec-out "su -c 'tar -cf - -C /data/local/tmp capture'"`; a plain `adb pull` skips it. Derived findings only:

- **CPU level 1 independently confirmed.** The live OPP frequencies in `/proc/cpufreq/MT_CPU_DVFS_{LL,L,B,CCI}/cpufreq_oppidx` match the driver's `mt6893_pvt_lv1` table at all 64 points. Top OPPs: LL 2000, L 2600, B 3000, CCI 1700 MHz.
- **EEM is active on stock.** At every OPP the live voltages are below the level-1 defaults (PMIC code × 6.25 mV), by 87 to 193 mV. The highest live voltage is on B OPP0. The per-OPP values are chip calibration and stay private. The driver's plausibility limit (at most 250 mV below the default) covers this range.
- **No debugfs on stock.** `CONFIG_DEBUG_FS` is off and `/sys/kernel/debug` is absent, so `clk_summary`, `regulator_summary`, the pinctrl/GPIO dumps and the SPM debugfs were not captured. Correction (later the same day): `/sys/class/regulator` **does exist** on stock (59 regulators with enable state); its `microvolts` files are empty, but the MT6359 PMIC sysfs gives the voltages (see "Later captures" below). `/proc/clkdbg` was read later too. The stock live FDT, `/proc/iomem`, the kernel config, `/proc/interrupts`, `dmesg` and the thermal and power-supply sysfs were captured.
- **Suspend state:** `/sys/power/state` is `freeze mem`; `mem_sleep` is `[s2idle] deep`. The stock kernel logs SPM wake reasons in `dmesg` (e.g. `[SPM] MCUSYSOFF wake up by R12_SC_SCP2SPM_WAKEUP_B`).

- **Suspend attempt 1 (2027-01-01): no system suspend.** USB was unplugged and the screen off for about 3 minutes. `suspend_stats/success` stayed 0 and `dumpsys power` showed `mHoldingWakeLockSuspendBlocker=true`: a first-boot OnePlus job (`net.oplus.odm/.insight.MDMJobService`) had held a partial wake lock for almost 6 minutes. The kernel stayed in SPM cluster idle (`MCUSYSOFF`) and woke about every 6 s, mostly on `R12_SYS_TIMER_EVENT_B`, and also on CIRQ, CONN2AP, EINT and SCP2SPM. The SPM `suspend_ctrl` settings (`pcm_flags`, `wake_src`) were captured. Reading `/sys/power/wakeup_count` blocked for about 3 s, which is harmless.

- **Suspend attempt 2 (2027-01-01, USB plugged in, screen in Doze): real suspends captured.** Once the job's wake lock was released, `dumpsys power` showed only the Doze lock. `suspend_stats` read `success=2 fail=1`; the failure was `last_failed_step=freeze`, errno `-16`, and `dmesg` shows `Wakeup pending, aborting suspend`. **Stock uses `s2idle` (`PM: suspend entry (s2idle)`, no `deep` entries), and it runs through the MTK SPM suspend path:** `[SPM] PM: suspend entry`, `suspend wake up by ...`, `Suspended for N seconds`. Both completed sleeps lasted 1–2 s and ended on `R12_SC_SCP2SPM_WAKEUP_B` (the SCP sensor hub). The full device suspend and resume order is in the private `suspend-2/dmesg.txt`. Longer sleeps with USB unplugged were not captured.

- **Display (2027-01-01, read-only):** stock has no `/dev/mem` (`CONFIG_DEVMEM` off), so raw register reads need a custom module; not done. `/proc/mtkfb` (12,378 lines, private `base/mtkfb.txt`) shows the stock panel as `oplus20615_samsung_ams643ye05_1080p_dsi_cmd`, 1080x2400, 60 FPS, command mode. Stock turns on these DRM options: `PRIM_DUAL_PIPE`, `IDLE_MGR`, `ESD_CHECK_RECOVERY`, `RPO`, `DYN_MIPI_CHANGE`, `LFR`, `HBM`, `USE_PQ`, `HRT`, and `USE_CMDQ` and `USE_M4U`. Several of these are off in our build. The stock live device tree puts the pipe-1 blocks at the **same addresses as `mt6893.dtsi`**: OVL1 `0x14100000`, OVL1_2L `0x14101000`, OVL3_2L `0x14102000`, RDMA1 `0x14103000`, RDMA5 `0x14105000`, POSTMASK1 `0x1410d000`, MERGE1 `0x14115000`, MUTEX `0x14117000`, DSC_WRAP `0x14124000`. This resolves the open question in `DISPLAY-PANEL.md` about where the pipe-1 OVLs sit.
- **Audio mixer (2027-01-01):** stock has no `tinymix`. A static `tinymix` was built offline: tinyalsa v2.0.0 tag tarball `573ae0b2…`, musl and linux-headers from the pmbootstrap aarch64 cache, the Alpine cross gcc in the sudo-free sandbox. Binary `~/nord/stock-tools/tinymix-2.0.0-aarch64-static` (`68afb7a5…`). It ran read-only (`tinymix -D 0 contents`) on card 0 `mt6885-mt6359`, which has 528 controls. Private dumps are in `~/nord/stock-capture/mixer/`. Changes from idle:
  - **Speaker** (output `AUDIO_DEVICE_OUT_SPEAKER`): `I2S3_CH1/CH2 DL4_CH1/CH2` on; `I2S3_HD_Mux` and `I2S0_HD_Mux` set to `Low_Jitter`; `UL4_TINYCONN_CH1/CH2_MUX` set to `I2S0_CH1/CH2` ([GUESS] amplifier feedback or echo reference); DSP playback, deep-buffer and music runtime switches on.
  - **Microphone** (voice recorder): `Mic_Type_Mux_0` and `_2` = `DCC`; `PGA_L_Mux` = `AIN0`, `PGA_R_Mux` = `AIN2`; `Audio_PGA1/2_Setting` = `12Db`, `PGAL/PGAR Volume` 2; `ADC_L/R_Mux` = Left/Right Preamplifier; `MISO0_MUX` = `UL1_CH2` and `MISO1_MUX` = `UL1_CH1` (swapped); `UL1_CH1/CH2 ADDA_UL_CH1/CH2` on; `DMIC0_MUX` = `DMIC_DATA1_L_1`, `DMIC1_MUX` = `DMIC_DATA0`; DSP capture switches on.
  - **Headset:** the owner's USB-C headset appeared as `AUDIO_DEVICE_OUT_USB_HEADSET`, with its own DAC, so the phone codec was not used. This dump was taken over wireless adb (paired at the owner's request). Its only new control is `TFA_HAPTIC_RING_SYNC` `On`; the mic settings had stayed from the recording.
- The `audio_param` and policy XML files are in `/vendor/etc` (also offline in `super.img`).

### Later captures (2027-01-01, evening)

All read-only except selecting `/proc/clkdbg` dump commands, pressing wake/sleep, and temporarily selecting `deep` in `/sys/power/mem_sleep` (restored to `s2idle` afterwards). Raw data stays private in `~/nord/stock-portcap-*`, `~/nord/stock-volt-*` and `~/nord/clkdbg-*`. Summaries only:

- **Suspend, USB unplugged:** default `s2idle` completed a **176.7 s** sleep, ended by `R12_EINT_EVENT_B` (consistent with the power key). With `deep` selected, five cycles completed (longest **237 s**) and two aborted on a pending `mt635x-auxadc` wakeup. A repeat `deep` run logged the full device suspend/resume order: GPU, Wi-Fi, touch, battery, camera ISP blocks, DRM, CMDQ, thermal, BTIF, PPM, then late and noirq suspend with `mtu3` last. In `deep`, all secondary CPUs go offline and are booted again on resume. Both modes work on stock; Nura should target `s2idle` first.
- **`/proc/clkdbg`:** empty until a command is written (`echo dump_state > /proc/clkdbg`); `dump_state` lists 488 clocks with state, rate and parent. Screen off vs. on: `disp_sel` (249.6 MHz, `univpll_d5_d2`), `mdp_sel` (273 MHz, `mainpll_d4_d2`), the GCE clocks and `MM_SMI_COMMON`/`GALS`/`INFRA`/`IOMMU` are enabled only with the screen on, so stock gates the display SMI path. The individual `MM_DISP_*` gates stay `disabled` in the clock framework even with the screen on. `pwr_status` reports every power domain off even with the screen on, so it is unusable.
- **Power rails:** the MT6359 PMIC sysfs (`.../mt6359-pmic/mt-pmic/*_voltage`, `*_status`) gives every buck and LDO. The MT6359's own `vproc1/2` and `vcore` bucks are off; the CPU rails are the MT6315 bucks (`6_vbuck1`, `7_vbuck3`), whose voltages change between snapshots. This matches the r25 CPUFreq device tree. Display supply `VMC` (3.0 V) turns on with the screen.
- **GPU and vcore DVFS:** `/proc/gpufreq/gpufreq_opp_dump` has 41 OPPs up to 886 MHz (segment 2), and `helio-dvfsrc/dvfsrc_opp_table` has 24 vcore/DRAM OPPs up to 4266 MHz DRAM. Per-OPP voltages stay private.
- **IOMMU:** `/proc/mtk_iommu` returns an I/O error. In the official F.52 source this node and its debugfs twin have no read function and an empty command handler, so debugfs would not help either. The vendor driver logs ports only on failure. Live per-port state needs larb/M4U register reads, possible only from Linux.
- **Cameras:** `/proc/driver/camera_info` lists the sensors found at boot: IMX766 (CAM0), IMX615 (CAM1), IMX355 (CAM2) and GC02M1B mono (CAM4), all MIPI with a 24 MHz MCLK. Stock streams CAM0 and CAM2 together (multicam). The kernel and logcat buffers rotated before the power-on lines could be saved; the supplies, GPIOs and power sequences are in the factory F.52 device tree and `OplusImgsensor` source instead.
- **Modem:** MD1 only (`md_en E-D-D-D-D`), CCCI boot stage `md1:4`, baseband `M_V3_P10`. With a SIM, LTE registered and data passed traffic on `ccmni1`. No radio identifiers were recorded.
- **USB-C roles:** stock uses MediaTek's TCPC driver (`/sys/class/tcpc/type_c_port0`) and Android `dual_role_usb`; there is no mainline `typec` or `usb_role` class and no OTG setting in the Settings app. Plugged into a PC the port is `ufp`, `device`, `sink` (default role `SNK Only`, no PD contract). With a USB-C OTG adapter (`Attached.SRC`), the phone switches itself to `dfp`, `host`, **`source`**, turns 5 V on (`source vbus = 5000mv`), starts `xhci-mtk-phone` and enumerates a USB 2.0 hub and a HID mouse behind it. No PD contract was negotiated (the port is a USB-C source that [GUESS] looks like a charger port to the partner). Replugging the PC cable returns it to `sink` automatically. Stock therefore supplies VBUS in host mode; Nura's current sink-only setup departs from that, and sourcing VBUS is a charger-side change that needs separate approval.

### Android 13 F.52 reference build (offline)

The official OnePlus source for `DN2103_11_F.52` (kernel `634e3bd8`, companion `android_vendor_mediatek_kernel_modules_mt6893` `c6cfab8b`) builds with AOSP Clang `r433403b`, both unmodified and with `CONFIG_DEBUG_FS=y` (artifacts in `~/nord/stock-a13-debugfs.*`). The missing Android-generated `cust.dtsi` files were generated with a public MediaTek `DrvGen` from OnePlus's own `.dws` inputs. The resulting base DTB and both project-20827 overlays are **byte-identical** to the factory F.52 `boot.img` and `dtbo.img` (`~/nord/stock-a13-dct.*`, `~/nord/f52-factory-*`). The A.20 public source cannot build the A.20 config (missing `imx471_mipi_raw`).

Decision: do not upgrade the phone to F.52 for debugfs. The upgrade replaces `preloader` and `lk`, and the other public Nord 2 port reports fastboot only on OxygenOS 11. The F.52 kernel also enforces module signatures, so factory vendor modules would likely be rejected by a local build. Use the F.52 source and device trees offline as references.

## Step 5: return to Linux (each line needs approval)

Option A from Step 0:

```sh
cd ~/nord/denniz-known-good/2027-01-01 && sha256sum -c SHA256SUMS
fastboot -S 120M flash userdata userdata-r25-r10.img
fastboot flash recovery recovery-r25-r10.img
fastboot reboot recovery
```

Leave `boot` untouched (stock/Magisk); Linux boots from `recovery`. Then over USB SSH: reinstall `firmware-oneplus-denniz-tfa-private-1-r0.apk`, set `USABLE_HEIGHT=2400` in `/etc/denniz/mobile.conf` (the image has 1680), and run `denniz-ui enable`. Pass: USB SSH returns on `7.3.3-oneplus-denniz`, Phosh starts with touch over the full screen, and the speakers play.

Done 2027-01-02: r25/r10 returned and live USB SSH verified `7.3.3-oneplus-denniz`; the pinned r25/r10 images and hashes were checked. Follow-up: `USABLE_HEIGHT=2400` and `denniz-ui` are set and touch auto-starts with mobile r11; speaker firmware was not re-verified.

At the restore (found 2027-01-02): the restored r25/r10 `userdata` had `USABLE_HEIGHT=1680` (set to 2400; backup `/etc/denniz/mobile.conf.bak-1680`), `denniz-ui` and `denniz-touch` were not enabled, and there was no saved Wi-Fi. Since then `USABLE_HEIGHT=2400`, `denniz-ui` and touch (mobile r11) are set; speaker firmware and a saved Wi-Fi profile were not re-verified. The stock capture session is over; the phone is back on Linux.

## Open questions

- Does OxygenOS 11 replace TWRP in `recovery` on boot? Harmless either way. A raw string scan of `super.img` (2027-01-01) found `install-recovery.sh` and 7 lines with `recovery-from-boot.p` or `flash_recovery`, so it probably does. Not confirmed from the filesystem.
- [GUESS] If that patch exists, stock recovery could be rebuilt offline from `boot.img` plus `recovery-from-boot.p`. That would give Android a working wipe path in Step 2. Next offline check: mount the `vendor`/`system` logical partitions from `super.img` read-only and read the script.
