## Wishbone Manager
This directory contains the files relating to NEBULA Wishbone manager.


### module hierarchy:
```
team_##_Wrapper.sv
└─ team_##_WB.v
   └─ team_##.sv
      ├─ <top-level>.sv     <<< (1) TEAM ## TOP
      └─ wishbone_manager.sv    <<< (2) MANAGER

OR

team_##_Wrapper.sv
└─ team_##_WB.v
   └─ team_##.sv
      └─ <top-level>.sv     <<< (1) TEAM ## TOP
         ├─ <src/file 1>
         ...
         ├─ <src/file n>
         └─ wishbone_manager.sv <<< (2) MANAGER
```

### Diagrams
<p align="left">
  <img src="../../../docs/images/team_structure_manager2.png" alt="User Project Wrapper Macro Floorplan" width="400"/>
  &nbsp;&nbsp;&nbsp;&nbsp;
  <img src="../../../docs/images/team_structure_manager1.png" alt="User Project Wrapper Macro Floorplan" width="400"/>
</p>

1. This is the team's top-level module that includes all logic within their project. For a CPU, this includes the datapath, caches, MMIO, and any other peripherals. THIS MUST NOT CONTAIN MEMORY, as it is inefficient for each team to contain separate memory. As a result, NEBULA uses a single shared memory block accessible over the Wishbone interface.
2. This module has been provided to make Wishbone master integration easier for teams using SRAM or the standalone Wishbone master ports. This module can be instantiated anywhere below team_##.sv (see [NEBULA hierarchy](../../../docs/NEBULA.md)).
### Other files
N/A

### Credit to Alex Weyer, Summer 2026