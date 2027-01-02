# Userspace SIMD register clobber in mtk_drm_crtc (fixed and phone-tested, 2027-01-02)

Status 2027-01-02: **cause verified, fix committed on branch `denniz-7.3-simd-fix`, tagged `denniz-simd-rc1` (`72761da06e61`) and phone-tested on test image `7.3.3-denniz-simd1` (PASSED).** Released as `linux-oneplus-denniz` r27; see [RELEASE-SIMD-RC1.md](RELEASE-SIMD-RC1.md).

## Cause

`drivers/gpu/drm/mediatek/mediatek_v2/Makefile` removed `-mgeneral-regs-only` for `mtk_drm_crtc.o` (`CFLAGS_REMOVE_mtk_drm_crtc.o := -mgeneral-regs-only`) because one vendor check used a float (`MSYNC_MIN_FPS 46.1`). That let GCC use FP/SIMD registers anywhere in `mtk_drm_crtc.c`, including in the hard IRQ handler `mtk_crtc_vblank_irq` (~60 times per second). The handler started with `movi v31.4s, #0` to zero its 100-byte trace tag buffer, with no SIMD save/restore, so every vblank clobbered the interrupted userspace task's `q31`. This explains the intermittent `systemd --user` crashes in `strextendv_with_separator`: a `va_list` or struct copied through `q31` was zeroed. arm64 forbids kernel SIMD in hard IRQ context (`arch/arm64/include/asm/simd.h`), so wrapping this in `kernel_neon_begin()` is not an option.

## Evidence

- Before the fix, `mtk_drm_crtc.o` (built in `~/nord/denniz-iommu-rc1-build/out`) contained **131 SIMD/FP instructions**: compiler-generated `movi v31`, `stp q31`, `ldr/str q/d31` etc. for zeroing and copying (including `movi v31.4s, #0` at the start of `mtk_crtc_vblank_irq`), plus 2 `ucvtf` and 2 `fcmpe` from the msync float comparison in `mtk_drm_crtc_atomic_begin`.
- Floating-point use in `mtk_drm_crtc.c` / the header it includes: only `MSYNC_MIN_FPS 46.1` (`mtk_drm_crtc.h`) and its two uses in `msync_add_frame_time()` (`mtk_drm_crtc.c`): the debug log `(int)(MSYNC_MIN_FPS * 100)` and the comparison `1000 * 1000 * 1000 / MSYNC_MIN_FPS < time_diff`. `time_diff` is `sched_clock()` in ns. No other float/double literal or `%f` exists in the file. Other headers included by this file have no float macro used here.
- After compiling `mtk_drm_crtc.c` with `-mgeneral-regs-only`: `mtk_drm_crtc.o` contains **0** SIMD/FP instructions; `mtk_crtc_vblank_irq` uses scalar `memset`/`sprintf` and touches no `v`/`q` registers.
- Scanning all 697 built objects under mediatek paths (`drivers/misc/mediatek`, `drivers/gpu/drm/mediatek`, `sound/soc/mediatek`, connectivity): before, 1 object was nonzero (`mtk_drm_crtc.o`, 131); after, 0 objects are nonzero.
- The whole `out/` scan after the build leaves only legitimate arm64 crypto/lib/raid/vdso/KVM NEON code and `drivers/net/ethernet/mellanox/mlx5/core/wc.o` (uses `scoped_ksimd()`/`kernel_neon_begin` around a 64-byte copy in process context). No mediatek object remains.
- Grep of all Makefiles for `CFLAGS_REMOVE.*general-regs-only`, `-mgeneral-regs-only` removals, `-mfpu`, or `-march=...+simd` found no other offender in the mediatek, connectivity or sound/mediatek trees (the only `CFLAGS_REMOVE` was this one).

## Fix

Kernel branch `denniz-7.3-simd-fix` in worktree `~/nord/denniz-iommu-rc1` (based on tag `denniz-iommu-rc1` `801fc143d4b4`), one commit:

- `72761da06e619ef8951020956ecc627084a87cf0` `drm/mediatek_v2: keep mtk_drm_crtc.c free of FP/SIMD`
- `mtk_drm_crtc.h`: replace `#define MSYNC_MIN_FPS 46.1` with `MSYNC_MIN_FPS_TENTHS 461` and `MSYNC_MIN_FRAME_NS 21691974ULL` (`ceil(1e9 ns / 46.1 fps)`).
- `mtk_drm_crtc.c`: log min fps as integer tenths (`%u.%u`, 46.1) and `time_diff` as `%llu`; compare `time_diff >= MSYNC_MIN_FRAME_NS`. The original double comparison `1e9 / 46.1 < time_diff` with integer ns is true exactly when `time_diff >= 21691974`, so behaviour is unchanged.
- `Makefile`: delete the `CFLAGS_REMOVE_mtk_drm_crtc.o := -mgeneral-regs-only` line and its comment. The file now compiles with `-mgeneral-regs-only` and no errors or new warnings.

