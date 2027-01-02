# Display IOMMU bring-up

Status 2027-01-02: **display IOMMU works since r26, the published baseline** (kernel tag `denniz-iommu-rc1` `801fc143d4b4`, package commit `80a6a4d46f`). Supervised tests passed on D2b and rc1/r26: one IOMMU group with the five display engines, `MMU_EN` read-back equal to the request, 0 `swiotlb`, 0 IOMMU faults, 0 Oops. r25 (fallback) still runs the display in bypass. The phone currently runs SIMD test image `7.3.3-denniz-simd1` (r27 recipe pending; see AGENTS.md and TODO.md). Bisect and result: IOMMU-TEST.md, "D2b phone test result". Images A and B are superseded and must not be flashed (A bootlooped; B is built on A and lacks the `hw_list` fix). The "Failure" bullet below describes D2, not D2b or r26.

Earlier status 2027-01-02: implemented on local kernel branch `denniz-7.3-iommu` (not pushed). Test images A and B are packaged; image A was flashed on 2027-01-02 and bootlooped (no console, no USB), then rolled back to r25. Bisect: A0 (plain rc1 rebuilt in the same sandbox) booted; variant C (stage-A code without the new DT) booted, so the new device tree (`b1fb9d29`) is the culprit. Variant D1 (core DT nodes only, no display consumer edits) was packaged offline but superseded before any test because deleting the old SMI nodes silently retargeted numeric phandles and renumbered 50 baseline phandles; corrected variant D1b keeps those nodes `status = "disabled"` to preserve the exact rc1 phandle map (`pkg/d1b/recovery-d1b.img`, `3d005379…`), and was later flashed; its probe oops and the D1c fix are logged above. The phone was on r25/r10 at that point (later moved to D2b, rc1, r26 and the SIMD test image). Test log and plan: [IOMMU-TEST.md](IOMMU-TEST.md). Step tracking is in `TODO.md` ("IOMMU").

## What was implemented (2027-01-01, offline)

Commits on `denniz-7.3-iommu`, on top of `denniz-display-rc1`. Stage A ends at tag `iommu-stage-a`:

- `40a1f557` memory: mtk-smi: leave larb ports alone until the IOMMU binds.
- `8f42c2e2` drm/mediatek_v2: use mainline mtk-smi instead of the downstream SMI driver. Also removes chopin's early return in `mtk_smi_init()` that kept mainline `mtk-smi` from ever registering with `DRM_MEDIATEK_V2` (found in review; without it the IOMMU would defer forever).
- `ace9f91e` pmdomain: keep DISP always on (denniz-local). A failed or deferred early probe could otherwise queue a DISP power-off under the running panel. This deliberately departs from stock, which gates the four `MM_SMI_*` clocks with the screen off and relies on a secure-world M4U restore.
- `e10ee106` drm/mediatek_v2: only drop larb references that were taken.
- `5510b7f6` memory: mtk-smi: log requested and read-back `MMU_EN` once per larb.
- `b1fb9d29` dts: display SMI, MM IOMMU and DISP domain (`mt6893-mm-iommu.dtsi`). Tag `iommu-stage-a`.

Stage B, tag `iommu-stage-b`:

- `c2d44489` iommu/mediatek: honour device-tree direct mappings. The core maps `IOMMU_RESV_DIRECT` regions before the first attach, but the page table was created only at attach (NULL dereference, found in review); the domain is now finalised in `domain_alloc_paging()`.
- `bf4538c3` iommu/mediatek: never free the published shared domain (it could dangle after an early-finalised domain was freed), check direct mappings at attach, reserve IOVA [4 KiB, 1 GiB) in region 0 as the vendor driver does for secure camera.
- `63b4b84e` drm/mediatek_v2: check the LK framebuffer mapping instead of creating it.
- `ab286815` drm/mediatek_v2: fail closed. Before the first larb resume, require one translated domain and group for all display devices (including `dma_dev`) and an identity-mapped LK framebuffer; otherwise do not bind, so ports stay in bypass. v2's CMDQ `MMU_EN` writes are disabled: mainline `mtk-smi` is the only writer.
- `fe50284b` dts: attach OVL0, OVL0_2L, RDMA0, WDMA0 and POSTMASK0, with an `iommu-addresses` identity map of LK's framebuffer.

Cross-checked: display port IDs, larb numbers and larb assignments match the stock A.20 live tree, the factory F.52 tree and the vendor `mt_iommu_port.h`.

