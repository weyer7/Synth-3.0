## SRAM
This directory contains the files relating to NEBULA FFRAM.


### module heirarchy:
```
ffram_WB_Wrapper.sv <<< (1) WRAPPER
└─ ffram.v          <<< (2) FFRAM MODULE
```
1. This module wraps the flip-flop RAM macro for NEBULA. Currently, it is being used in place of SRAM in NEBULA as there were some major issues found with the SRAM macros during STARS 2025
2. This is a simple flip-flop memory array module. No GDS is generated for the FFRAM, and as a result, this will be placed and routed as a part of the user_project_wrapper.

### Other files
N/A

### Credit to Alex Weyer, Summer 2026