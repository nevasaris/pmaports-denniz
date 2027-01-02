# OnePlus Nord 2 (denniz)

Unofficial, AI-assisted port for the OnePlus Nord 2 DN2103. Not supported by Nura.

This branch carries the device and mobile packages. The kernel recipe is `linux-oneplus-denniz` 7.3.3-r27 (kernel tag `denniz-simd-rc1`, `72761da06e61`; recipe published, APK not yet built or installed). The installed baseline is r26 (kernel tag `denniz-iommu-rc1`, `801fc143d4b4`), with `oneplus-denniz-mobile` 0.1-r11. Linux boots from `recovery` with its root in `userdata`; never plain-reboot (`boot` holds Magisk-patched stock Android). Current phone state and rollback chain: see `AGENTS.md` in the workspace repo and `denniz-docs/ROLLBACK.md`.

The Wi-Fi/BT recipe requires vendor firmware and per-handset data. Supply those files and generate the per-handset source checksums only in a private build copy. Do not commit the files or checksums, or publish the resulting firmware package.

## Docs

- `denniz-docs/ROLLBACK.md` — current rollback chain (r27 → r26 → D2b → r25/r10 pair), pinned hashes and restore cases. Read before any boot or recovery change.
- `denniz-docs/RELEASE-IOMMU-RC1.md` — r26 display IOMMU release record: source, pins, phone results, rollback.
- `denniz-docs/IOMMU.md` — display IOMMU design, review and status.
- `denniz-docs/IOMMU-TEST.md` — IOMMU phone test log (A, C, D1b, D1c, D2, D2b, rc1).
- `denniz-docs/SIMD-CLOBBER.md` — vblank IRQ clobbering userspace SIMD: cause, evidence, fix and phone test.
- `denniz-docs/RELEASE-SIMD-RC1.md` — r27 release record: pins, build/install steps, rollback.
- `denniz-docs/RELEASE-DISPLAY-RC1.md` — r25 native-display release record (fallback pair).
- `denniz-docs/CPUFREQ-PREFLIGHT.md` — CPUFreq preflight, offline guard and current work.
- `denniz-docs/STOCK-CAPTURE.md` — stock Android capture session plan and results.
- `denniz-docs/VIDEO-DECODE.md` — AV1/HEVC decode review (source review, not a playback test).
- `denniz-docs/DISPLAY-PANEL.md`, `DISPLAY-TEST-1.md`, `PHOSH-NATIVE-TEST.md` — panel research and early native-display/Phosh tests.
- Tools: `denniz-docs/check-partitions.sh`, `denniz-docs/stock-capture.sh`, `denniz-docs/tests/check-cpufreq-preflight.py`.
