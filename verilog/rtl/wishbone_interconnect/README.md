## Wishbone Interconnect
This directory contains the files relating to the NEBULA Wishbone interconnect.


### module heirarchy:
```
├─ wishbone_arbitrator.sv   <<< (1) ARBITRATOR
└─ wishbone_decoder.sv      <<< (2) DECODER
```
1. This module allows multiple masters to be active on the wishbone bus within NEBULA. It allows multiple masters to communicate with each other with flattened busses as well as muxing to a single slave interface. This is not strictly necessary without team projects as managers, but should be left in to support this feature.
2. This module is what controlls the address space muxing within NEBULA. This includes defining the address space for the Logic Analyzer, GPIO, SRAM (or FF ram), and team projects.

### Other files
N/A

### Credit to Alex Weyer, Summer 2026