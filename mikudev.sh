#!/usr/bin/env bash
# Run as a normal user. Only package and toolchain installation use sudo.
set -uo pipefail
cd -- "$(dirname -- "$0")" || exit 1
source scripts/board.sh
export TOOLCHAIN="${TOOLCHAIN:-/opt/arm-gnu-toolchain}"
export PATH="$TOOLCHAIN/bin:/usr/sbin:/sbin:$PATH"
cyan= green= yellow= red= reset=
if [[ -t 1 && ${TERM:-} != dumb && ! -v NO_COLOR ]]; then
    cyan=$'\e[1;36m'
    green=$'\e[1;32m'
    yellow=$'\e[1;33m'
    red=$'\e[1;31m'
    reset=$'\e[0m'
fi
arm=$TOOLCHAIN
cc=$arm/bin/${CROSS_PREFIX}gcc
archive=arm-gnu-toolchain-15.2.rel1-x86_64-arm-none-linux-gnueabihf.tar.xz
packages=(build-essential git bc bison flex libssl-dev libncurses-dev
 python3 python3-setuptools python3-pyelftools swig device-tree-compiler
 libgnutls28-dev rsync cpio unzip wget file patch gzip bzip2 xz-utils perl
 fakeroot kmod fdisk e2fsprogs gawk make tar ca-certificates)
missing_packages() {
    missing=()
    local pkg
    for pkg in "${packages[@]}"; do
        dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q "ok installed" || missing+=("$pkg")
    done
}

compiler_ok() {
    [[ -x $cc && $("$cc" -dumpfullversion) == 15.2.* ]] &&
        echo 'int main(void){return 0;}' | "$cc" -x c - -o /dev/null
}

