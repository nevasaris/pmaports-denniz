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

## Known risks

- v2 re-routes LK's two 540 px pipes into one pipe at its first modeset (`force_no_prim_dual_pipe` kept; chopin ran this way). Possible black or garbled picture.
- v2 core reprograms DSI and the MIPI PHY on takeover; the panel driver doesn't, but v2 itself may. [GUESS] at worst the panel shows its last frame or goes dark until the next LK boot.
- The software reboot-to-fastboot path depends on `denniz_fastboot_handoff` loading on the test kernel; it is built for it, but untested there. The button route always works.
