/*
 * SPDX-FileCopyrightText: 2020 Efabless Corporation
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 * SPDX-License-Identifier: Apache-2.0
 */

// This include is relative to $CARAVEL_PATH (see Makefile)
#include <defs.h>
#include <stub.c>
// #include "team_##_cpu.h"  // Uncomment if you're a CPU team and need to load instructions to RAM

// =========================================================================
// TEAM CONFIGURATION
// Set TEAM_NUM to your team number in Hex (e.g., 0x00 through 0xFF / 255)
// =========================================================================
#define TEAM_NUM 0x00
// #define UART

// Helper macro to populate 4 byte slots (32 bits, 8 bits/pin) with the team ID
#define GPIO_TEAM_FILL(t) (((uint32_t)(t) & 0xFF)         | \
                          (((uint32_t)(t) & 0xFF) << 8)  | \
                          (((uint32_t)(t) & 0xFF) << 16) | \
                          (((uint32_t)(t) & 0xFF) << 24))

// Wishbone Base Addresses & Peripheral Mappings
#define T00_BASE_ADDR        (0x30000000u | (TEAM_NUM << 16))
#define reg_la_sel          (*(volatile uint32_t*)0x31000000)
#define reg_gpio_sel        ((volatile uint32_t*)0x32000000)
#define sram_space          (*(volatile uint32_t*)0x33000000)

// GPIO Register Offsets matching gpio_control_WB (0x32000000 Base)
// 4 pins per 32-bit register (8 bits per pin selection byte)
#define reg_gpio_PIN_0TO3   reg_gpio_sel[0] // 0x32000000
#define reg_gpio_PIN_4TO7   reg_gpio_sel[1] // 0x32000004
#define reg_gpio_PIN_8TO11  reg_gpio_sel[2] // 0x32000008
#define reg_gpio_PIN_12TO15 reg_gpio_sel[3] // 0x3200000C
#define reg_gpio_PIN_16TO19 reg_gpio_sel[4] // 0x32000010
#define reg_gpio_PIN_20TO23 reg_gpio_sel[5] // 0x32000014
#define reg_gpio_PIN_24TO27 reg_gpio_sel[6] // 0x32000018
#define reg_gpio_PIN_28TO31 reg_gpio_sel[7] // 0x3200001C
#define reg_gpio_PIN_32TO35 reg_gpio_sel[8] // 0x32000020
#define reg_gpio_PIN_36TO37 reg_gpio_sel[9] // 0x32000024

// LA Control
#define reg_la_sel (*(volatile uint32_t*)0x31000000)

// SRAM address space
#define sram_space (*(volatile uint32_t*)0x33000000)

#define reg_team_EN           (*(volatile uint32_t*)(T00_BASE_ADDR + 0x0000))
#define reg_team_00_PRESCALER (*(volatile uint32_t*)(T00_BASE_ADDR + 0x0008))
#define reg_team_00_IM        (*(volatile uint32_t*)(T00_BASE_ADDR + 0xFF00))
#define reg_team_00_MIS       (*(volatile uint32_t*)(T00_BASE_ADDR + 0xFF04))
#define reg_team_00_RIS       (*(volatile uint32_t*)(T00_BASE_ADDR + 0xFF08))
#define reg_team_00_IC        (*(volatile uint32_t*)(T00_BASE_ADDR + 0xFF0C))

// Prints a single character via print()
void print_char(char c) {
    char buf[2] = {c, '\0'};
    print(buf);
}

// Formats and prints an unsigned integer in Hexadecimal (with '0x' prefix)
void print_hexi(uint32_t val, int digits) {
    print("0x");
    for (int i = digits - 1; i >= 0; i--) {
        uint32_t nibble = (val >> (i * 4)) & 0xF;
        if (nibble < 10) {
            print_char('0' + nibble);
        } else {
            print_char('A' + (nibble - 10));
        }
    }
}

