#!/bin/bash
# Generic MRS2 command-line full build for a CH32V307 project.
# Mirrors the MounRiver Studio managed build without opening the IDE.
# Usage: set PRJ to your project root, adjust INCS to the project's
# .cproject include list, then: bash build_mrs.sh
set -u

# ---- adjust these two for your project ----
PRJ="E:/path/to/your/project"
INCS="-I\"$PRJ/Debug\" -I\"$PRJ/Core\" -I\"$PRJ/User\" -I\"$PRJ/Peripheral/inc\" -I\"$PRJ/drivers\" -I\"$PRJ/rtthread/include\" -I\"$PRJ/rtthread/include/libc\" -I\"$PRJ/rtthread/libcpu/risc-v\" -I\"$PRJ/rtthread/libcpu/risc-v/common\" -I\"$PRJ/rtthread/libcpu/risc-v/SW_Handler\" -I\"$PRJ/rtthread/src\" -I\"$PRJ/rtthread\" -I\"$PRJ/rtthread/components/drivers/include\" -I\"$PRJ/rtthread/components/drivers/misc\" -I\"$PRJ/rtthread/components/drivers/serial\" -I\"$PRJ/rtthread/components/finsh\""
# -------------------------------------------

MRS="/d/MounRiver/MounRiver_Studio2/resources/app/resources/win32/components/WCH"
GCC="$MRS/Toolchain/RISC-V Embedded GCC/bin/riscv-none-embed-gcc-8.2.0.exe"
OUT="$PRJ/obj_cmdline"
LOG=/tmp/mrs_build.log
: > "$LOG"

CFLAGS="-march=rv32imacxw -mabi=ilp32 -msmall-data-limit=8 -msave-restore -fmax-errors=20 -Os -fmessage-length=0 -fsigned-char -ffunction-sections -fdata-sections -fno-common -Wunused -Wuninitialized -g -std=gnu99"

rm -rf "$OUT"; mkdir -p "$OUT"

# collect all sources; skip output dirs and the unused second startup file
mapfile -t SRCS < <(cd "$PRJ" && find . \( -name obj -o -name obj_cmdline -o -name .mrs \) -prune -o \( -name "*.c" -o -name "*.S" \) -print | sort)

echo "=== source count: ${#SRCS[@]}" | tee -a "$LOG"
FAIL=0
OBJS=()
for src in "${SRCS[@]}"; do
    obj="$OUT/${src#./}.o"
    mkdir -p "$(dirname "$obj")"
    if ! eval "\"$GCC\" $CFLAGS $INCS -c -o \"$obj\" \"$PRJ/${src#./}\"" >> "$LOG" 2>&1; then
        echo "=== FAIL: $src" | tee -a "$LOG"
        FAIL=1
        break
    fi
    OBJS+=("$obj")
done

if [ "$FAIL" = "0" ]; then
    echo "=== all compiled, linking..." | tee -a "$LOG"
    LINKCMD="\"$GCC\" -march=rv32imacxw -mabi=ilp32 -msmall-data-limit=8 -msave-restore -Os -fmessage-length=0 -fsigned-char -ffunction-sections -fdata-sections -fno-common -g -T \"$PRJ/Ld/Link.ld\" -nostartfiles -Xlinker --gc-sections -Wl,-Map,\"$OUT/firmware.map\" --specs=nano.specs --specs=nosys.specs -o \"$OUT/firmware.elf\""
    for o in "${OBJS[@]}"; do LINKCMD="$LINKCMD \"$o\""; done
    if eval "$LINKCMD" >> "$LOG" 2>&1; then
        echo "=== LINK OK -> $OUT/firmware.elf" | tee -a "$LOG"
        "$MRS/Toolchain/RISC-V Embedded GCC/bin/riscv-none-embed-size.exe" "$OUT/firmware.elf" | tee -a "$LOG"
    else
        echo "=== LINK FAIL" | tee -a "$LOG"
    fi
fi
echo "=== done, log: $LOG"
