#!/bin/bash
# Flash a CH32V30x target via WCH OpenOCD (WCH-LinkE), no IDE, no gdb.
# NOTE: do NOT use gdb 'load' with this openocd fork — it times out on
# keep_alive during flash erase. The 'program' command below just works.
# Usage: set ELF (and chip id if not CH32V30x), then: bash flash_openocd.sh
set -u

ELF="E:/path/to/your/project/obj/firmware.elf"
CHIP="CH32V30x"

OCDBIN="/d/MounRiver/MounRiver_Studio2/resources/app/resources/win32/components/WCH/OpenOCD/OpenOCD/bin"

"$OCDBIN/openocd.exe" -f "$OCDBIN/wch-riscv.cfg" -c "chip_id $CHIP" \
  -c "program {$ELF} verify reset exit" 2>&1 | tail -12
