# MT6893 CPUFreq preflight

Status 2027-01-02: historical preflight for r25, kept as background. CPU level 1 is now settled (`L1_DIRECT` from the TWRP-era `live-fdt.dtb`; stock live OPP frequencies match `mt6893_pvt_lv1` at all 64 points, EEM active on stock). Current driver work is on local branch `denniz-cpufreq-fix` (worktree `linux-cpufreq`, 18 commits on `denniz-iommu-rc1`, not pushed); the driver is still default-off and no phone activation test has run. Vendor cross-check: `~/denniz-review-2027-01-02-kn6v9q7i/04-cpufreq-vendor/report.md`. See `TODO.md` and AGENTS.md for current status and next steps.

## Baseline

Nura r25 (`denniz-display-rc1`, `349ce217`) has no CPUFreq policies on the phone. The MCUPM CPUFreq platform device exists but is unbound: `CONFIG_ARM_MT6893_MCUPM_CPUFREQ` is off. Its Kconfig prerequisites, `ARCH_MEDIATEK` and `REGULATOR`, are on. The source DT names the register windows and supply references requested by the driver. This does not prove that the regulators or firmware would respond. The CPU bin is unverified; do not infer it from the static `atag,devinfo` or from guessed efuse offsets.

## Why loading is not a diagnostic

