# MikuDev OS 开发入口

在 WSL 打开顶层仓库。所有 Git、Make 和菜单命令都在这里执行。

~~~bash
cd ~/mikudev_os
code .
make boards
git submodule status
./mikudev.sh check
~~~

## 1. 准备依赖

现有工作区已保留 Arm GNU 15.2.Rel1、四个子模块和 out/dl 下载缓存。不必重复克隆。新机器按 [英文构建指南](../README.md) 安装工具链和依赖，执行 make sources 初始化子模块。使用 SD 卡时可以跳过 UUU。

## 2. 编译与验证

~~~bash
make BOARD=imx6ull img JOBS=8
./mikudev.sh verify
make clangd JOBS=8
~~~

默认目标是 imx6ull。也可运行 ./mikudev.sh，菜单 8 完整编译并校验，13 生成 clangd 的编译数据库。主镜像是 out/imx6ull/mikudev.img。不要复用归档中的旧构建目录。

## 3. 开始适配

先在 docs/boards/ 下记录开发板型号、DDR、供电、UART、SD 和 eMMC 接线。bsp/imx6ull/ 目前为 Alpha/AES 基线，未验证百问网 PRO 实板。对照原理图和原厂设备树确认硬件。补丁放在 uboot/，设备树在 dts/，内核和 Buildroot 配置在 configs/。同目录 board.conf 记录编译参数。先从备用 SD 卡验证串口启动，不要直接覆盖 eMMC。镜像默认 root 空密码，仅在隔离环境使用。

## 4. 自己编写代码

~~~bash
make module DRIVER=drivers/01_hello
make app APP=apps/01_hello
~~~

在 drivers/01_hello/hello.c 写模块，在 apps/01_hello/main.c 写测试程序。模块输出 drivers/01_hello/hello.ko，应用输出 out/imx6ull/apps/01_hello。练习程序不会自动进入镜像。

根目录 configs/ 保存共享配置，tools/ 预留给跨平台工具，base/overlay/ 预留给系统文件，目前未接入 Buildroot。新增芯片时创建 bsp/芯片名/，沿用顶层 third_party/。不同架构的工具链、启动流程和镜像布局需要单独适配。

## 5. 管理版本

顶层仓库记录四个子模块的提交。修改板级代码请编辑 bsp/，不要直接修改 third_party/。新仓库需要自己的远程地址，旧的 IMX6 仓库继续独立保留。
