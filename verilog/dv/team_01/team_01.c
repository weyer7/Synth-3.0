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
// #include "team_01_cpu.h"  // Uncomment if you're a CPU team and need to load instructions to RAM

// =========================================================================
// TEAM CONFIGURATION
// Set TEAM_NUM to your team number in Hex (e.g., 0x00 through 0xFF / 255)
// =========================================================================
#define TEAM_NUM 0x01

// Helper macro to populate 4 byte slots (32 bits, 8 bits/pin) with the team ID
#define GPIO_TEAM_FILL(t) (((uint32_t)(t) & 0xFF)         | \
                          (((uint32_t)(t) & 0xFF) << 8)  | \
                          (((uint32_t)(t) & 0xFF) << 16) | \
                          (((uint32_t)(t) & 0xFF) << 24))

// Wishbone Base Addresses & Peripheral Mappings
#define reg_team_EN         (*(volatile uint32_t*)(0x30000000 | (TEAM_NUM << 16)))
#define reg_la_sel          (*(volatile uint32_t*)0x31000000)
#define reg_gpio_sel        ((volatile uint32_t*)0x32000000)
#define sram_space          (*(volatile uint32_t*)0x33000000)
#define reg_wb_timeout_cycles (*(volatile uint32_t*)0x34000000)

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

// UART
#define reg_uart_clkdiv     (*(volatile uint32_t*)0x20000000)

// LA Control
#define reg_la_sel (*(volatile uint32_t*)0x31000000)

// SRAM address space
#define sram_space (*(volatile uint32_t*)0x33000000)

//DFT result registers
#define DFT_BASE_ADDR                       (0x30000000 | (TEAM_NUM << 16))

#define reg_dft_reg                         (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0004))
#define reg_dft_status                      (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0008))
#define reg_dft_ram_status                  (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x000C))
#define reg_dft_periph_tested(i)            (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0010 + ((i) * 4)))
#define reg_dft_periph_fail(i)              (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0030 + ((i) * 4)))
#define reg_dft_first_error_addr            (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0050))
#define reg_dft_first_error_expected        (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0054))
#define reg_dft_first_error_actual          (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0058))
#define reg_dft_current_test                (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x005C))
#define reg_dft_current_periph              (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0060))
#define reg_dft_current_ram_word            (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0064))
#define reg_dft_timeout_cycles              (*(volatile uint32_t*)(DFT_BASE_ADDR + 0x0068))

void soft_uart_init(void);
void print_dft_results(void);
void print_hexi(uint32_t val, int digits);
void print_deci(uint32_t val);

void main()
{
    // reg_uart_clkdiv = 625;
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
    // reg_uart_clkdiv = 1;

	// reg_spimaster_cs = 0x10001;
	// reg_spimaster_control = 0x0801;

	// reg_spimaster_control = 0xa002;	// Enable, prescaler = 2,
                                        // connect to housekeeping SPI

	// Connect the housekeeping SPI to the SPI master
	// so that the CSB line is not left floating.  This allows
	// all of the GPIO pins to be used for user functions.

	// Configure IO[0] and IO[37:5] to outputs
    reg_mprj_io_0 = GPIO_MODE_USER_STD_OUTPUT;
	reg_mprj_io_5 = GPIO_MODE_MGMT_STD_INPUT_NOPULL;
    reg_mprj_io_6 = GPIO_MODE_MGMT_STD_OUTPUT;
    reg_mprj_io_7 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_8 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_9 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_10 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_11 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_12 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_13 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_14 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_15 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_16 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_17 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_18 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_19 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_20 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_21 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_22 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_23 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_24 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_25 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_26 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_27 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_28 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_29 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_30 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_31 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_32 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_33 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_34 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_35 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_36 = GPIO_MODE_USER_STD_OUTPUT;
    reg_mprj_io_37 = GPIO_MODE_USER_STD_OUTPUT;

	// Now, apply configuration
	reg_mprj_xfer = 1;
	while (reg_mprj_xfer == 1);

	// ****************************************
	// PLL Configuration (Configure to 40 MHz)
	// ****************************************

	// // Set PLL enable, no DCO mode
    // reg_hkspi_pll_ena = 0x1;

	// // Set both PLL output dividers to 4
    // reg_hkspi_pll_source = 0x24;

	// // Write 16 to feedback divider
    // reg_hkspi_pll_divider = 0x10;

	// // Disable PLL bypass
    // reg_hkspi_pll_bypass = 0x0;

	// Configure LA probes (0 is input to CPU)
	reg_la0_oenb = reg_la0_iena = 0x00000001;    // [31:0]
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
    reg_wb_timeout_cycles = 100;
    reg_dft_timeout_cycles = 50; //show DFT timeout before bus times out

    //start DFT test
    reg_la0_data = 1;

	// Enable design
	reg_team_EN = 1;

    while (!(reg_la0_data & (1 << 1))) {
        //waiting for DFT to finish
    }

    soft_uart_init();
    print_dft_results();
    print("\n\n\n"); //end TB
	// If using SRAM, you can add more reads and writes here
}