Found while building: the mainline `mediatek,mt6893-memory-port.h` macros expand to `MTK_M4U_DOM_ID()`, which is defined nowhere, so the dtsi uses `MTK_M4U_ID(larb, port)` directly.

## Stage B review and D2 (2027-01-02, offline)

Branch `t-d2` on the phone-verified `t-d1c` (`d107d826e883`). Old tags and branches are unchanged.

Original stage B verdict: the four code commits (`c2d44489`, `bf4538c3`, `63b4b84e`, `ab286815`) are sound on top of D1c and were cherry-picked unchanged. The DT commit `fe50284b` was not reused as-is: it sits on stage A's DT, which deleted the misplaced SMI nodes (phandle retargeting, the likely bootloop cause), and image B also lacks the D1c `hw_list` fix, so its IOMMU probe would oops like D1b.

D2 commits on top of the cherry-picks:

- `aeab8631` iommu/mediatek: flush the TLB after the first page-table base write. The first runtime resume skips the flush and `hw_init` has none.
- `ed4027e1` drm/mediatek_v2: the fail-closed check now covers every OVL/RDMA/WDMA/POSTMASK and every component with `iommus` once any display IOMMU is available. Before, an enabled engine still wired to the disabled vendor M4U would have been skipped.
- `5e96c023` dts: attach OVL0, OVL0_2L, RDMA0, WDMA0 and POSTMASK0 (ports as in the vendor nodes), point their `mediatek,larb` at the real larbs, and identity-map LK's framebuffer reservation with `iommu-addresses`. Nothing else changes. `mm_iommu0` and the framebuffer node get explicit phandles `0x7100`/`0x7101`, so the phandle map is rc1's 685 plus these two.

Safety review:

- **Identity map before attach.** The core maps `IOMMU_RESV_DIRECT` regions after `domain_alloc_paging()` and before the first attach (also for devices added to the group later). `c2d44489` finalises the page table at allocation, and the D1c fix makes `hw_list` valid there. The map's TLB sync skips the hardware while the M4U is runtime-suspended.
- **When ports start translating.** `bus_iommu_probe` attaches all five devices when the IOMMU registers, and attach only records the port mask. The larb writes `MMU_EN` on its next runtime resume, which can already happen at a component's probe (the driver core resumes its larb supplier), before the DRM check. Before that resume, the larb → SMI common → M4U device links resume the M4U, which restores its registers and flushes the TLB. LK's picture is in the identity map. The pipe-1 OVLs LK also runs use unattached ports, so they stay in bypass.
- **Shared page table.** One default domain for the group (region 0), never freed while the devices exist. `share_dom` and its table are never freed (`bf4538c3`).
- **Sole SMI writer.** Only mainline `mtk-smi` larb resume writes the larb0/1 `NONSEC_CON` registers. v2's CMDQ port writes are off (`ab286815`) and the downstream driver is gone. Leftover v2 OVL SYSRAM/compression writes go to `0x14021000`, which is not a display larb; they are unchanged from r25. The larb and common values the mainline driver writes match stock's `smi_conf.h`: `BUS_SEL` `0x4514`, OSTD table, `CMD_THRT` read limit 5, `SW_FLAG` 1. D1c never resumed the larbs (nothing referenced them), so D2 is the first time these are written while the display is live.
- **All DMA in one domain.** The five are the only enabled display DMA engines. `dma_dev` is OVL0_2L, the first component of the main path. GEM allocations and PRIME imports use `dma_dev`. The LK framebuffer GEM keeps its physical address, which equals its IOVA. The check enforces all of this.
- **Failure.** If the IOMMU does not probe, the display nodes defer until the deferred-probe timeout and then probe without an IOMMU; the check then refuses to bind, and LK's picture stays. If the check fails after ports translate, LK's picture continues through the identity map and v2 does not bind.
- **PM.** Blank drops the larb references, which suspends the larb, then the SMI common, then the M4U; the M4U saves its registers. Unblank restores them and flushes the TLB, and the larb rewrites `MMU_EN`. DISP stays always-on, so `CLK_MM_SMI_IOMMU` stays on through the domain. System suspend is not supported on this kernel anyway.
- **Open, phone test only:** `MMU_EN` read-back (secure world may own the ports), POSTMASK0 fetching a LK-programmed buffer outside the framebuffer (would show as M4U faults), and first-time larb/common writes under live scanout (a brief glitch at most [GUESS]).


