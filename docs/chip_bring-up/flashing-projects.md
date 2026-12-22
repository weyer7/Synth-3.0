## NEBULA Bring-Up - Flashing Projects
### Requirements
* [Environment setup](env-setup.md)
* All team's C files in `verilog/dv/team_##/team_##.c`
* Assembled caravel boards (see [hardware setup](hardware-setup.md))
* USB data cables

### Step 1 - Flashing Test Project(s)
To see the serial output from either of the projects below, use picocom from environment setup step 2. First, find the USB serial device with `ls /dev/ttyUSB`. Usually, this is something like `/dev/ttyUSB0`. The caravel UART peripheral will be at 9600 baud with a clock speed of 10MHz. As a result, either the PLL must be disabled or an appropriate baud rate for the core clock frequency must be chosen. For 9600 baud, use `sudo picocom -b 9600 /dev/ttyUSB0`. Press ctrl+A then ctrl+X to close the serial port.
* To test that the development board and caravel management core are working, use `make flash-heartbeat`. Once this is complete, you should see the GPIO LED blinking on and off.
* To do a basic test of NEBULA, you can use the sample project "team_00". Flash it with `make purdue-flash-team_00`. You can modify the prescaler value to be larger such that the ring counter switching is visible on an oscilloscope or breadboard before flashing. All GPIOs except 1-4 should light up as a ring counter. See [the testbench](../../verilog/dv/team_00/team_00_tb.v) for more information about the correct behavior.
* To run a self-check of NEBULA's various systems, flash the DFT project or team 01 with `make purdue-flash-team_01`. Right now, the C file displays the DFT results over UART. Follow the instructions at the beginning of this step to see the output over picocom serial monitor.
* To run comprehensive memory test firmware, copy [thic C file](bring-up_mem_test.c) into `load.c`. Then use `make clean flash`. The results will be visible over USB uart.

Once NEBULA has been validated, move on to setting up team's boards below.
### Step 2 - Flashing Team Projects
The number of boards per team may change from semester to semester. The number of boards per team should have been documented during the previous semester(s), so refer to those when deciding how many of each project to flash. For each team, do the following:
1. Use `make purdue-flash-team_##` to flash their project
2. Place the flashed projects from ONE team together in a bag labaled clearly with the project that is flashed on the boards.
