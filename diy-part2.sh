#!/bin/bash
#============================================================
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-part2.sh
# Description: OpenWrt DIY script part 2 (After Update feeds)
# Lisence: MIT
# Author: P3TERX
# Blog: https://p3terx.com
#============================================================

# Modify default IP
#sed -i 's/192.168.1.1/192.168.50.5/g' package/base-files/files/bin/config_generate
sed -i 's/192.168.1.1/192.168.6.1/g' package/base-files/files/bin/config_generate


#删除默认密码
sed -i "/CYXluq4wUazHjmCDBCqXF/d" package/lean/default-settings/files/zzz-default-settings

#设置FAT为utf8编码
find target/linux -path "target/linux/*/config-*" | xargs -i sed -i '$a CONFIG_ACPI=y\nCONFIG_X86_ACPI_CPUFREQ=y\n \
CONFIG_NR_CPUS=128\nCONFIG_FAT_DEFAULT_IOCHARSET="utf8"' {}

# FIX: ffmpeg 9.0.1 在 OpenWrt 未启用 CONFIG_BUILD_PATENTED 时会
# --disable-decoder="hevc" --disable-parser="hevc"，但 hevcparse 未选中 hevc_sei，
# 默认启用的 dovi_split 滤镜导致链接 libavcodec.so 报：
#   undefined reference to `ff_hevc_decode_nal_sei'
# 同步上游 openwrt/packages 的官方补丁（coolsnowwolf/packages 尚未合入）。
# 本脚本在 feeds install 之后执行，此处补入 patch 即可在 make prepare 阶段生效。
FFMPEG_PATCH_DIR="feeds/packages/multimedia/ffmpeg/patches"
FFMPEG_PATCH_FILE="$FFMPEG_PATCH_DIR/190-configure-hevcparse-select-hevc_sei.patch"
if [ -d "$FFMPEG_PATCH_DIR" ]; then
    cat > "$FFMPEG_PATCH_FILE" <<'EOF'
--- a/configure
+++ b/configure
@@ -3093,7 +3093,7 @@
 h264dsp_select="startcode"
 h264parse_select="golomb"
 h264_sei_select="golomb itut_t35"
-hevcparse_select="golomb"
+hevcparse_select="golomb hevc_sei"
 hevc_sei_select="golomb itut_t35"
 iso_writer_select="golomb"
 frame_thread_encoder_deps="encoders threads"
EOF
fi

# FIX: coolsnowwolf/luci 的 luci-app-airplay2 依赖 +shairport-sync-openssl，
# 却同时打包 etc/config/shairport-sync 与 etc/init.d/shairport-sync，
# 与 feeds/packages/sound/shairport-sync 冲突，apk 安装阶段报：
#   ERROR: luci-app-airplay2: trying to overwrite etc/config/shairport-sync owned by shairport-sync-openssl
# 移除 luci-app-airplay2 中的重复文件，由 shairport-sync-openssl 统一提供后端与配置。
rm -f feeds/luci/applications/luci-app-airplay2/root/etc/config/shairport-sync \
      feeds/luci/applications/luci-app-airplay2/root/etc/init.d/shairport-sync
rm -f build_dir/target-*/luci-app-airplay2/root/etc/config/shairport-sync \
      build_dir/target-*/luci-app-airplay2/root/etc/init.d/shairport-sync

# FIX: coolsnowwolf/lede 25.12 已移除 zte_e8820s 设备定义，导致旧 .config 中的
# CONFIG_TARGET_ramips_mt7621_DEVICE_zte_e8820s 在 make defconfig 时被回退为默认
# 设备 adslr_g7（16MB NOR，与 E8820S 的 128MB NAND 不兼容，且只产出 initramfs）。
# 此处补回 ZTE E8820S 设备定义（MTK SDK 分区，兼容 DSA / 内核 6.18）。
# 本项目三个工作流共用本脚本，不强制改写 .config：newifi3 D2 与 E8820S 各按自身配置编译。

cat > target/linux/ramips/dts/mt7621_zte_e8820s.dts <<'E8820S_DTS_EOF'
// SPDX-License-Identifier: GPL-2.0-or-later OR MIT
#include "mt7621.dtsi"

#include <dt-bindings/gpio/gpio.h>
#include <dt-bindings/input/input.h>
#include <dt-bindings/leds/common.h>

/ {
	compatible = "zte,e8820s", "mediatek,mt7621-soc";
	model = "ZTE E8820S";

	aliases {
		led-boot = &led_power;
		led-failsafe = &led_power;
		led-running = &led_power;
		led-upgrade = &led_power;
		label-mac-device = &gmac0;
	};

	chosen {
		bootargs = "console=ttyS0,115200";
	};

	gpio-leds {
		compatible = "gpio-leds";

		led_power: led-power {
			function = LED_FUNCTION_POWER;
			color = <LED_COLOR_ID_WHITE>;
			gpios = <&gpio 16 GPIO_ACTIVE_LOW>;
		};

		led_sys: led-system {
			function = LED_FUNCTION_STATUS;
			color = <LED_COLOR_ID_WHITE>;
			gpios = <&gpio 3 GPIO_ACTIVE_LOW>;
		};
	};

	gpio-keys {
		compatible = "gpio-keys";

		button-reset {
			label = "reset";
			gpios = <&gpio 18 GPIO_ACTIVE_LOW>;
			linux,code = <KEY_RESTART>;
		};

		button-wifi {
			label = "wifi";
			gpios = <&gpio 10 GPIO_ACTIVE_LOW>;
			linux,code = <KEY_RFKILL>;
		};

		button-wps {
			label = "wps";
			gpios = <&gpio 8 GPIO_ACTIVE_LOW>;
			linux,code = <KEY_WPS_BUTTON>;
		};
	};
};