## Why

The display runs without an IOMMU. The vendor `mediatek,iommu_v0` nodes in our DTS have no driver, so display blocks get physical addresses. Buffers must be contiguous and below 4 GiB; others go through swiotlb and fail (`swiotlb buffer is full`), and phoc composites them instead. Cameras will need the IOMMU for large, scattered buffers.

## What the kernel already has

Mainline support since Linux 6.16, by AngeloGioacchino Del Regno (Collabora), present in our tree:

| Part | Driver | Compatible |
| --- | --- | --- |
| MM IOMMU | `drivers/iommu/mtk_iommu.c` (`mt6893_data`, MT8192-style, 34-bit IOVA, shared page table) | `mediatek,mt6893-iommu-mm` |
| SMI common / larbs | `drivers/memory/mtk-smi.c` | `mediatek,mt6893-smi-common`, `mediatek,mt6893-smi-larb` |
| Power domains | `drivers/pmdomain/mediatek/mtk-pm-domains.c` + `mt6893-pm-domains.h` | `mediatek,mt6893-power-controller` |
| Port numbers | `include/dt-bindings/memory/mediatek,mt6893-memory-port.h` | |

Also present, from chopin: MM clock gates `CLK_MM_SMI_COMMON/GALS/INFRA/IOMMU` (48–51 in `mediatek,mt6893-clk.h`), and an `spm` power-controller node that models only the AUDIO domain. `CONFIG_MTK_IOMMU`, `CONFIG_MTK_SMI` and `CONFIG_MTK_SCPSYS_PM_DOMAINS` are `y` in the r25 config.

No public MT6893 DTS uses these compatibles (none in mainline; none found in a quick search).

## What binds today (r25)

- chopin's `mtk-smi-downstream.c` (built with `DRM_MEDIATEK_V2`) binds three MT6873-style nodes: `disp_smi_common@14002000`, `smi_larb0@14003000`, `smi_larb1@14004000`, all with `clk26m` placeholder clocks. On MT6893 those addresses are OVL2_2L and RDMA0, not SMI. The display's `mediatek,larb` phandles point to these nodes.
- The real display larbs and SMI common (below) are bound by nothing. They run on the power and clock state LK left behind.
- Users of the downstream SMI API: `mediatek_v2` (`mtk_smi_larb_get`/`put`, `mtk_smi_init_power_off`) and MML (`mtk_smi_larb_get`/`put`).

## Hardware map (stock live device tree and `/proc/iomem`, 2027-01-01)

Register addresses only; the raw capture stays private in `~/nord/stock-capture/`.

| Block | Address | Stock IRQ (SPI) | Notes |
| --- | --- | --- | --- |
| M4U0 (display MM) | `0x1411a000` | 300 | banks at `0x1411b000`–`0x1411d000`, secure bank `0x1411e000` |
| M4U1 (MDP MM) | `0x1f027000` | 498 | banks `0x1f028000`–`0x1f02a000`, secure `0x1f02b000` |
| M4U2, M4U3 (APU) | `0x19010000`, `0x19015000` | 393, 398 | no larbs |
| SMI common | `0x1411f000` | | stock clocks: DISP power, mm-comm, mm-gals, mm-infra, mm-iommu |
| disp SMI sub-common 0/1 | `0x14120000`, `0x14121000` | | |
| larb0, larb1 (display) | `0x14118000`, `0x14119000` | 305, 306 | stock power: DISP |
| larb2, larb3 (MDP) | `0x1f003000`, `0x1f004000` | 496, 497 | stock power: MDP |
| larb13–15 (camera) | `0x1a001000`–`0x1a003000` | | stock power: CAM |
| larb16–18 (camera raw A/B/C) | `0x1a00f000`–`0x1a011000` | | |

Stock larb-to-IOMMU split: M4U0 serves larbs 0, 1, 5, 7, 11, 14, 17, 19, 20; M4U1 serves larbs 2, 3, 4, 8, 9, 13, 16, 18.

## First draft of the nodes (superseded by the committed `mt6893-mm-iommu.dtsi`)

Modelled on mainline `mt8192.dtsi`. Only larb0/larb1 on M4U0. Clock choices for SMI common follow MT8192 and are a [GUESS] for MT6893. Our GIC uses four interrupt cells; check the last cell against the existing nodes.

