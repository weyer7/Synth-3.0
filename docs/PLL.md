# PLL documentation

## Caravel PLL (on-chip)
To get the register values to add to [your team's C file](../verilog/dv/team_00/team_00.c) file, use `make caravel-pll-calc` if you are using a clock frequency other than 10 MHz.

## FPGA PLL (for demo)
The FPGA PLL configuration has been automated by the Makefile, so the PLL instance is automatically updated every time `make cram_team_##` or `make flash_team_##` is run. To set the frequency of your design, uncomment the define towards the top of the file (`define PLL 40`) and change the number to your desired clock frequency in MHz.