# Attach to the target and capture the HardFault context automatically.
# Prereq: openocd gdb server running on :3333
#   openocd -f <ocd>/wch-riscv.cfg -c "chip_id CH32V30x"
# Then:
#   riscv-none-embed-gdb -q -batch -x catch_hardfault.gdb <elf>
#
# Reading the dump:
#   mepc   = faulting instruction (x/6i $mepc disassembles around it)
#   mcause = 4 misaligned load, 5 misaligned store, 2 illegal instruction
#   mtval  = faulting address (mtval % 4 != 0 confirms misalignment)
set remotetimeout 10
target extended-remote localhost:3333
break HardFault_Handler
commands
silent
printf "=== HardFault hit ===\n"
bt
info registers mepc mcause mtval ra sp
x/6i $mepc
detach
quit
end
continue