```dts
#include <dt-bindings/clock/mediatek,mt6893-clk.h>
#include <dt-bindings/memory/mediatek,mt6893-memory-port.h>
#include <dt-bindings/power/mediatek,mt6893-power.h>

&spm {
	power-domain@16 {
		reg = <MT6893_POWER_DOMAIN_DISP>;
		clocks = <&topckgen CLK_TOP_DISP_SEL>,
			 <&dispsys_config CLK_MM_SMI_INFRA>,
			 <&dispsys_config CLK_MM_SMI_COMMON>,
			 <&dispsys_config CLK_MM_SMI_GALS>,
			 <&dispsys_config CLK_MM_SMI_IOMMU>;
		clock-names = "disp", "disp-0", "disp-1", "disp-2", "disp-3";
		#power-domain-cells = <0>;
	};
};

mm_smi_common: smi@1411f000 {
	compatible = "mediatek,mt6893-smi-common";
	reg = <0 0x1411f000 0 0x1000>;
	clocks = <&dispsys_config CLK_MM_SMI_COMMON>,
		 <&dispsys_config CLK_MM_SMI_INFRA>,
		 <&dispsys_config CLK_MM_SMI_GALS>,
		 <&dispsys_config CLK_MM_SMI_GALS>;
	clock-names = "apb", "smi", "gals0", "gals1";
	power-domains = <&spm MT6893_POWER_DOMAIN_DISP>;
};

mm_larb0: larb@14118000 {
	compatible = "mediatek,mt6893-smi-larb";
	reg = <0 0x14118000 0 0x1000>;
	mediatek,larb-id = <0>;
	mediatek,smi = <&mm_smi_common>;
	clocks = <&clk26m>, <&clk26m>;
	clock-names = "apb", "smi";
	power-domains = <&spm MT6893_POWER_DOMAIN_DISP>;
};

mm_larb1: larb@14119000 {
	compatible = "mediatek,mt6893-smi-larb";
	reg = <0 0x14119000 0 0x1000>;
	mediatek,larb-id = <1>;
	mediatek,smi = <&mm_smi_common>;
	clocks = <&clk26m>, <&clk26m>;
	clock-names = "apb", "smi";
	power-domains = <&spm MT6893_POWER_DOMAIN_DISP>;
};

mm_iommu0: iommu@1411a000 {
	compatible = "mediatek,mt6893-iommu-mm";
	reg = <0 0x1411a000 0 0x1000>;
	mediatek,larbs = <&mm_larb0>, <&mm_larb1>;
	interrupts = <GIC_SPI 300 IRQ_TYPE_LEVEL_HIGH 0>;
	clocks = <&dispsys_config CLK_MM_SMI_IOMMU>;
	clock-names = "bclk";
	power-domains = <&spm MT6893_POWER_DOMAIN_DISP>;
	#iommu-cells = <1>;
};
```

Remove with it: chopin's three MT6873-style SMI nodes, and `mtk-smi-downstream.o` from `drivers/memory/Makefile`. Point the display's `mediatek,larb` at `mm_larb0`/`mm_larb1` and replace the downstream calls with `pm_runtime_resume_and_get()`/`pm_runtime_put()` on the larb device. MML: same change, or leave it disabled.

## Risks and how the implementation handles them

1. **Unused power-off.** DISP is always on (`ace9f91e`); every display node is also a DISP consumer.
2. **Power-on at probe.** Still open: the mainline driver powers DISP on at registration, although LK already switched it on. Untested.
3. **Larb runtime PM.** The display takes larb references through `mtk_smi_larb_get()`, which now means runtime PM on the larb device. The DISP domain itself stays on (point 1).
4. **Translation switch-over.** Image A attaches nothing. Image B identity-maps LK's framebuffer with `iommu-addresses`. The mapping exists before the first attach, and ports translate only after attach; the full ordering argument is in IOMMU-TEST.md.
5. **Port remap.** Checked in review against the vendor source: correct for larb0/1.
6. **Secure world.** Still open.
7. **Vendor nodes.** The `mediatek,iommu_v0`, bank and secure `m4u` nodes are disabled. The vendor `smi_larb0/1` and `smi_common` nodes were converted in place to the mainline compatibles. Other devices that still point `iommus` at the disabled `iommu0` (video, JPEG, IPE) run without an IOMMU, as before.

Pass criteria and test steps: [IOMMU-TEST.md](IOMMU-TEST.md).
