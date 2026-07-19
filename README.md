# CH32V307 MRS Tools

本仓库提供一套针对 WCH CH32V307 / CH32V30x 系列 RISC-V MCU 的命令行调试工具模板，适用于 Windows + Git Bash + MounRiver Studio 2（MRS2）+ WCH-LinkE 环境。

## 目录

- `scripts/build_mrs.sh` - 命令行全量编译脚本
- `scripts/flash_openocd.sh` - OpenOCD 烧录脚本
- `scripts/catch_hardfault.gdb` - gdb 自动抓 HardFault 现场
- `scripts/ser_capture.ps1` - PowerShell 串口日志捕获与命令注入

## 目标芯片

- CH32V307 / CH32V30x
- RISC-V 核心：青稞 V4F
- ISA：rv32imacxw + ilp32
- 典型工程：无 dcache

## 1. 前置环境

- Windows
- Git Bash
- MounRiver Studio 2（MRS2）
- WCH-LinkE 调试器
- `riscv-none-embed-gcc` / `riscv-none-embed-gdb`
- `openocd.exe` 和 `wch-riscv.cfg`

> MRS2 默认路径示例：
> `D:\MounRiver\MounRiver_Studio2\resources\app\resources\win32\components\WCH`

## 2. 命令行编译

使用 `scripts/build_mrs.sh` 脚本可以脱离 IDE 进行完整构建。脚本会：

- 使用 MRS2 中的 WCH RISC-V GCC 编译器
- 自动扫描工程中的 `.c` / `.S` 文件
- 生成目标对象文件并链接成 `firmware.elf`
- 生成 `firmware.map`

### 使用方式

1. 修改脚本顶部的 `PRJ` 为你的工程根目录。
2. 根据项目实际情况调整 `INCS` 中的 include 路径。
3. 在 Git Bash 中运行：

```bash
bash scripts/build_mrs.sh
```

### 关键说明

- 编译器参数已按照 CH32V307 常见配置设置：`-march=rv32imacxw -mabi=ilp32 -Os -ffunction-sections -fdata-sections -fno-common -std=gnu99`。
- 链接时使用 `-nostartfiles -Xlinker --gc-sections --specs=nano.specs --specs=nosys.specs`。
- 脚本默认会跳过输出目录和 `.mrs` 目录中的文件。

## 3. OpenOCD 烧录

使用 `scripts/flash_openocd.sh` 进行烧录，不建议使用 gdb 的 `load` 命令。

### 使用方式

1. 修改脚本中的 `ELF` 为生成的 `firmware.elf` 路径。
2. 根据目标芯片修改 `CHIP`。
3. 运行：

```bash
bash scripts/flash_openocd.sh
```

### 重要提示

- 该 WCH OpenOCD 分支在 gdb `load` 时容易出现超时断连问题。
- 推荐使用 `program` 方式直接烧录。

## 4. gdb HardFault 定位

`catch_hardfault.gdb` 可自动 attach 到 OpenOCD 并捕获 `HardFault_Handler` 现场。

### 使用方式

1. 先启动 OpenOCD gdb server：

```bash
openocd -f <OpenOCD目录>/wch-riscv.cfg -c "chip_id CH32V30x"
```

2. 运行 gdb 脚本：

```bash
riscv-none-embed-gdb -q -batch -x scripts/catch_hardfault.gdb <elf路径>
```

### 诊断信息

- `mepc`：故障指令地址
- `mcause`：异常原因（常见 4/5 为非对齐访问、2 为非法指令）
- `mtval`：访问地址

## 5. 串口日志捕获与命令注入

`ser_capture.ps1` 是一个 PowerShell 串口监听脚本，可把串口输出写入 `ser.log`，并将 `cmd.txt` 中追加的新内容发送到设备。

### 使用方式

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/ser_capture.ps1
```

向设备发送命令时：

```powershell
Add-Content scripts\cmd.txt "help`r`n"
```

### 注意事项

- `cmd.txt` 必须使用追加方式写入，不能覆盖。
- 重置命令缓存时请停止脚本并删除 `cmd.txt`。
- 若串口被占用，请先关闭其他串口监视工具或杀掉旧的 `ser_capture.ps1` 进程。

## 6. 适用场景

- CH32V307 工程命令行编译
- WCH OpenOCD 烧录脚本
- gdb 远程调试与 HardFault 定位
- Windows 串口日志自动化捕获

## 7. 其他说明

本仓库中的脚本为模板，使用前请根据实际工程路径和 MCU 型号进行必要修改。