## Test image (built offline, phone-tested 2027-01-02, PASSED)

Built in `~/nord/denniz-simd-build` (own `out/`, `make.sh` copy with `LOCALVERSION=-denniz-simd1`, worktree `linux-iommu-rc1` at `72761da06e61`; `denniz_defconfig` with `DRM_MSM` off for the sandbox as for earlier test images). Package `~/nord/denniz-iommu-build/pkg/simd1/`, release string `7.3.3-denniz-simd1` (own modules directory `/usr/lib/modules/7.3.3-denniz-simd1/`, does not overwrite r25/r26 modules):

- `recovery-simd1.img` — SHA-256 `641451a552f494f81513370a320f76a002a7a9bba2425b51db3fe5e91ec5d20a`
- `modules-7.3.3-denniz-simd1.tar.gz` — SHA-256 `bfa74c0cfc992aff49ac9693ced632597215bfeda3076dd7dcd7a2366c5c1c46`
- `Image.gz` — SHA-256 `8780c5ca183c36d3079c7f08cf66bb8757402147f92d519b246185e4c69dec8b`
- `ramdisk` — SHA-256 `9c646dbf53544168cc02abd73d3a1d0c57fa505814b3fb55b6c855ec4e4574b1`

Offline checks passed (`~/nord/denniz-iommu-build/results/simd1-verify.txt`): `SHA256SUMS` verifies all four; `check-image.sh` passes (mkbootimg args, LK DTB and recovery DTBO byte-identical to r25 and D2b; ramdisk prefix is original r25/r10 bytes); `verify-recovery-image.py` PASS; embedded board DTB equals `ref/chopin-board-d2.dtb` (`a553785b829f5d5e834f466ef569a277f0f0c4793d8153bd2334beae100f0bc3`) byte-for-byte and occurs once in the Image, so the device tree is unchanged; 1,592 `.ko` files all under the `7.3.3-denniz-simd1` directory with simd1 vermagic and `denniz_fastboot_handoff` in `modules.dep`; Image size 40,357,888 bytes, same as D2b/rc1.

## Register test program (offline build)

Source, binary and checksums in `~/nord/denniz-iommu-build/tools/vreg-test/`:

- `denniz-vreg-test` (static aarch64 musl ELF, `-static -O2`) — SHA-256 `4fd9a87d160fd174bb098ca41e4b9320ebb3e71199ab5f2cf6850c2fae313767`
- `denniz-vreg-test.c` — SHA-256 `fc3a9de1f4436022b9dd97073696bce933ab2c31d222197f601097c64f049003`
- `vreg_check.S` — SHA-256 `dd24b7eda6e2a07baaaa33b4ac0f1a265f5866b6a9acfb0fe48546c8a7f2860f`

Usage: `./denniz-vreg-test [--cpu N] [--seconds N]` (default 60 s). It fills `v0`-`v31` with 32 distinct nonzero 128-bit patterns, then checks all 32 registers every iteration in a call-free asm loop until the deadline (using `cntvct_el0`/`cntfrq_el0`), counting and printing any mismatch with register number, CPU (`sched_getcpu()` outside the loop) and timestamp; `--cpu N` pins with `sched_setaffinity()`; exit 1 on any corruption, 0 otherwise.

Local test: ran under `qemu-aarch64` (extracted offline from the cached Alpine `qemu-aarch64` apk) for 2 s: `PASS: no v0-v31 mismatches in 2s` (exit 0). A test build with a deliberate `movi v31.4s, #0` clobber reported `MISMATCH #1 ... reg=v31.d[0] got=0x0000000000000000 expected=...` with CPU and timestamp, so the detection/printing path works.

## Phone test (2027-01-02, PASSED)

Supervised test on the phone, each phone write and reboot approved by the owner.

- On r26 (`7.3.3-oneplus-denniz`), `denniz-vreg-test --cpu 0 --seconds 60` while the UI animated: **3568 `v31` corruptions in 60 s, equal to the 3568 display IRQs counted on CPU0** in the same window.
- On test image `7.3.3-denniz-simd1` (`recovery-simd1.img`): **0 corruptions with 3569 display IRQs**.
- **20/20 fresh `systemd --user` starts succeeded, 0 new core dumps.**
- Display IOMMU, touch and Phosh OK.

Never plain-reboot the phone (`boot` holds Magisk stock Android); use reboot-to-bootloader then `fastboot reboot recovery`, per the `denniz-phone` skill.