[`mt6893-mcupm-cpufreq.c`](https://github.com/nevasaris/linux-denniz/blob/349ce2178c79461cfc9a62462e2c9e403540de8e/drivers/cpufreq/mt6893-mcupm-cpufreq.c) sends an IPI even for its firmware alive check. In normal probe it writes the level-1 tables and initial settings, starts DVFS, and may start EEM before registering the CPUFreq policies. Setting `eem=0` does not skip DVFS initialization. `mcf_remove()` unregisters CPUFreq and stops EEM; the source does not show it restoring the pre-probe firmware state. A failed registration or an unload is not a verified rollback.

## Host-only check

Keep the driver disabled. The checker reads the DTB and embedded config from the supplied r25 artifacts. Run it from the `pmaports` checkout with Python 3; no external tools, device connection, or package extraction needed:

```sh
python3 denniz-docs/tests/check-cpufreq-preflight.py \
  ~/nord/denniz-build/work/packages/edge/aarch64/linux-oneplus-denniz-7.3.3-r25.apk \
  ~/nord/denniz-display-build/rc1-img/vmlinuz-r25
```

The saved r25 inputs passed. The checker does not verify that a caller supplied the release artifacts; verify their hashes separately when provenance matters.

1. Check that the enabled CPUFreq node matches the driver compatible, that `reg` and `reg-names` correspond, and that each mandatory name (`csram`, `mcupm-cfg`, `mcupm-mbox`) occurs exactly once with a nonempty window. Record `eem` as optional. Check the addresses against the tagged source, not a different handset.
2. Check that `vproc1`, `vproc2`, `vsram1` and `vsram2` each resolve to a regulator node in the compiled DTB. Report structural validity only; no regulator API calls, MMIO reads or writes, mailbox messages, policy registration, or fuse reads.
3. Check `ARCH_MEDIATEK`, `REGULATOR` and the disabled driver setting in the exact kernel config. Report the CPU bin and firmware readiness as **unknown**. A structurally valid result is not approval to load the driver.

**Pass condition:** the saved r25 inputs pass the structural checks, and offline fixtures with a missing mandatory window, an invalid supply reference, or a duplicate resource name fail with a specific error. A missing optional `eem` window does not fail. The checker must run without a connected handset.

## Offline probe guard

Local kernel branch `denniz-cpufreq-guard` in `linux-display` adds an eligibility check before the existing probe body. It has no production bin provider or activation switch: real probes are denied before mapping resources, acquiring rails, sending mail, starting EEM or registering CPUFreq. The release defconfig, DT, tables and voltage settings are unchanged.

The host C test at `linux-display/tools/testing/selftests/cpufreq/mt6893-start-gate.c` uses the same eligibility function. It passed eight denied inputs, including the production defaults, and one approved synthetic level-1 input that reached only a mock startup. This tests the gate, not a firmware protocol or hardware state.

ARM64 compile check: the existing Alpine cross-toolchain built `drivers/cpufreq/mt6893-mcupm-cpufreq.o` in scratch with `LOCALVERSION=-denniz-cpufreq-guard`. Relative to a freshly generated `denniz_defconfig`, the only config change was `CONFIG_ARM_MT6893_MCUPM_CPUFREQ=m`. The resulting AArch64 `mcf_probe` contains only a return of `-ENODEV` (`-19`), with no calls. This was a driver-object build only: no linked module, boot image, or phone test.

## Pre-swap CPU-bin diagnostic

The r25 kernel replaces LK's FDT with an embedded DT. Its `atag,devinfo` matches the Xiaomi Chopin snapshot, so reading Linux's exported `/chosen` cannot identify this handset's bin. The test-branch hook in `arch/arm64/kernel/setup.c` examines the incoming LK property before replacement. It uses the layout and selection logic from OnePlusOSS commit `48f1797695e2` (`drivers/misc/mediatek/devinfo/devinfo.c` and `drivers/misc/mediatek/base/power/cpufreq_v1/src/mach/mt6893/mtk_cpufreq_platform.c`). No raw bytes are logged, and nothing feeds the result to CPUFreq. Missing, invalid, or snapshot-matching inputs report unknown. A fallback-derived result is diagnostic only and needs separate review.

Before reading any property, both trees must pass a bounded check: the embedded tree's linker span must hold its header and `totalsize`, the LK tree must fit in `MAX_FDT_SIZE`, and one linear walk must reach `FDT_END` with balanced nodes and valid property names. A missing or malformed tree on either side reports unknown. Lookup follows the stock consumer: an exact `/chosen` wins over `/chosen@0`, and a `/chosen` without the property does not fall back. The kernel and the host test share one entry point in `arch/arm64/kernel/denniz-cpu-bin.h`.

Host test (`tools/testing/selftests/cpufreq/denniz-cpu-bin.c`, build command in its header) passed on 2027-01-01: the eleven parser cases plus 21 synthetic FDT cases (precedence, `/chosen@0` only, missing property, snapshot match, missing, truncated or corrupt embedded tree, malformed LK tree), also clean under ASan/UBSan. The ARM64 `setup.o` built with `W=1` and no warnings from the exact r25 config with `LOCALVERSION=-denniz-bin-diag`; CPUFreq stays disabled.

Full scratch build, 2027-01-01. The first attempt stopped at `DRM_MSM=m` header generation because the sandbox Python could not load `libexpat.so.1`. Fix, in the scratch wrapper only: `libexpat.so.1.14.0` extracted from the cached `libexpat-2.11.0-r0` x86_64 APK, bound read-only at `/tmp/expat-lib` with a sandbox-only `LD_LIBRARY_PATH`. Nothing was installed on the host or in the toolchain. The rebuild then succeeded:

- Kernel `7.3.3-denniz-bin-diag`, built from the exact saved r25 config (`.config` SHA-256 `6a3a3a11…`, byte-identical). CPUFreq stays disabled. The `DENNIZ-CPU-BIN-DIAG` string is linked in. The only warning is the `mtk_logstore_probe` section mismatch, which earlier display builds also had. The DT embedded in the kernel is byte-identical to r25.
- Modules: 1,593, the same path set as the r25 APK (including `updates/denniz_fastboot_handoff.ko`, built against this tree), with no unresolved symbols (`depmod -e`). All carry the diag vermagic.
- `recovery-bin-diag.img` (SHA-256 `cc291fc2a86982a4ee07f759888eba96c6ee8382102a3d3e1b301b8823352aa6`). It is r25's recovery image with two changes: the new kernel, and a second ramdisk segment holding `dm-mod`, `xts`, `uinput` and the handoff module with their indexes. `ecb`, which `xts` needs, is built in. The first ramdisk segment is r25's, byte-for-byte. The added segment has no `lib`, `usr` or `usr/lib` entry, and a simulated unpack keeps `lib -> usr/lib`. LK DTB, recovery DTBO and `mkbootimg` arguments are identical to r25. `verify-recovery-image.py` passes. Rebuilding r25 from its own unpacked parts reproduces `a0afa559…`.
- Files: in private scratch `~/nord/denniz-bin-diag/img/` (`SHA256SUMS`, plus `modules-7.3.3-denniz-bin-diag.tar.gz` for the root filesystem). The r25 fallback image and the r25 APK were checked and are unchanged.

**NOT FLASH-READY.** The cmdline mounts the real root, which has no `7.3.3-denniz-bin-diag` modules. After switch_root, `lvts_thermal` (the kernel's thermal reset protection), touch and Wi-Fi would not load. Display, charger inhibit and the watchdog are built in. Choose one before a phone test: install the module tarball next to r25's modules (it has its own release directory; needs separate approval), or have the owner explicitly accept a short supervised boot without LVTS. No phone result yet. Before a phone test, build and verify a recovery-only image with a distinct release and all required boot modules, verify the r25 recovery fallback, and obtain separate owner approval for each device change. Collect only the `DENNIZ-CPU-BIN-DIAG` line, and stop if two supervised cold boots disagree or either result is unknown. A matching result establishes what stock code would derive from the LK handoff, not that any voltage table or firmware initialization is safe.

## Before any active test

Require a trusted device-specific CPU-bin source, a reviewed table and firmware initialization path, and recovery and rollback checks. Design the active probe to refuse an unknown bin before any IPI or MMIO write. Review what happens if initialization fails after its first write, including whether rebooting to the verified r25 recovery image returns the device to a known state. Keep system suspend separate; do not relax LVTS suspend protections to validate CPUFreq. Get the owner's explicit approval before changing voltages, thermal limits or the memory map, and for each phone change or reboot.
