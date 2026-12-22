# Nebula Wishbone Bus Documentation
Work In Progress

## NEBULA Wishbone Structure
The wishbone bus architecture on NEBULA is what ties everything together. It allows the CPU to configure different blocks with NEBULA, communicate with them, and enable/disable them. It also allows blocks within NEBULA to communicate with each other, such as one team project to another or a team project with SRAM. This is achieved through several modules which allow bus multiplexing and careful control. The modules are as follows:

<p align="left">
  <img src="images/wishbone.png" alt="User Project Wrapper Macro Floorplan" width="600"/>
</p>

### Whishbone Arbitrator
* This module allows multiple managers to communicate on a shared bus without contention. 
* Because there are always at least two managers hardened into NEBULA, it must pick which manager gets access if there are multiple transactions, and connect it to the main NEBULA wishbone bus.

### Wishbone Decoder
* This module allows the main wishbone bus to be routed to all blocks in NEBULA.
* Wishbone busses only support 1:1 master/slave communication, so this is needed to route each transaction on the main bus to each block in NEBULA.
* Transactions are routed to each block via MMIO, as each is assigned to a unique address range. The LA control, GPIO control, SRAM, and all team projects are decoded via address.

### Wishbone Manager
* This is provided to allow teams to easily integrate Wishbone master functionality in their design.
* Using this module allows teams to skip dealing with Wishbone-specific signals to ease integration.
* The only block that always uses this is the DFT macro (team 2) to read to and write from SRAM.
* All teams using SRAM or communicating with other blocks should use a copy of this module.

## How to Interface
### Wishbone Slave Registers
The Wishbone slave interface is implemented through a generated Wishbone wrapper located [here](../verilog/rtl/team_projects/team_00/team_00_WB.v), for example. This is generated following directions present in each team's [yaml config file](../verilog/rtl/team_projects/team_00/team_00.yml). This file contains a few important sections:

1. info 
   - contains info only
   - Do not modify this section
2. project_info
   - NEBULA scripts use the values in this section to selectively enable or disable the wishbone master and logic analyzer ports.
   - Set whichever ones your team needs to true
3. external_interface
   - Defines the external interface of the Wishbone wrapper
   - Don't modify this as this interface is standardized
4. clock
   - This sets the clock port. Don't change this
5. reset
   - This sets the reset port and polarity. Don't change this
6. registers
   - This is where you will add extra registers that can be read and written to over the wishbone bus
   - All registers here can be defined in your C file and read/written normally.
   - Feel free to add as many extra registers as needed, but don't modify or remove existing registers.
   - Anything added here must be mirrored in the "ports" section.
7. ports
   - This should mirror the "registers" section.
8. flags
   - There's no reason to use these right now. The interrupt to the management core isn't connected to team macros.
* See [this readme](../dependencies/BusWrap/README.md) for complete details on the bus wrapper configuration. Requires running `make bus-wrap-setup`.
### Wishbone Master Interface
Your team can act as a Wishbone master within NEBULA, but to do this, your macro needs access to dedicated master ports. These are added automatically by nebula generation scripts which check the `wb_master_ports` variable which must be set to `True`. Additionally, a Wishbone manager module is provided that allows teams to avoid dealing directly with Wishbone signals. This module is included globally and is defined as follows:

```systemverilog
module wb_manager(
    //clock and reset of course
    input logic nRST, CLK,
    
    //input from wishbone interconnect
    input logic [31:0] DAT_I,
    input logic        ACK_I,

    //input from user design
    input logic [31:0] data_i,
    input logic [31:0] addr_i,
    input logic [3:0]  mask_i,
    input logic        wren_i,
    input logic        ren_i,

    //output to wishbone interconnect
    output logic [31:0] ADR_O,
    output logic [31:0] DAT_O,
    output logic [3:0]  SEL_O,
    output logic        WE_O,
    output logic        STB_O,
    output logic        CYC_O,

    //output to user design
    output logic [31:0] data_o,
    output logic        busy_o
);
```

The capitalized signals except for `CLK` should be connected directly to the Wishbone master ports in your team's top level, either directly in `team_##.sv` or within a submodule located in your `src/` directory. The lowercase signals represent ports that your design must wire up to in order to communicate with the bus. Here is a description of each of these signals:
* Outputs of your project (TO the bus)
   - `data_i`: the data that you want to write to the bus
   - `addr_i`: the location where you want to perform a read or write transaction
   - `mask_i`: byte mask of the read or write. Generally, this should be tied to `4'b1111`
   - `wren_i`: whether this transaction is a write (active high)
   - `ren_i`: whether this transaction is a read (active high)
* Inputs to your project (FROM the bus)
   - `data_o`: the result of a read transaction. Only valid immediately following a falling edge of `busy_o`. Otherwise, the value of this bus is unknown (`32'hXXXXXXXX`)
   - `busy_o`: the bus is busy or actively servicing your transaction (active high). If this is `1'b1`, your transaction should be held on the bus and wait until this signal goes low. Only on the cycle following that falling edge is `data_o` valid.
