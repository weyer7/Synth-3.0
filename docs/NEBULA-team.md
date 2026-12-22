# Nebula Architectural Documentation
Work In Progress

## Team Project Module Hierarchy
```
team_##_Wrapper.sv              <<< (1) WRAPPER
└─ team_##_WB.v                 <<< (2) WISHBINE WRAPPER
   └─ team_##.sv                <<< (3) TEAM TOP-LEVEL
      └─ src/<team ## top.sv    <<< (4) TEAM ## TOP (within src directory)
         ├─ src/<file 1>.sv     <<< (5) TEAM SOURCE FILE
         ...
         └─ src/<file n>.sv
```

## Diagram
<p align="left">
  <img src="images/team_structure.png" alt="User Project Wrapper Macro Floorplan" width="400"/>
</p>


Teams using master Wishbone ports must follow a slightly different heirarchy. Read the [Wishbone manager readme](../verilog/rtl/wishbone_manager/README.md) for more info.
Also see the [Wishbone readme](Wishbone.md#How-to-Interface) to see how to include the master ports and add slave registers.
1. This is the highest module for your team. This wraps your entire team's project including the Wishbone interface. DO NOT MODIFY!
2. This is an auto-generated wrapper that connects your team's project to the NEBULA Wisbone interface. Read your team_##.yml config file to understand how to modify this. Talk to your PM if you believe this is necessary.
3. This is the highest file in the hierarchy that your team is responsable for. Your team must wire up your top-level source file to this module which allows you to choose how the chip's pins will behave.
4. This is your top file within your "src" directory. This module should contain all of your submodules wired up.
5. As stated above, these modules should all be wired up into your team's top src file.

### Credit to Alex Weyer, Summer 2026