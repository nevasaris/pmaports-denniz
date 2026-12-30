// SPDX-License-Identifier: GPL-2.0-only
/*
 * Test-only: request LK fastboot on an explicit "bootloader" restart.
 *
 * OxygenOS 11 A.20 on DN2103 sets MT6359 RTC_PDN1 bit 13 (RTC_FAST_BOOT)
 * before the watchdog reset. Loading this module only reads and checks
 * that register; it writes only when userspace requests
 * reboot(LINUX_REBOOT_CMD_RESTART2, "bootloader").
 */
#include <linux/bits.h>
#include <linux/mfd/mt6397/rtc.h>
#include <linux/module.h>
#include <linux/of.h>
#include <linux/of_platform.h>
#include <linux/platform_device.h>
#include <linux/reboot.h>
#include <linux/regmap.h>
#include <linux/string.h>

#define DENNIZ_RTC_BASE		0x588	/* Nura MT6358/MT6359 RTC resource */
#define DENNIZ_RTC_PDN1		0x2c	/* vendor base 0x580 + 0x34 */
#define DENNIZ_RTC_FAST_BOOT	BIT(13)

static struct platform_device *rtc_pdev;
static struct mt6397_rtc *rtc;

static int read_pdn1(u32 *val)
{
	return regmap_read(rtc->regmap, rtc->addr_base + DENNIZ_RTC_PDN1, val);
}

static int commit_rtc(void)
{
	u32 bbpu;
	int ret;

	ret = regmap_write(rtc->regmap, rtc->addr_base + rtc->data->wrtgr, 1);
	if (ret)
		return ret;
	return regmap_read_poll_timeout(rtc->regmap, rtc->addr_base + RTC_BBPU,
					bbpu, !(bbpu & RTC_BBPU_CBUSY),
					MTK_RTC_POLL_DELAY_US,
					MTK_RTC_POLL_TIMEOUT);
}

static int handoff_reboot(struct notifier_block *nb, unsigned long action,
			  void *data)
{
	const char *cmd = data;
	u32 before = 0, after = 0;
	int ret;

	if (action != SYS_RESTART || !cmd || strcmp(cmd, "bootloader"))
		return NOTIFY_DONE;

	mutex_lock(&rtc->lock);
	ret = read_pdn1(&before);
	if (!ret)
		ret = regmap_update_bits(rtc->regmap,
					 rtc->addr_base + DENNIZ_RTC_PDN1,
					 DENNIZ_RTC_FAST_BOOT,
					 DENNIZ_RTC_FAST_BOOT);
	if (!ret)
		ret = commit_rtc();
	if (!ret)
		ret = read_pdn1(&after);
	mutex_unlock(&rtc->lock);

	if (ret || !(after & DENNIZ_RTC_FAST_BOOT))
		pr_emerg("denniz-fastboot: request FAILED (%d), PDN1 %#06x -> %#06x\n",
			 ret, before, after);
	else
		pr_emerg("denniz-fastboot: RTC_FAST_BOOT set, PDN1 %#06x -> %#06x\n",
			 before, after);
	return NOTIFY_DONE;
}

static struct notifier_block handoff_nb = {
	.notifier_call = handoff_reboot,
	.priority = 255,	/* before device shutdown; RTC still bound */
};

static int __init handoff_init(void)
{
	struct device_node *np;
	u32 pdn1;
	int ret;

	if (!of_machine_is_compatible("oneplus,denniz"))
		return -ENODEV;

	np = of_find_compatible_node(NULL, NULL, "mediatek,mt6358-rtc");
	if (!np)
		return -ENODEV;
	rtc_pdev = of_find_device_by_node(np);
	of_node_put(np);
	if (!rtc_pdev)
		return -ENODEV;

	ret = -ENODEV;
	if (!rtc_pdev->dev.driver ||
	    strcmp(rtc_pdev->dev.driver->name, "mt6397-rtc"))
		goto put;
	rtc = platform_get_drvdata(rtc_pdev);
	if (!rtc || !rtc->regmap || !rtc->data ||
	    rtc->addr_base != DENNIZ_RTC_BASE ||
	    rtc->data->wrtgr != RTC_WRTGR_MT6358)
		goto put;

	mutex_lock(&rtc->lock);
	ret = read_pdn1(&pdn1);
	mutex_unlock(&rtc->lock);
	if (ret)
		goto put;
	if (pdn1 & DENNIZ_RTC_FAST_BOOT) {
		pr_err("denniz-fastboot: flag already set (PDN1 %#06x), refusing\n",
		       pdn1);
		ret = -EBUSY;
		goto put;
	}

	ret = register_reboot_notifier(&handoff_nb);
	if (ret)
		goto put;
	pr_info("denniz-fastboot: armed for 'bootloader' restarts, PDN1 %#06x\n",
		pdn1);
	return 0;
put:
	put_device(&rtc_pdev->dev);
	return ret;
}

static void __exit handoff_exit(void)
{
	unregister_reboot_notifier(&handoff_nb);
	put_device(&rtc_pdev->dev);
}

module_init(handoff_init);
module_exit(handoff_exit);
MODULE_DESCRIPTION("DN2103 test: LK fastboot request on bootloader restart");
MODULE_LICENSE("GPL");