&ethphy4 {
	/delete-property/ interrupts;
};

&gmac0 {
	nvmem-cells = <&macaddr_factory_e000 0>;
	nvmem-cell-names = "mac-address";
};

&gmac1 {
	status = "okay";
	label = "wan";
	phy-handle = <&ethphy4>;
	nvmem-cells = <&macaddr_factory_e000 1>;
	nvmem-cell-names = "mac-address";
};

&nand {
	status = "okay";

	partitions {
		compatible = "fixed-partitions";
		#address-cells = <1>;
		#size-cells = <1>;

		partition@0 {
			label = "u-boot";
			reg = <0x0 0x80000>;
			read-only;
		};

		partition@80000 {
			label = "u-boot-env";
			reg = <0x80000 0x80000>;
			read-only;
		};

		factory: partition@100000 {
			label = "factory";
			reg = <0x100000 0x40000>;
			read-only;

			nvmem-layout {
				compatible = "fixed-layout";
				#address-cells = <1>;
				#size-cells = <1>;

				eeprom_factory_0: eeprom@0 {
					reg = <0x0 0x400>;
				};

				eeprom_factory_8000: eeprom@8000 {
					reg = <0x8000 0x200>;
				};

				macaddr_factory_e000: macaddr@e000 {
					compatible = "mac-base";
					reg = <0xe000 0x6>;
					#nvmem-cell-cells = <1>;
				};
			};
		};

		partition@140000 {
			label = "kernel";
			reg = <0x140000 0x400000>;
		};

		partition@540000 {
			label = "ubi";
			reg = <0x540000 0x7a40000>;
		};
	};
};

&pcie {
	reset-gpios = <&gpio 19 GPIO_ACTIVE_LOW>,
		      <&gpio 4 GPIO_ACTIVE_LOW>;
	status = "okay";
};

&pcie0 {
	wifi@0,0 {
		compatible = "mediatek,mt76";
		reg = <0x0000 0 0 0 0>;
		nvmem-cells = <&eeprom_factory_0>, <&macaddr_factory_e000 0>;
		nvmem-cell-names = "eeprom", "mac-address";
		ieee80211-freq-limit = <2400000 2500000>;

		led {
			led-active-low;
		};
	};
};

&pcie1 {
	wifi@0,0 {
		compatible = "mediatek,mt76";
		reg = <0x0000 0 0 0 0>;
		nvmem-cells = <&eeprom_factory_8000>, <&macaddr_factory_e000 1>;
		nvmem-cell-names = "eeprom", "mac-address";
		ieee80211-freq-limit = <5000000 6000000>;

		led {
			led-active-low;
			led-sources = <2>;
		};
	};
};

&gsw {
	port@0 {
		compatible = "mediatek,mt753x-port";
		status = "okay";
		label = "lan1";
	};

	port@1 {
		compatible = "mediatek,mt753x-port";
		status = "okay";
		label = "lan2";
	};

	port@2 {
		compatible = "mediatek,mt753x-port";
		status = "okay";
		label = "lan3";
	};

	port@3 {
		compatible = "mediatek,mt753x-port";
		status = "okay";
		label = "lan4";
	};
};

&state_default {
	gpio {
		groups = "jtag", "uart2", "uart3", "wdt";
		function = "gpio";
	};
};
E8820S_DTS_EOF

if ! grep -q '^define Device/zte_e8820s' target/linux/ramips/image/mt7621.mk; then
    cat >> target/linux/ramips/image/mt7621.mk <<'E8820S_MK_EOF'

define Device/zte_e8820s
  $(Device/dsa-migration)
  $(Device/uimage-lzma-loader)
  BLOCKSIZE := 128k
  PAGESIZE := 2048
  KERNEL_SIZE := 4096k
  UBINIZE_OPTS := -E 5
  IMAGE_SIZE := 129280k
  IMAGES += factory.bin
  IMAGE/sysupgrade.bin := sysupgrade-tar | append-metadata
  IMAGE/factory.bin := append-kernel | pad-to $$(KERNEL_SIZE) | append-ubi | \
	check-size
  DEVICE_VENDOR := ZTE
  DEVICE_MODEL := E8820S
  DEVICE_PACKAGES := kmod-mt7603 kmod-mt76x2 kmod-usb3 uboot-envtools
endef
TARGET_DEVICES += zte_e8820s
E8820S_MK_EOF
fi

# sysupgrade 使用 nand_do_upgrade（kernel + ubi 的 NAND 布局）
UPGRADE_SH="target/linux/ramips/mt7621/base-files/lib/upgrade/platform.sh"
if ! grep -q 'zte,e8820s)' "$UPGRADE_SH"; then
    sed -i '/^\tampedwireless,ally-00x19k|\\$/i\	zte,e8820s|' "$UPGRADE_SH"
fi

