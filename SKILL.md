---
name: ch32v307-mrs-tools
description: 在 Windows 上对 CH32V307（WCH RISC-V MCU）工程进行命令行编译、OpenOCD 烧录、gdb 在线调试（含 HardFault 定位）和串口自动化收发。当用户要求编译/烧录/调试 CH32V307 或 CH32V 系列 RISC-V 工程、抓取串口日志、自动执行串口命令、定位死机/HardFault 问题时使用。工具链为 MounRiver Studio 2 + WCH-LinkE。
---

# CH32V307 通用调试工具链（编译 / 烧录 / gdb / 串口）

适用环境：Windows + Git Bash + MounRiver Studio 2（MRS2）+ WCH-LinkE。
目标芯片：CH32V307（青稞 V4F 内核，rv32imacxw/ilp32，无 dcache）。
配套脚本在 `scripts/` 目录，均为模板，换工程时按注释改顶部变量即可。

## 1. 工具链路径（MRS2 默认安装位置）

```
GCC     : D:\MounRiver\MounRiver_Studio2\resources\app\resources\win32\components\WCH\Toolchain\RISC-V Embedded GCC\bin\riscv-none-embed-gcc-8.2.0.exe
GDB     : 同目录 riscv-none-embed-gdb.exe
SIZE    : 同目录 riscv-none-embed-size.exe
OpenOCD : D:\MounRiver\MounRiver_Studio2\resources\app\resources\win32\components\WCH\OpenOCD\OpenOCD\bin\openocd.exe
配置    : 同目录 wch-riscv.cfg
```

Git Bash 里对应 `/d/MounRiver/...`。MRS2 装在其他盘时先 `ls /d/MounRiver` 确认。
MRS2 还带有 GCC12/GCC15 子目录，工程用哪个版本以 .cproject 为准。

## 2. 命令行全量编译

模板脚本 `scripts/build_mrs.sh`。原理：脱离 IDE，用 MRS2 同款 gcc 复刻托管构建——

- 关键 flags（CH32V307 固定）：`-march=rv32imacxw -mabi=ilp32 -msmall-data-limit=8 -msave-restore -Os -ffunction-sections -fdata-sections -fno-common -std=gnu99`；
- include 路径与宏要和工程 `.cproject` 里的 managed build 配置对齐（脚本里以注释标出常见 RT-Thread 模板工程的集合，按实际工程增删）；
- 用 `find` 自动收集工程下全部 `.c/.S`（排除 obj/.mrs 等输出目录和多余的启动汇编），**新增源文件不用改脚本**；
- 链接用工程自带 `Ld/Link.ld` + `-nostartfiles -Xlinker --gc-sections --specs=nano.specs --specs=nosys.specs`。

用法：改脚本顶部 `PRJ` 为工程绝对路径，`bash build_mrs.sh`，失败看 `/tmp` 下的日志。

## 3. OpenOCD 烧录（不要用 gdb load）

模板脚本 `scripts/flash_openocd.sh`：

```bash
openocd -f <OpenOCD目录>/wch-riscv.cfg -c "chip_id CH32V30x" \
        -c "program <elf路径> verify reset exit"
```

**坑：这个 WCH OpenOCD 分支在 gdb `load` 擦写 flash 时会 `keep_alive() was not invoked` 超时断连（gdb 端报 `inferior_thread(): Assertion 'tp' failed`）。烧录一律用 `program` 方式；gdb 只用于 attach / 断点 / 回溯。**

其他芯片型号换 `-c "chip_id XXXX"`（如 CH32V203/CH32V303 等，以 MRS2 里能选的型号为准）。

## 4. gdb 在线调试与 HardFault 定位

先起 OpenOCD gdb server（后台常驻）：

```bash
openocd -f <OpenOCD目录>/wch-riscv.cfg -c "chip_id CH32V30x"   # 默认监听 3333
```

再挂 gdb，脚本 `scripts/catch_hardfault.gdb` 会在 HardFault 入口自动抓现场并脱离：

```bash
riscv-none-embed-gdb -q -batch -x scripts/catch_hardfault.gdb <elf>
```

抓到的关键寄存器怎么读：

- `mepc`：出错指令地址，`x/6i $mepc` 反汇编直接看到出错的那条指令；
- `mcause`：异常原因。常见值：**4 = 非对齐加载，5 = 非对齐存储**，2 = 非法指令；
- `mtval`：触发异常的访问地址。`mcause=4/5` 且 `mtval % 4 != 0` 就是非对齐访问实锤；
- `bt`：调用栈（工程要带 `-g` 编译）。

**青稞 V4 的非对齐陷阱（本芯片最常见死机原因之一）**：内核不允许非对齐字访问。典型踩法——按指针强转去读串行字节流里的多字节字段（网络报文、协议头、 packed 文件格式等），编译器把字段访问优化成一条 `lw`，地址却不是 4 的倍数。解法：这类结构体一律 `__attribute__((packed))`，或用 `memcpy` 拷贝到对齐缓冲再读。

**WCH 模板工程的一个坑**：默认 `HardFault_Handler` 打印一行后直接返回，不停机——所以会反复刷 `hardfult` 而不是停住，看到刷屏即知有异常，用上面的 gdb 脚本抓第一现场。

其他常用把戏：

- `break <函数名>` + `commands` 批量采寄存器，免交互；
- `monitor reset` / `monitor halt` 远程复位、暂停；
- gdb attach 不影响目标运行，抓偶发问题比复位重来有效。

## 5. 串口自动化（日志捕获 + 命令注入）

`scripts/ser_capture.ps1`（PowerShell）：打开串口（默认 COM4@115200，顶部变量可改），收到的数据持续写入 `ser.log`；同时监视 `cmd.txt`，**文件有新增内容就发给串口**（按文件长度做增量偏移跟踪）。

```bash
# 后台起捕获
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/ser_capture.ps1 &
# 发命令（只能 >> 追加！覆盖写会让新内容比偏移短，永远发不出去）
printf 'help\r\n' >> cmd.txt
# 看回显
tail -20 ser.log
```

注意事项：

- **只追加、不覆盖** `cmd.txt`；要重置就连捕获进程一起重启（偏移归零）；
- 串口被占用（IDE 的串口监视器/前一个僵尸脚本）会报 `UnauthorizedAccessException`。先断开 IDE 串口监视；清僵尸脚本：
  `Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | ? {$_.CommandLine -like '*ser_capture.ps1*'} | % {Stop-Process -Id $_.ProcessId -Force}`
  （查询自身的命令行也含关键字，注意排除自身。）
- 僵尸进程还会**锁住日志文件**，症状是新实例活着但日志 0 字节——同上清掉即可。
