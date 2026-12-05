#!/usr/bin/env bash
# Ubuntu 22.04 / WSL2 — ROS 2 Humble Desktop, no GitHub needed
set -Eeuo pipefail
trap 'rc=$?; echo "[错误] 第 ${LINENO} 行执行失败（退出码：${rc}）。请检查该命令的输出。" >&2' ERR

log(){ printf '\n[ROS2] %s\n' "$*"; }
fail(){ printf '[错误] %s\n' "$*" >&2; exit 1; }

[[ $EUID -ne 0 ]] || fail '请使用普通用户运行脚本，不要使用 sudo bash；脚本会按需 sudo。'
[[ -r /etc/os-release ]] || fail '无法识别操作系统。'
. /etc/os-release
[[ "${ID:-}" == ubuntu && "${VERSION_ID:-}" == 22.04 ]] || fail '此脚本仅支持 Ubuntu 22.04 (jammy)。'
ARCH=$(dpkg --print-architecture)
[[ "$ARCH" == amd64 || "$ARCH" == arm64 ]] || fail "暂不支持架构：$ARCH"

if dpkg-query -W -f='${Status}' ros-humble-desktop 2>/dev/null | grep -qx 'install ok installed'; then
  log '检测到 ros-humble-desktop 已安装；仍会检查软件源并验证安装。'
fi

sudo -v
log '安装基础依赖（使用当前 Ubuntu APT 源）'
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y ca-certificates curl gnupg locales software-properties-common

# Ensure Universe is available; avoid add-apt-repository invoking external Python services.
if ! grep -ERhq '^[^#].*universe' /etc/apt/sources.list /etc/apt/sources.list.d/*.list /etc/apt/sources.list.d/*.sources 2>/dev/null; then
  log '启用 Ubuntu universe 仓库'
  sudo add-apt-repository -y universe
fi

log '从国内镜像选择 ROS 2 软件源'
MIRRORS=(
  'https://mirrors.tuna.tsinghua.edu.cn/ros2/ubuntu'
  'https://mirrors.ustc.edu.cn/ros2/ubuntu'
  'https://mirrors.bfsu.edu.cn/ros2/ubuntu'
)
ROS_MIRROR=''
for m in "${MIRRORS[@]}"; do
  if curl -fIL --retry 1 --connect-timeout 8 --max-time 18 "$m/dists/jammy/InRelease" >/dev/null 2>&1; then
    ROS_MIRROR="$m"
    break
  fi
done
[[ -n "$ROS_MIRROR" ]] || fail '清华/中科大/北外 ROS2 镜像均不可达；请检查代理、DNS 或网络。'
log "选用 $ROS_MIRROR"

log '获取 ROS 仓库签名公钥（不访问 GitHub）'
KEYFILE=$(mktemp)
trap 'rm -f "$KEYFILE"' EXIT
KEY_URLS=(
  'https://mirrors.tuna.tsinghua.edu.cn/rosdistro/ros.key'
  'https://mirrors.bfsu.edu.cn/rosdistro/ros.key'
  'https://mirrors.ustc.edu.cn/rosdistro/ros.key'
)
KEY_OK=0
for url in "${KEY_URLS[@]}"; do
  if curl -fLsS --retry 2 --connect-timeout 8 --max-time 25 "$url" -o "$KEYFILE" \
       && gpg --batch --show-keys "$KEYFILE" >/dev/null 2>&1; then
    KEY_OK=1
    break
  fi
done
[[ $KEY_OK == 1 ]] || fail '无法从国内镜像下载合法的 ROS GPG 公钥（未使用 GitHub）。'
# gpg --dearmor accepts armored format; binary keyfiles are copied as-is.
KEYRING='/usr/share/keyrings/ros2-humble-cn-archive-keyring.gpg'
if grep -aq 'BEGIN PGP PUBLIC KEY BLOCK' "$KEYFILE"; then
  gpg --batch --yes --dearmor -o /tmp/ros2-humble-keyring.gpg "$KEYFILE"
  sudo install -m 0644 /tmp/ros2-humble-keyring.gpg "$KEYRING"
  rm -f /tmp/ros2-humble-keyring.gpg
else
  sudo install -m 0644 "$KEYFILE" "$KEYRING"
fi

log '配置 ROS2 镜像源（备份已有同名源配置）'
# ROS2 source files may have been created by earlier scripts. Do not modify ROS1 sources.
for old in /etc/apt/sources.list.d/ros2.list /etc/apt/sources.list.d/ros2-latest.list /etc/apt/sources.list.d/ros2.sources; do
  if [[ -e "$old" || -L "$old" ]]; then
    sudo cp -L "$old" "${old}.before-humble-cn.bak" 2>/dev/null || true
    sudo rm -f "$old"
  fi
done
printf 'deb [arch=%s signed-by=%s] %s jammy main\n' "$ARCH" "$KEYRING" "$ROS_MIRROR" | \
  sudo tee /etc/apt/sources.list.d/ros2.list >/dev/null

log '更新软件包索引并检查 Desktop 安装候选'
sudo apt-get update
CANDIDATE=$(LC_ALL=C apt-cache policy ros-humble-desktop | awk '$1 == "Candidate:" {print $2}')
[[ -n "$CANDIDATE" && "$CANDIDATE" != '(none)' ]] || fail 'APT 中找不到 ros-humble-desktop，请检查镜像是否同步以及软件源是否冲突。'
log "Desktop 候选版本：$CANDIDATE"

log '安装 ROS 2 Humble Desktop + 常用编译开发工具'
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y ros-humble-desktop python3-colcon-common-extensions python3-rosdep python3-vcstool build-essential

log '配置 bash 环境（避免重复写入）'
LINE='source /opt/ros/humble/setup.bash'
touch "$HOME/.bashrc"
if ! grep -Fxq "$LINE" "$HOME/.bashrc"; then
  printf '\n# ROS 2 Humble\n%s\n' "$LINE" >> "$HOME/.bashrc"
fi

log '检查安装结果'
[[ -f /opt/ros/humble/setup.bash ]] || fail '缺少 /opt/ros/humble/setup.bash'
[[ -x /opt/ros/humble/bin/ros2 ]] || fail '缺少 ros2 命令'
[[ -x /opt/ros/humble/lib/rviz2/rviz2 ]] || fail '未找到 rviz2 程序，桌面版可能未完整安装'
source /opt/ros/humble/setup.bash
ros2 pkg prefix rviz2 >/dev/null
printf '\n=========================================\n'
printf '  ROS 2 Humble Desktop 安装成功！\n'
printf '=========================================\n'
printf '当前发行版：%s\n' "$ROS_DISTRO"
printf '测试：source /opt/ros/humble/setup.bash\n'
printf '      ros2 run turtlesim turtlesim_node\n'
printf '      rviz2\n'
printf '建议重新打开一个终端，使 ~/.bashrc 配置生效。\n'
