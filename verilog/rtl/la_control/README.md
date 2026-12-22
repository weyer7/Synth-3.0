## Logic Analyzer Control
This directory contains the files relating to NEBULA Logic Analyzer control.


### module heirarchy:
```
la_control_Wrapper.sv   <<< (1) WRAPPER
└─ la_control_WB.sv     <<< (2) WISHBONE WRAPPER
   └─ la_control.sv     <<< (3) LOGIC ANALYZER CONTROL MODULE
```
1. This is a simple wrapper that goes around the wishbone wrapper.
2. This module wraps the Logic Analyzer control module and connects it to a wishbone interface partially defined by la_control.yml. This file will not be auto-generated again until it is deleted. `make bus-wrap-generate` will re-generate this module. NOTE: a [makefile patch](Makefile) has been added to address the following: Even though this file looks fully-generated, IT IS NOT! Please take care to ensure the necessary modifications are made if this needs to be re-generated. `WB_AW` must be set to 32 to ensure the address space is correct. By default, this is set to 16 after generation. Parameters also do not get integrated automatically, so these must be manually added. Additionally, make sure `LA_SEL_VAL_REG_OFFSET` is set to the correct 32 bit address. Just like the wishbone address width above, these default to 16 bits after generation.
3. The Logic Analyzer control module itself. All this does is muxes the Logic Analyzer pins between each team project in NEBULA.

### Other files
Makefile: Some targets here are called by the [main Makefile](../Makefile). Don't worry about this one.

### Credit to Alex Weyer, Summer 2026