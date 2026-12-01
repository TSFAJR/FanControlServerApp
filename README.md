# FanControlServer

在 Web 界面查看 NAS 硬盘温度与风扇转速，按温度曲线自动调速，也可以手动设置 PWM。本仓库提供群晖 DSM 独立部署脚本，并支持飞牛 fnOS 打包。

## 界面预览

![主界面：温度、硬盘详情和风扇转速](docs/images/dashboard.jpg)

![风扇设置：温度与 PWM 调速曲线](docs/images/fan-curve.jpg)

![系统设置：排除硬盘](docs/images/disk-exclusion.jpg)

## 使用方法

- **配置温控**：点击风扇卡片的齿轮，选择温度源并编辑调速曲线。可为每个风扇设置过热阈值和温度源失效策略。
- **排除硬盘**：在「系统设置 → 排除硬盘」勾选硬盘，点击「应用并保存更改」。被排除的硬盘仍显示温度，可单独选作温度源，且会从「硬盘平均」「硬盘最大」和「全部最大」中移除。新识别的硬盘默认参与汇总。
- **查看趋势与更新**：在「历史曲线」查看温度、PWM 和转速变化。顶部「检查更新」读取本仓库的正式 Release。[发布记录](https://github.com/TSFAJR/FanControlServerApp/releases)

## 群晖 DSM 部署

部署脚本适用于可加载 `it87` 驱动、使用 `it8772/pwm3` 控制机箱风扇的 x86-64 DSM 主机。先确认该通道由本应用独占，并将 Web 服务限制在可信局域网内。

在 Linux 构建机上准备 Node.js 24 和 Go 1.26，进入仓库根目录运行：

```sh
mkdir -p stage
(cd frontend && npm ci && npm run build)
version=$(awk '/^version[[:space:]]*=/ { print $NF; exit }' manifest)
(cd backend && CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -trimpath \
  -ldflags "-X fancontrolserver/internal/version.Version=$version" \
  -o ../stage/fancontrolserver .)
cp deploy/dsm/*.sh stage/
```

将 `stage/` 上传到 DSM。用 NAS 的局域网 IP 替换示例地址，然后在 DSM 上首次安装并启动：

```sh
NAS_IP=192.168.1.10
sudo /sbin/modprobe it87
sudo sh /path/to/stage/install.sh /path/to/stage
sudo env service_bind="$NAS_IP" /volume1/docker/fancontrolserver/start.sh
sudo env service_bind="$NAS_IP" /volume1/docker/fancontrolserver/status.sh
```

浏览器访问 `http://<NAS_IP>:19527/app/FanControlServer/`。如需开机启动，在 DSM 任务计划中以 root 运行上面的启动命令，并填入实际 IP。服务退出后，监督脚本会将 PWM 控制交回 BIOS。

已有部署升级时，先使用安装目录中的 `stop.sh` 停止服务，备份二进制和 `etc/config.json`，再替换二进制并重新启动。安装脚本会初始化配置，适用于首次安装。

## 飞牛 fnOS 打包

安装 `fnpack` 后运行 `bash scripts/build.sh`，或在 Windows PowerShell 运行 `.\scripts\build.ps1`，在 `dist/` 中获取 `.fpk`。

本项目基于 [guan-ry/FanControlServerApp](https://github.com/guan-ry/FanControlServerApp)，使用 [MIT 许可证](LICENSE)。
