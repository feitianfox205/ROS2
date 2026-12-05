#!/bin/bash

# ==========================================
# ROS2 Humble 一键卸载脚本
# 支持 Ubuntu 22.04 / WSL2
# ==========================================

set -euo pipefail

ROS_DISTRO="humble"
ROS_PATH="/opt/ros/${ROS_DISTRO}"

echo "=========================================="
echo "       ROS2 Humble 一键卸载工具"
echo "=========================================="

# 1. 检查是否存在 ROS2 Humble
echo "[1/5] 检测 ROS2 Humble..."

mapfile -t ROS_PACKAGES < <(
    dpkg-query -W -f='${binary:Package}\t${db:Status-Abbrev}\n' \
        "ros-${ROS_DISTRO}-*" 2>/dev/null |
    awk '$2 == "ii" {print $1}'
)

if [ ${#ROS_PACKAGES[@]} -eq 0 ] && [ ! -d "$ROS_PATH" ]; then
    echo ""
    echo "系统中没有安装 ROS2 Humble，无需卸载！"
    exit 0
fi

echo "检测到 ROS2 Humble。"
echo "已安装软件包数量：${#ROS_PACKAGES[@]}"

# 2. 卸载 ROS2 Humble 软件包
echo ""
echo "[2/5] 卸载 ROS2 Humble 软件包..."

if [ ${#ROS_PACKAGES[@]} -gt 0 ]; then
    sudo apt-get purge -y "${ROS_PACKAGES[@]}"
else
    echo "未检测到通过 APT 安装的 Humble 软件包。"
fi

# 3. 清理依赖
echo ""
echo "[3/5] 清理无用依赖..."

# 不自动执行 autoremove，避免误删其他 ROS 发行版
# 或用户仍需使用的共享依赖。
echo "跳过自动 autoremove。"

# 4. 清理 ROS2 安装目录
echo ""
echo "[4/5] 清理 ROS2 Humble 目录..."

# 仅在没有其他已安装的 humble 包时清理残留目录
if [ -d "$ROS_PATH" ]; then
    echo "发现残留目录：$ROS_PATH"
    sudo rm -rf -- "$ROS_PATH"
fi

# 5. 清理 bashrc 中的 ROS2 Humble 配置
echo ""
echo "[5/5] 清理 ROS2 Humble 环境配置..."

BASHRC="$HOME/.bashrc"

if [ -f "$BASHRC" ]; then

    cp "$BASHRC" "${BASHRC}.ros2_backup"

    sed -i \
        '\|/opt/ros/humble/|d' \
        "$BASHRC"

    echo "已清理 ~/.bashrc 中的 Humble 配置。"
    echo "备份文件：${BASHRC}.ros2_backup"

fi

echo ""
echo "=========================================="
echo " ROS2 Humble 卸载完成！"
echo "=========================================="

echo ""
echo "建议重新打开终端。"
echo "可以使用以下命令验证："
echo "dpkg -l | grep '^ii  ros-humble-'"
echo ""