check_env() {
    local rc=0 part
    echo "系统 $(uname -sm)  CPU $(nproc) 核  项目 $PWD"
    df -h . | tail -1
    missing_packages
    if (( ${#missing[@]} )); then
        echo "${red}缺少构建软件包${reset}：${missing[*]}"
        rc=1
    else
        echo "$green[通过]$reset Ubuntu 编译依赖"
    fi
    if compiler_ok; then
        echo "$green[通过]$reset $("$cc" -dumpmachine) GCC $("$cc" -dumpfullversion) 编译链接"
    else
        echo "$red[缺失或异常]$reset $cc"
        rc=1
    fi
    local expected current
    for part in linux_mainline uboot-mainline buildroot wireless-regdb; do
        expected=$(git rev-parse ":third_party/$part") || return 1
        if [[ ! -e third_party/$part/.git ]]; then
            echo "$yellow[待初始化]$reset $part，请执行 make sources"
        elif current=$(git -C "third_party/$part" rev-parse HEAD) && [[ $expected == "$current" ]]; then
            echo "$green[已就绪]$reset third_party/$part @ ${current:0:8}"
        else
            echo "$yellow[版本不匹配]$reset $part，请检查本地改动后执行 make sources"
            rc=1
        fi
    done
    for part in libelf-dev python3-dev; do
        dpkg-query -W -f='${Status}' "$part" 2>/dev/null | grep -q "ok installed" || echo "$yellow[可选]$reset $part（当前配置可跳过）"
    done
    command -v uuu >/dev/null && echo "$green[已安装]$reset UUU" || echo "$yellow[可选]$reset USB 下载需安装 uuu"
    if command -v clangd >/dev/null || compgen -G "$HOME/.vscode-server/data/User/globalStorage/llvm-vs-code-extensions.vscode-clangd/install/*/*/bin/clangd" >/dev/null; then
        echo "$green[已就绪]${reset} clangd"
    else
        echo "$yellow[可选]${reset} 请在 WSL 中安装 VS Code clangd 扩展或 clangd 软件包"
    fi
    return "$rc"
}

confirm() {
    local answer
    read -rp "$1 [y/N] " answer && [[ $answer == y || $answer == Y ]]
}

install_env() (
    set -e
    missing_packages
    command -v uuu >/dev/null || missing+=(uuu)
    command -v lsusb >/dev/null || missing+=(usbutils)
    if (( ${#missing[@]} )); then
        echo "待安装：${missing[*]}"
        confirm '使用 sudo apt-get 安装以上软件包？' || exit 0
        sudo apt-get update
        sudo apt-get install -y "${missing[@]}"
    fi
    if ! compiler_ok; then
        if [[ -e $arm || -L $arm ]]; then
            echo "$arm 已存在但检测失败，保留原目录，请检查编译器。"
            exit 1
        fi
        file=${ARM_ARCHIVE:-$PWD/$archive}
        if [[ ! -f $file ]]; then
            echo "请准备 Arm GNU 15.2.Rel1 官方压缩包 $archive"
            read -rp '本地压缩包绝对路径：' file
        fi
        [[ -f $file ]] || { echo '压缩包不存在'; exit 1; }
        confirm "确认压缩包来源可信并安装到 $arm？" || exit 0
        tmp=$(mktemp -d)
        trap 'rm -rf "$tmp"' EXIT
        tar -xJf "$file" --strip-components=1 -C "$tmp"
        test -x "$tmp/bin/arm-none-linux-gnueabihf-gcc"
        sudo mkdir "$arm"
        sudo cp -a --no-preserve=ownership "$tmp/." "$arm/"
        compiler_ok
    fi
    echo '安装完成，重新检查环境。'
    check_env
)

verify_image() (
    set -e
    cd "$OUT"
    sha256sum -c mikudev.img.sha256
    sfdisk --verify mikudev.img
    tmp=$(mktemp -d .verify.XXXXXX)
    trap 'rm -rf "$tmp"' EXIT
    dd if=mikudev.img of="$tmp/boot" bs=1M skip=16 count=64 status=none
    dd if=mikudev.img of="$tmp/root" bs=1M skip=80 count=128 status=none
    e2fsck -fn "$tmp/boot"
    e2fsck -fn "$tmp/root"
    cmp -n "$(stat -c %s "$UBOOT_IMAGE")" -i 0:1024 "$UBOOT_IMAGE" mikudev.img
    for f in zImage "$DTS_NAME.dtb"; do
        debugfs -R "dump /$f $tmp/$f" "$tmp/boot"
        cmp "$f" "$tmp/$f"
    done
    debugfs -R 'stat /sbin/init' "$tmp/root" | grep 'Inode:'
    echo '镜像、分区和启动文件检查通过。'
)

usb_detect() {
    if ! command -v uuu >/dev/null; then
        echo '缺少 uuu，请使用菜单 2 安装。'
        command -v lsusb >/dev/null && lsusb
        return 1
    fi
    echo '请切换至 USB SDP 模式并连接 OTG。WSL 需先接入 USB 设备。'
    uuu -lsusb
}

usb_download() (
    set -e
    usb_detect
    echo '将 AES U-Boot 加载到 RAM，可能将 eMMC 映射为 USB 磁盘。不会写入 IMG。'
    confirm '已核对板型、DDR 和 USB 设备，继续下载？' || exit 0
    make usb
    echo '请检查串口及 USB 磁盘。整盘写入步骤见 README.md。'
)

run_task() {
    local driver
    case "$1" in
        1|check) check_env ;;
        2|install) install_env ;;
        3|sources) make sources ;;
        4|linux) make linux ;;
        5|dts) make dts ;;
        6|uboot) make uboot ;;
        7|rootfs) make rootfs ;;
        8|img) make img && verify_image ;;
        9|verify) verify_image ;;
        10|detect) usb_detect ;;
        11|usb) usb_download ;;
        12|module)
            driver=${2:-}
            if [[ -z $driver ]]; then
                read -rp '驱动目录（例如 drivers/01_hello）：' driver || return 1
            fi
            [[ -f $driver/Makefile && $driver =~ ^drivers/[a-zA-Z0-9_./-]+$ && $driver != *..* ]] ||
                { echo '请选择 drivers 下含 Makefile 的目录。'; return 1; }
            make module DRIVER="$driver" ;;
        13|clangd) make clangd ;;
        14|app)
            local app=${2:-}
            if [[ -z $app ]]; then
                read -rp '应用目录（回车默认 apps/01_hello）：' app || return 1
                app=${app:-apps/01_hello}
            fi
            [[ $app =~ ^apps/[a-zA-Z0-9_-]+$ && -d $app ]] ||
                { echo '请选择 apps 下的应用目录。'; return 1; }
            make app APP="$app" ;;
        *) echo '无效选项。'; return 2 ;;
    esac
}

if (( $# )); then
    run_task "$@"
    exit $?
fi
while true; do
    cat <<MENU

  ${cyan}MikuDev OS  /  $BOARD${reset}
  ──────────────────────────────────────────────
  ${cyan}环境与源码${reset}
   1  环境检测              2  安装依赖与工具链
   3  同步 Git 子模块
  ${green}系统构建${reset}
   4  Linux 内核与模块      5  设备树 DTB
   6  U-Boot                7  Buildroot
   8  完整编译并校验 IMG    9  校验已有镜像
  ${yellow}设备下载${reset}
  10  检测 USB 设备        11  UUU 下载到 RAM
  ${cyan}开发与调试${reset}
  12  编译内核驱动         13  更新 clangd 索引
  14  编译用户态应用        0  退出
MENU
    read -rp "${cyan}选择 > ${reset}" choice || break
    [[ $choice == 0 ]] && break
    run_task "$choice"
    rc=$?
    if (( rc )); then echo "${red}操作未通过（$rc），请查看上面的提示。${reset}"; fi
done
