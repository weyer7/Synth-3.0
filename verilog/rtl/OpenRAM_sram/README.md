## SRAM
This directory contains the files relating to NEBULA OpenRAM SRAM. THESE MACROS HAVE BEEN TESTED AND ARE NON-FUNCTIONAL!!!


### module heirarchy:
```
sram_WB_Wrapper.sv                      <<< (1) WRAPPER
└─ sky130_sram_#kbyte_1r1w_32x####.sv   <<< (2) SRAM VERILOG MODEL
```
1. This module wraps the SRAM macro for NEBULA. During RTL development, the verilog model us used. Currently, it is commented out as there were some major issues found with the SRAM macros during STARS 2025
2. These files are the verilog models used for rtl simulation and to blackbox the SRAM macros during NEBULA hardening. These were both generated with [OpenRAM](https://github.com/VLSIDA/OpenRAM) in Summer 2025. We found major issues with these macros (located in the [GDS directory](../../../gds)) which forced me to modify the SRAM standard cells to allow the chip to be manufactured. Do not use OpenRAM unless they fix issues with Sky130A PDK.

### Other files
sram_for_FPGA.v: This can be used by teams to test their master Wishbone interface with simulated SRAM. Using this is fairly straightforward.

### Credit to Alex Weyer, Summer 2026