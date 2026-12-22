# Nebula Architectural Documentation
Work In Progress

## Chip Hierarchy
```
├ └ ─ │

instance name (instance)

uut (caravel)                                           <<< (1) CHIP TOP
└─ chip_core (caravel_core)
   └─ mprj (user_project_wrapper)                       <<< (2) PROJECT TOP
      └─ mprj (nebula)                                  <<< (3) NEBULA TOP
         ├─ designs_sync_rst (async_reset_sync)         <<< (4) RESET SYNCHRONIZER
         ├─ gpio_control_wrapper (gpio_control_Wrapper) <<< (5) GPIO CONTROL
         ├─ la_control_wrapper (la_control_Wrapper)     <<< (6) LOGIC ANALYZER CONTROL
         ├─ sram (CF_SRAM_1024x32_wb_wrapper)           <<< (7) SRAM
         ├─ ffram (ffram_WB_Wrapper)                    <<< (8) FFRAM (not connected)
         ├─ wb_arbitrator (wishbone_arbitrator)         <<< (9) WISHBONE ARBITRATOR
         ├─ wb_decoder (wishbone_decoder)               <<< (10) WISHBONE DECODER
         ├─ team_00_Wrapper (team_00_Wrapper)           <<< (11) SAMPLE PROJECT
         ├─ team_01_Wrapper (team_01_Wrapper)           <<< (12) DFT TESTER
         ├─ team_02_Wrapper (team_02_Wrapper)           <<< (13) FIRST TEAM PROJECT
         ├─ team_03_Wrapper (team_03_Wrapper)           <<< (14) FIRST WISHBONE MANAGER PROJECT / TEAM USING SRAM (for this example)
         ...
         └─ team_##_Wrapper (team_##_Wrapper)           <<< (15) LAST TEAM PROJECT
```
1. This is the top of the entire caravel chip. This includes both the management core and the user project. Everything at this level is ChipFoundry IP. Read ChipFoundry's Caravel documentation for more info.
2. This is the top of the caravel project. This is the top-level that integrators are responsible for hardening. Everything in NEBULA is hardened into this macro.
3. [This](../verilog/rtl/nebula.v) is the custom chip architecture developed by Purdue for STARS. It involves some control circuitry to allow designs to communicate to each other and the management core, and is where all team's macros are wired up to.
4. This small module synchronizes the chip's async active-low reset to give more release/recovery slack to all FFs within NEBULA. The code is located at the bottom of [nebula.v](../verilog/rtl/nebula.v)
5. [This section](../verilog/rtl/gpio_control) handles GPIO muxing between team projects. This is controlled via the wishbone wrapper which can be written to in each team's C file. You can find the [gpio control documentation here](../verilog/rtl/gpio_control/README.md).
6. [This part](../verilog/rtl/la_control) muxes the logic analyzers from all team projects to the CPU. This is controlled via the wishbone wrapper which can be written to in each team's C file. You can find the [logic analyzer control documentation here](../verilog/rtl/la_control/README.md).
7. Right now, NEBULA uses a commercial SRAM based RAM for memory. The SRAM wrapper is [located here](../verilog/rtl/commercial_sram/CF_SRAM_1024x32_wb_wrapper.v). You can find the [SRAM documentation here](../docs/commercial_sram/README.md).
8. Previously, NEBULA used flip-flop based RAM for memory. This uses the same reserved address space as the SRAM, and had replaced it temporarily as there were major problems with the OpenRAM SRAM macros. You can find the [FFRAM documentation here](../verilog/rtl/ffram/README.md). It is no longer used as the commercial SRAM presumably won't have issues.
9. [This module](../verilog/rtl/wishbone_interconnect/wishbone_arbitrator.sv) is a fixed-priority Wishbone bus arbitrator that multiplexes access from multiple Wishbone managers down to a single downstream Wishbone slave interface. This allows multiple teams with a master interface (like a CPU team that needs to access SRAM or another team's project as a peripheral) to operate simultaneously.  You can find the [Wishbone interconnect documentation here](../verilog/rtl/wishbone_interconnect/README.md).
10. [This module](../verilog/rtl/wishbone_interconnect/wishbone_decoder.sv) is what routes Wishbone transactions to the right spot. This way, teams can easily choose between SRAM, GPIOs, Logic Analyzer, or other team projects by simply reading and writing to certain addresses. You can find the [Wishbone interconnect documentation here](../verilog/rtl/wishbone_interconnect/README.md).
11. [This](../verilog/rtl/team_projects/team_00) is the sample project written by the legendary Miguel Isrrael! He wrote this all the way back in 2023 for the first STARS tapeout, and by now, it's been taped out many times. We use this project to test all main on-chip functions to make our lives easier while bringing up the chip. You can find the [sample project documentation here](../docs/team_00/README.md).
12. The DFT tester is a macro written by Alex Weyer to perform a self-test of the NEBULA architecture for more rigerous verification pre-tapeout and also to help with chip bring-up. Read the [detailed documentation here](../docs/team_01/README.md).
13. Team 2 is the first slot where students can be assigned. This is where their hardened macro will fit into NEBULA for the final tapeout. Take a look at the [team architecture](NEBULA-team.md).
14. Team 3 in this example is a CPU team. CPUs need access to memory, and as a result, memory must be provided somewhere within NEBULA. This has been done in the past with flip-flop RAM (STARS 2024) and more recently with SRAM (STARS 2025). Either way, memory has been assigned a certain address range within NEBULA over the Wishbone bus, so team projects must be able to send master signals to the memory. To ease integration, a wishbone manager for teams required to initiate Wishbone transactions has been developed [here](../verilog/rtl/wishbone_manager/wishbone_manager.sv). Take a look at the [Wishbone manager team architecture](../verilog/rtl/wishbone_manager/README.md).
15. Team 99 is the highest-supported team number currently, although this is a limitation enforced by the nebula Python scripts. Technically, the hardware supports up to 256 teams (0-255).

## Physical Layout
<p align="left">
  <img src="images/nebula-layout.png" alt="User Project Wrapper Macro Floorplan" width="600"/>
</p>

## See [this document](Wishbone.md) for Wishbone specifics
## See [Nebula Memory Map Documentation](../docs/memory-map.md)

### Credit to Alex Weyer, Summer 2026