void main()
{

    reg_gpio_mode1 = 1;
    reg_gpio_mode0 = 0;
    reg_gpio_ien = 1;
    reg_gpio_oe = 1;

	/* 
	IO Control Registers
	| DM     | VTRIP | SLOW  | AN_POL | AN_SEL | AN_EN | MOD_SEL | INP_DIS | HOLDH | OEB_N | MGMT_EN |
	| 3-bits | 1-bit | 1-bit | 1-bit  | 1-bit  | 1-bit | 1-bit   | 1-bit   | 1-bit | 1-bit | 1-bit   |

	Output: 0000_0110_0000_1110  (0x1808) = GPIO_MODE_USER_STD_OUTPUT
	| DM     | VTRIP | SLOW  | AN_POL | AN_SEL | AN_EN | MOD_SEL | INP_DIS | HOLDH | OEB_N | MGMT_EN |
	| 110    | 0     | 0     | 0      | 0      | 0     | 0       | 1       | 0     | 0     | 0       |
	
	 
	Input: 0000_0001_0000_1111 (0x0402) = GPIO_MODE_USER_STD_INPUT_NOPULL
	| DM     | VTRIP | SLOW  | AN_POL | AN_SEL | AN_EN | MOD_SEL | INP_DIS | HOLDH | OEB_N | MGMT_EN |
	| 001    | 0     | 0     | 0      | 0      | 0     | 0       | 0       | 0     | 1     | 0       |

	*/

	/* Set up the housekeeping SPI to be connected internally so	*/
	/* that external pin changes don't affect it.			*/

	reg_spi_enable = 1;
    reg_wb_enable = 1;
    reg_uart_enable = 1;
	// reg_spimaster_cs = 0x10001;
	// reg_spimaster_control = 0x0801;

	// reg_spimaster_control = 0xa002;	// Enable, prescaler = 2,
                                        // connect to housekeeping SPI

	// Connect the housekeeping SPI to the SPI master
	// so that the CSB line is not left floating.  This allows
	// all of the GPIO pins to be used for user functions.

	// Configure IO[0] and IO[37:5] to outputs
	reg_mprj_io_0 =  GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_1 =  GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_2 =  GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_3 =  GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_4 =  GPIO_MODE_USER_STD_OUTPUT;
    //UART
#ifdef UART
	reg_mprj_io_5 =  GPIO_MODE_MGMT_STD_INPUT_NOPULL;
    reg_mprj_io_6 =  GPIO_MODE_MGMT_STD_OUTPUT;
#else
    reg_mprj_io_5 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_6 = GPIO_MODE_USER_STD_OUT_MONITORED;
#endif

    reg_mprj_io_7 =  GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_8 =  GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_9 =  GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_10 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_11 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_12 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_13 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_14 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_15 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_16 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_17 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_18 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_19 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_20 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_21 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_22 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_23 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_24 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_25 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_26 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_27 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_28 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_29 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_30 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_31 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_32 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_33 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_34 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_35 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_36 = GPIO_MODE_USER_STD_OUT_MONITORED;
    reg_mprj_io_37 = GPIO_MODE_USER_STD_OUT_MONITORED;

	// Now, apply configuration
	reg_mprj_xfer = 1;
	while (reg_mprj_xfer == 1);

	// // ****************************************
	// // PLL Configuration (Configure to 40 MHz)
	// // ****************************************

	// // Set PLL enable, no DCO mode
    // reg_hkspi_pll_ena = 0x1;

	// // Set both PLL output dividers to 4
    // reg_hkspi_pll_source = 0x24;

	// // Write 16 to feedback divider
    // reg_hkspi_pll_divider = 0x10;

	// // Disable PLL bypass
    // reg_hkspi_pll_bypass = 0x0;

	// Configure All LA probes as inputs to the cpu 
	reg_la0_oenb = reg_la0_iena = 0x00000000;    // [31:0]
	reg_la1_oenb = reg_la1_iena = 0x00000000;    // [63:32]
	reg_la2_oenb = reg_la2_iena = 0x00000000;    // [95:64]
	reg_la3_oenb = reg_la3_iena = 0x00000000;    // [127:96]

    // ---------------------------------------------------------------------
    // AUTOMATED PERIPHERAL & GPIO ROUTING SETUP
    // ---------------------------------------------------------------------

    // 1. Select Team for LA Routing
    reg_la_sel = TEAM_NUM;

    // 2. Configure GPIO Multiplexer for Team Ownership (8 bits / pin)
    uint32_t team_gpio_mask = GPIO_TEAM_FILL(TEAM_NUM);

    reg_gpio_PIN_0TO3   = team_gpio_mask;
    reg_gpio_PIN_4TO7   = team_gpio_mask;
    reg_gpio_PIN_8TO11  = team_gpio_mask;
    reg_gpio_PIN_12TO15 = team_gpio_mask;
    reg_gpio_PIN_16TO19 = team_gpio_mask;
    reg_gpio_PIN_20TO23 = team_gpio_mask;
    reg_gpio_PIN_24TO27 = team_gpio_mask;
    reg_gpio_PIN_28TO31 = team_gpio_mask;
    reg_gpio_PIN_32TO35 = team_gpio_mask;
    reg_gpio_PIN_36TO37 = team_gpio_mask & 0x0000FFFF; // Pins 36 & 37 only (lower 16 bits)

	// Load instructions to RAM - CPU teams: uncomment this!
	// int num_instr = sizeof(instructions) / sizeof(instructions[0]);
	// for (int i = 0; i < num_instr; i++) {
    //     *(&sram_space + i) = instructions[i];
    // }

	// Read instructions from RAM (check that they were loaded properly) - CPU teams: uncomment this!
	// for (int i = 0; i < num_instr; i++) {
	// 	while(*(&sram_space + i) != instructions[i]);
	// }
	
	// Enable your design
	reg_team_EN = 1;
	
	// If using SRAM, you can add more reads and writes here

	// Enable interrupt mask
	reg_team_00_IM = 0x1;

	// Set "prescaler" value to 1
	reg_team_00_PRESCALER = 0x1;

	// Configure LA[0] LA[1] as outputs from the cpu
	reg_la0_oenb = reg_la0_iena = 0x00000003;

    reg_la0_data = 0x1;  // Set "enable" high

    uint64_t gpio_data;
    uint64_t gpio_data_last;

	// Normal design operation
	while (1) {
        gpio_data_last = gpio_data;
        gpio_data = reg_mprj_datal & ~(0x3 << 5);
        gpio_data |= (uint64_t)reg_mprj_datah << (uint64_t)32;
        if (gpio_data != gpio_data_last) {
            print("GPIO: 0x"); print_hexi(reg_mprj_datah, 8); print_hexi(reg_mprj_datal, 8); print("\n");
            if (reg_mprj_datal & 0x1) {
                reg_gpio_out = 0x0;
            } else {
                reg_gpio_out = 0x1;
            }
        }
	}
}