//=====================================================
//Print helpers
//=====================================================

void print_dft_results(void) {
    // Read raw register values
    uint32_t raw_dft_reg                  = reg_dft_reg;
    uint32_t raw_status                   = reg_dft_status;
    uint32_t raw_ram_status               = reg_dft_ram_status;
    uint32_t raw_first_error_addr         = reg_dft_first_error_addr;
    uint32_t raw_first_error_expected     = reg_dft_first_error_expected;
    uint32_t raw_first_error_actual       = reg_dft_first_error_actual;
    uint32_t raw_current_test             = reg_dft_current_test & 0x7;       // 3 bits
    uint32_t raw_current_periph           = reg_dft_current_periph & 0xFF;    // 8 bits
    uint32_t raw_current_ram_word         = reg_dft_current_ram_word;

    print("\n========================================\n");
    print("      TEAM 01 DFT REGISTER DUMP        \n");
    print("========================================\n");

    // 1. DFT_REG
    print("DFT_REG:\n");
    print("  RAW: "); print_hexi(raw_dft_reg, 8); print("\n");
    print("  DATA: "); print_hexi(raw_dft_reg, 8); print("\n\n");

    // 2. DFT_STATUS
    print("DFT_STATUS:\n");
    print("  RAW: "); print_hexi(raw_status, 4); print("\n");
    print("  TEST_DONE:   "); print_deci((raw_status >> 0) & 1); print("\n");
    print("  TEST_PASS:   "); print_deci((raw_status >> 1) & 1); print("\n");
    print("  TEST_FAIL:   "); print_deci((raw_status >> 2) & 1); print("\n");
    print("  REG_DONE:    "); print_deci((raw_status >> 3) & 1); print("\n");
    print("  REG_PASS:    "); print_deci((raw_status >> 4) & 1); print("\n");
    print("  REG_FAIL:    "); print_deci((raw_status >> 5) & 1); print("\n");
    print("  PERIPH_DONE: "); print_deci((raw_status >> 6) & 1); print("\n");
    print("  PERIPH_PASS: "); print_deci((raw_status >> 7) & 1); print("\n");
    print("  PERIPH_FAIL: "); print_deci((raw_status >> 8) & 1); print("\n");
    print("  RAM_DONE:    "); print_deci((raw_status >> 9) & 1); print("\n");
    print("  RAM_PASS:    "); print_deci((raw_status >> 10) & 1); print("\n");
    print("  RAM_FAIL:    "); print_deci((raw_status >> 11) & 1); print("\n");
    print("  FIRST_ERROR: "); print_deci((raw_status >> 12) & 1); print("\n\n");

    // 3. DFT_RAM_STATUS
    print("DFT_RAM_STATUS:\n");
    print("  RAW: "); print_hexi(raw_ram_status, 4); print("\n");
    print("  P1_DONE: "); print_deci((raw_ram_status >> 0) & 1);
    print(" | P1_PASS: "); print_deci((raw_ram_status >> 1) & 1);
    print(" | P1_FAIL: "); print_deci((raw_ram_status >> 2) & 1); print("\n");
    print("  P2_DONE: "); print_deci((raw_ram_status >> 3) & 1);
    print(" | P2_PASS: "); print_deci((raw_ram_status >> 4) & 1);
    print(" | P2_FAIL: "); print_deci((raw_ram_status >> 5) & 1); print("\n");
    print("  P3_DONE: "); print_deci((raw_ram_status >> 6) & 1);
    print(" | P3_PASS: "); print_deci((raw_ram_status >> 7) & 1);
    print(" | P3_FAIL: "); print_deci((raw_ram_status >> 8) & 1); print("\n");
    print("  P4_DONE: "); print_deci((raw_ram_status >> 9) & 1);
    print(" | P4_PASS: "); print_deci((raw_ram_status >> 10) & 1);
    print(" | P4_FAIL: "); print_deci((raw_ram_status >> 11) & 1); print("\n\n");

    // 4. PERIPHERAL TESTED BITMAPS (0-7)
    print("DFT_PERIPH_TESTED [0-7]:\n");
    for (int i = 0; i < 8; i++) {
        print("  TESTED_"); print_deci(i); print(" (");
        print_deci(i * 32); print("-"); print_deci((i * 32) + 31); print("): ");
        print_hexi(reg_dft_periph_tested(i), 8); print("\n");
    }
    print("\n");

    // 5. PERIPHERAL FAIL BITMAPS (0-7)
    print("DFT_PERIPH_FAIL [0-7]:\n");
    for (int i = 0; i < 8; i++) {
        print("  FAIL_"); print_deci(i); print(" (");
        print_deci(i * 32); print("-"); print_deci((i * 32) + 31); print("): ");
        print_hexi(reg_dft_periph_fail(i), 8); print("\n");
    }
    print("\n");

    // 6. ERROR DIAGNOSTICS & STATE REGISTERS
    print("ERROR DIAGNOSTICS & STATE:\n");
    print("  DFT_FIRST_ERROR_ADDR:     "); print_hexi(raw_first_error_addr, 8); print("\n");
    print("  DFT_FIRST_ERROR_EXPECTED: "); print_hexi(raw_first_error_expected, 8); print("\n");
    print("  DFT_FIRST_ERROR_ACTUAL:   "); print_hexi(raw_first_error_actual, 8); print("\n");
    print("  DFT_CURRENT_TEST:         "); print_deci(raw_current_test); print("\n");
    print("  DFT_CURRENT_PERIPH:       "); print_deci(raw_current_periph); print("\n");
    print("  DFT_CURRENT_RAM_WORD:     "); print_deci(raw_current_ram_word); print(" ("); print_hexi(raw_current_ram_word, 8); print(")\n");

    print("========================================\n\n");
}    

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

// Decimal printing replacement using subtraction/shift powers of 10
// avoids requiring __udivsi3 / __umodsi3 soft-float division routines
void print_deci(uint32_t val) {
    if (val == 0) {
        print("0");
        return;
    }

    static const uint32_t powers_of_10[] = {
        1000000000U, 100000000U, 10000000U, 1000000U,
        100000U, 10000U, 1000U, 100U, 10U, 1U
    };

    int started = 0;
    for (int i = 0; i < 10; i++) {
        uint32_t p = powers_of_10[i];
        uint32_t count = 0;
        while (val >= p) {
            val -= p;
            count++;
        }
        if (count > 0 || started) {
            print_char('0' + count);
            started = 1;
        }
    }
}

void soft_uart_init(void) {
    // Send 'U' (0x55) as auto-baud training pattern
    print_char(0x55);
}