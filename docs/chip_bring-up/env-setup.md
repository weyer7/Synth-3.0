## NEBULA Bring-Up - Environment Setup
### Requirements
* Linux OS (native is preferable)
* 6-7 GB disk space
* 2-5 hours including install

### Step 1 - Installing and Building the RISC-V Toolchain
1. Clone the RISC-V toolchain repo with `git clone git@github.com:riscv-collab/riscv-gnu-toolchain.git`
2. Once finished, configure the build within the repo's root with `./configure --prefix=/opt/riscv`
3. Install build dependencies with `$ sudo apt-get install autoconf automake autotools-dev curl python3 python3-pip python3-tomli libmpc-dev libmpfr-dev libgmp-dev gawk build-essential bison flex texinfo gperf libtool patchutils bc zlib1g-dev libexpat-dev meson ninja-build git cmake libglib2.0-dev expect device-tree-compiler libslirp-dev libzstd-dev libncurses-dev` if on a local machine. Check the README of [this repo](https://github.com/riscv-collab/riscv-gnu-toolchain) for the most up-to-date dependencies.
4. Create the build with `make linux`. This step can take several hours. See [hardware setup](hardware-setup.md) in the meantime.
### Step 2 - Setting up USB UART
1. Install picocom with `sudo apt install picocom`.
### Step 3 - (No longer required) Installing and Configuring Efabless Caravel Repo
1. Clone the Efabless repo with `git clone git@github.com:efabless/caravel_board.git`
2. Navigate to `caravel_board/firmware/chipignite`. Create a new directory called `nebula_flash` or something similar.
3. Create a Makefile and paste in [these contents](bring-up_makefile).
4. Create a C file called `load.c` and paste in [these contents](bring-up_heartbeat.c).
### Step 4 - Install Python Dependencies
1. Install Python3 with `sudo apt-get update` then `sudo apt install python3-pip`
2. (not needed with custom PCBs) Install Python FTDI driver with `pip3 install pyftdi`