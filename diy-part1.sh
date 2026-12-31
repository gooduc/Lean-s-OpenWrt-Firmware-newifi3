#!/bin/bash
#=============================================================
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-part1.sh
# Description: OpenWrt DIY script part 1 (Before Update feeds)
# Lisence: MIT
# Author: P3TERX
# Blog: https://p3terx.com
#=============================================================

# FIX: 过期的 xiaorouji/openwrt-passwall 已 404，统一使用 fw876/helloworld
# 先清理 lede 自带的注释/重复 helloworld 行，再只追加一条
sed -i '/helloworld/d' feeds.conf.default
echo "src-git helloworld https://github.com/fw876/helloworld.git" >> feeds.conf.default

# add kenzo 源
sed -i '$a src-git kenzo https://github.com/kenzok8/openwrt-packages' feeds.conf.default

# add openclash
[ -d package/OpenClash ] || git clone --depth=1 https://github.com/vernesong/OpenClash.git package/OpenClash
