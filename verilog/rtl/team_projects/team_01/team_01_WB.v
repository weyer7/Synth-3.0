/*
 * Copyright 2026 Purdue University
 * Author: Alex Weyer (weyer7@purdue.edu)
 * SPDX-License-Identifier: Apache-2.0
 * See https://www.apache.org/licenses/LICENSE-2.0 for the license text.
 */

/* THIS FILE IS GENERATED, DO NOT EDIT */

`timescale			1ns/1ps
`default_nettype	none

`define				WB_AW		16


module team_01_WB (
`ifdef USE_POWER_PINS
    inout wire vccd1,
    inout wire vssd1,
`endif
    `WB_SLAVE_PORTS,
    input wire [32-1:0] la_data_in,
    output wire [32-1:0] la_data_out,
    input wire [32-1:0] la_oenb,
    input wire [34-1:0] gpio_in,
    output wire [34-1:0] gpio_out,
    output wire [34-1:0] gpio_oeb,
input wire nrst,
    input wire [32-1:0] DAT_I,
    input wire [1-1:0] ACK_I,
    output wire [32-1:0] ADR_O,
    output wire [32-1:0] DAT_O,
    output wire [4-1:0] SEL_O,
    output wire [1-1:0] WE_O,
    output wire [1-1:0] STB_O,
    output wire [1-1:0] CYC_O
);

    localparam EN_VAL_REG_OFFSET = `WB_AW'h0000;
    localparam DFT_REG_REG_OFFSET = `WB_AW'h0004;
    localparam DFT_STATUS_REG_OFFSET = `WB_AW'h0008;
    localparam DFT_RAM_STATUS_REG_OFFSET = `WB_AW'h000C;
    localparam DFT_PERIPH_TESTED_0_REG_OFFSET = `WB_AW'h0010;
    localparam DFT_PERIPH_TESTED_1_REG_OFFSET = `WB_AW'h0014;
    localparam DFT_PERIPH_TESTED_2_REG_OFFSET = `WB_AW'h0018;
    localparam DFT_PERIPH_TESTED_3_REG_OFFSET = `WB_AW'h001C;
    localparam DFT_PERIPH_TESTED_4_REG_OFFSET = `WB_AW'h0020;
    localparam DFT_PERIPH_TESTED_5_REG_OFFSET = `WB_AW'h0024;
    localparam DFT_PERIPH_TESTED_6_REG_OFFSET = `WB_AW'h0028;
    localparam DFT_PERIPH_TESTED_7_REG_OFFSET = `WB_AW'h002C;
    localparam DFT_PERIPH_FAIL_0_REG_OFFSET = `WB_AW'h0030;
    localparam DFT_PERIPH_FAIL_1_REG_OFFSET = `WB_AW'h0034;
    localparam DFT_PERIPH_FAIL_2_REG_OFFSET = `WB_AW'h0038;
    localparam DFT_PERIPH_FAIL_3_REG_OFFSET = `WB_AW'h003C;
    localparam DFT_PERIPH_FAIL_4_REG_OFFSET = `WB_AW'h0040;
    localparam DFT_PERIPH_FAIL_5_REG_OFFSET = `WB_AW'h0044;
    localparam DFT_PERIPH_FAIL_6_REG_OFFSET = `WB_AW'h0048;
    localparam DFT_PERIPH_FAIL_7_REG_OFFSET = `WB_AW'h004C;
    localparam DFT_FIRST_ERROR_ADDR_REG_OFFSET = `WB_AW'h0050;
    localparam DFT_FIRST_ERROR_EXPECTED_REG_OFFSET = `WB_AW'h0054;
    localparam DFT_FIRST_ERROR_ACTUAL_REG_OFFSET = `WB_AW'h0058;
    localparam DFT_CURRENT_TEST_REG_OFFSET = `WB_AW'h005C;
    localparam DFT_CURRENT_PERIPH_REG_OFFSET = `WB_AW'h0060;
    localparam DFT_CURRENT_RAM_WORD_REG_OFFSET = `WB_AW'h0064;
    localparam DFT_TIMEOUT_CYCLES_REG_OFFSET = `WB_AW'h0068;

    wire clk = clk_i;


    `WB_CTRL_SIGNALS

    wire [1-1:0] en;
    wire [32-1:0] dft_rdata;
    wire [32-1:0] dft_wdata;
    wire [1-1:0] test_done;
    wire [1-1:0] test_pass;
    wire [1-1:0] test_fail;
    wire [1-1:0] reg_test_done;
    wire [1-1:0] reg_test_pass;
    wire [1-1:0] reg_test_fail;
    wire [1-1:0] peripheral_test_done;
    wire [1-1:0] peripheral_test_pass;
    wire [1-1:0] peripheral_test_fail;
    wire [256-1:0] peripheral_tested;
    wire [256-1:0] peripheral_fail_bitmap;
    wire [1-1:0] ram_test_done;
    wire [1-1:0] ram_test_pass;
    wire [1-1:0] ram_test_fail;
    wire [1-1:0] ram_p1_done;
    wire [1-1:0] ram_p1_pass;
    wire [1-1:0] ram_p1_fail;
    wire [1-1:0] ram_p2_done;
    wire [1-1:0] ram_p2_pass;
    wire [1-1:0] ram_p2_fail;
    wire [1-1:0] ram_p3_done;
    wire [1-1:0] ram_p3_pass;
    wire [1-1:0] ram_p3_fail;
    wire [1-1:0] ram_p4_done;
    wire [1-1:0] ram_p4_pass;
    wire [1-1:0] ram_p4_fail;
    wire [1-1:0] first_error_valid;
    wire [32-1:0] first_fail_addr;
    wire [32-1:0] first_fail_expected;
    wire [32-1:0] first_fail_actual;
    wire [3-1:0] current_test;
    wire [8-1:0] current_peripheral;
    wire [32-1:0] current_ram_word;
    wire [32-1:0] timeout_cycles;

    reg [1-1:0] EN_VAL_REG;
    assign en = EN_VAL_REG;
    `WB_REG(EN_VAL_REG, 0, 1)

    reg [32-1:0] DFT_REG_REG;
    wire [32-1:0] DFT_REG_WIRE;
    assign DFT_REG_WIRE[31:0] = dft_rdata;
    assign dft_wdata = DFT_REG_REG[31:0];
    `WB_REG(DFT_REG_REG, 0, 32)

    wire [13-1:0] DFT_STATUS_WIRE;
    assign DFT_STATUS_WIRE[0:0] = test_done;
    assign DFT_STATUS_WIRE[1:1] = test_pass;
    assign DFT_STATUS_WIRE[2:2] = test_fail;
    assign DFT_STATUS_WIRE[3:3] = reg_test_done;
    assign DFT_STATUS_WIRE[4:4] = reg_test_pass;
    assign DFT_STATUS_WIRE[5:5] = reg_test_fail;
    assign DFT_STATUS_WIRE[6:6] = peripheral_test_done;
    assign DFT_STATUS_WIRE[7:7] = peripheral_test_pass;
    assign DFT_STATUS_WIRE[8:8] = peripheral_test_fail;
    assign DFT_STATUS_WIRE[9:9] = ram_test_done;
    assign DFT_STATUS_WIRE[10:10] = ram_test_pass;
    assign DFT_STATUS_WIRE[11:11] = ram_test_fail;
    assign DFT_STATUS_WIRE[12:12] = first_error_valid;

    wire [12-1:0] DFT_RAM_STATUS_WIRE;
    assign DFT_RAM_STATUS_WIRE[0:0] = ram_p1_done;
    assign DFT_RAM_STATUS_WIRE[1:1] = ram_p1_pass;
    assign DFT_RAM_STATUS_WIRE[2:2] = ram_p1_fail;
    assign DFT_RAM_STATUS_WIRE[3:3] = ram_p2_done;
    assign DFT_RAM_STATUS_WIRE[4:4] = ram_p2_pass;
    assign DFT_RAM_STATUS_WIRE[5:5] = ram_p2_fail;
    assign DFT_RAM_STATUS_WIRE[6:6] = ram_p3_done;
    assign DFT_RAM_STATUS_WIRE[7:7] = ram_p3_pass;
    assign DFT_RAM_STATUS_WIRE[8:8] = ram_p3_fail;
    assign DFT_RAM_STATUS_WIRE[9:9] = ram_p4_done;
    assign DFT_RAM_STATUS_WIRE[10:10] = ram_p4_pass;
    assign DFT_RAM_STATUS_WIRE[11:11] = ram_p4_fail;

    wire [32-1:0] DFT_PERIPH_TESTED_0_WIRE;
    assign DFT_PERIPH_TESTED_0_WIRE = peripheral_tested[31:0];

    wire [32-1:0] DFT_PERIPH_TESTED_1_WIRE;
    assign DFT_PERIPH_TESTED_1_WIRE = peripheral_tested[63:32];

    wire [32-1:0] DFT_PERIPH_TESTED_2_WIRE;
    assign DFT_PERIPH_TESTED_2_WIRE = peripheral_tested[95:64];

    wire [32-1:0] DFT_PERIPH_TESTED_3_WIRE;
    assign DFT_PERIPH_TESTED_3_WIRE = peripheral_tested[127:96];

    wire [32-1:0] DFT_PERIPH_TESTED_4_WIRE;
    assign DFT_PERIPH_TESTED_4_WIRE = peripheral_tested[159:128];

    wire [32-1:0] DFT_PERIPH_TESTED_5_WIRE;
    assign DFT_PERIPH_TESTED_5_WIRE = peripheral_tested[191:160];

    wire [32-1:0] DFT_PERIPH_TESTED_6_WIRE;
    assign DFT_PERIPH_TESTED_6_WIRE = peripheral_tested[223:192];

    wire [32-1:0] DFT_PERIPH_TESTED_7_WIRE;
    assign DFT_PERIPH_TESTED_7_WIRE = peripheral_tested[255:224];

    wire [32-1:0] DFT_PERIPH_FAIL_0_WIRE;
    assign DFT_PERIPH_FAIL_0_WIRE = peripheral_fail_bitmap[31:0];

    wire [32-1:0] DFT_PERIPH_FAIL_1_WIRE;
    assign DFT_PERIPH_FAIL_1_WIRE = peripheral_fail_bitmap[63:32];

    wire [32-1:0] DFT_PERIPH_FAIL_2_WIRE;
    assign DFT_PERIPH_FAIL_2_WIRE = peripheral_fail_bitmap[95:64];

    wire [32-1:0] DFT_PERIPH_FAIL_3_WIRE;
    assign DFT_PERIPH_FAIL_3_WIRE = peripheral_fail_bitmap[127:96];

    wire [32-1:0] DFT_PERIPH_FAIL_4_WIRE;
    assign DFT_PERIPH_FAIL_4_WIRE = peripheral_fail_bitmap[159:128];

    wire [32-1:0] DFT_PERIPH_FAIL_5_WIRE;
    assign DFT_PERIPH_FAIL_5_WIRE = peripheral_fail_bitmap[191:160];

    wire [32-1:0] DFT_PERIPH_FAIL_6_WIRE;
    assign DFT_PERIPH_FAIL_6_WIRE = peripheral_fail_bitmap[223:192];

    wire [32-1:0] DFT_PERIPH_FAIL_7_WIRE;
    assign DFT_PERIPH_FAIL_7_WIRE = peripheral_fail_bitmap[255:224];

    wire [32-1:0] DFT_FIRST_ERROR_ADDR_WIRE;
    assign DFT_FIRST_ERROR_ADDR_WIRE = first_fail_addr;

    wire [32-1:0] DFT_FIRST_ERROR_EXPECTED_WIRE;
    assign DFT_FIRST_ERROR_EXPECTED_WIRE = first_fail_expected;

    wire [32-1:0] DFT_FIRST_ERROR_ACTUAL_WIRE;
    assign DFT_FIRST_ERROR_ACTUAL_WIRE = first_fail_actual;

    wire [3-1:0] DFT_CURRENT_TEST_WIRE;
    assign DFT_CURRENT_TEST_WIRE = current_test;

    wire [8-1:0] DFT_CURRENT_PERIPH_WIRE;
    assign DFT_CURRENT_PERIPH_WIRE = current_peripheral;

    wire [32-1:0] DFT_CURRENT_RAM_WORD_WIRE;
    assign DFT_CURRENT_RAM_WORD_WIRE = current_ram_word;

    reg [32-1:0] DFT_TIMEOUT_CYCLES_REG;
    assign timeout_cycles = DFT_TIMEOUT_CYCLES_REG;
    `WB_REG(DFT_TIMEOUT_CYCLES_REG, 0, 32)

    assign IRQ = 1'b0;

    team_01 instance_to_wrap (
        .clk(clk),
        .nrst(nrst),
        .en(en),
        .dft_rdata(dft_rdata),
        .dft_wdata(dft_wdata),
        .test_done(test_done),
        .test_pass(test_pass),
        .test_fail(test_fail),
        .reg_test_done(reg_test_done),
        .reg_test_pass(reg_test_pass),
        .reg_test_fail(reg_test_fail),
        .peripheral_test_done(peripheral_test_done),
        .peripheral_test_pass(peripheral_test_pass),
        .peripheral_test_fail(peripheral_test_fail),
        .peripheral_tested(peripheral_tested),
        .peripheral_fail_bitmap(peripheral_fail_bitmap),
        .ram_test_done(ram_test_done),
        .ram_test_pass(ram_test_pass),
        .ram_test_fail(ram_test_fail),
        .ram_p1_done(ram_p1_done),
        .ram_p1_pass(ram_p1_pass),
        .ram_p1_fail(ram_p1_fail),
        .ram_p2_done(ram_p2_done),
        .ram_p2_pass(ram_p2_pass),
        .ram_p2_fail(ram_p2_fail),
        .ram_p3_done(ram_p3_done),
        .ram_p3_pass(ram_p3_pass),
        .ram_p3_fail(ram_p3_fail),
        .ram_p4_done(ram_p4_done),
        .ram_p4_pass(ram_p4_pass),
        .ram_p4_fail(ram_p4_fail),
        .first_error_valid(first_error_valid),
        .first_fail_addr(first_fail_addr),
        .first_fail_expected(first_fail_expected),
        .first_fail_actual(first_fail_actual),
        .current_test(current_test),
        .current_peripheral(current_peripheral),
        .current_ram_word(current_ram_word),
        .timeout_cycles(timeout_cycles),
        .la_data_in(la_data_in),
        .la_data_out(la_data_out),
        .la_oenb(la_oenb),
        .gpio_in(gpio_in),
        .gpio_out(gpio_out),
        .gpio_oeb(gpio_oeb),
        .DAT_I(DAT_I),
        .ACK_I(ACK_I),
        .ADR_O(ADR_O),
        .DAT_O(DAT_O),
        .SEL_O(SEL_O),
        .WE_O(WE_O),
        .STB_O(STB_O),
`ifdef USE_POWER_PINS
        .CYC_O(CYC_O),
        .vccd1(vccd1),
        .vssd1(vssd1)
`else
        .CYC_O(CYC_O)
`endif
    );

    assign dat_o =
        (adr_i[`WB_AW-1:0] == EN_VAL_REG_OFFSET) ? EN_VAL_REG :
        (adr_i[`WB_AW-1:0] == DFT_REG_REG_OFFSET) ? DFT_REG_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_STATUS_REG_OFFSET) ? DFT_STATUS_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_RAM_STATUS_REG_OFFSET) ? DFT_RAM_STATUS_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_PERIPH_TESTED_0_REG_OFFSET) ? DFT_PERIPH_TESTED_0_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_PERIPH_TESTED_1_REG_OFFSET) ? DFT_PERIPH_TESTED_1_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_PERIPH_TESTED_2_REG_OFFSET) ? DFT_PERIPH_TESTED_2_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_PERIPH_TESTED_3_REG_OFFSET) ? DFT_PERIPH_TESTED_3_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_PERIPH_TESTED_4_REG_OFFSET) ? DFT_PERIPH_TESTED_4_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_PERIPH_TESTED_5_REG_OFFSET) ? DFT_PERIPH_TESTED_5_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_PERIPH_TESTED_6_REG_OFFSET) ? DFT_PERIPH_TESTED_6_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_PERIPH_TESTED_7_REG_OFFSET) ? DFT_PERIPH_TESTED_7_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_PERIPH_FAIL_0_REG_OFFSET) ? DFT_PERIPH_FAIL_0_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_PERIPH_FAIL_1_REG_OFFSET) ? DFT_PERIPH_FAIL_1_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_PERIPH_FAIL_2_REG_OFFSET) ? DFT_PERIPH_FAIL_2_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_PERIPH_FAIL_3_REG_OFFSET) ? DFT_PERIPH_FAIL_3_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_PERIPH_FAIL_4_REG_OFFSET) ? DFT_PERIPH_FAIL_4_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_PERIPH_FAIL_5_REG_OFFSET) ? DFT_PERIPH_FAIL_5_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_PERIPH_FAIL_6_REG_OFFSET) ? DFT_PERIPH_FAIL_6_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_PERIPH_FAIL_7_REG_OFFSET) ? DFT_PERIPH_FAIL_7_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_FIRST_ERROR_ADDR_REG_OFFSET) ? DFT_FIRST_ERROR_ADDR_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_FIRST_ERROR_EXPECTED_REG_OFFSET) ? DFT_FIRST_ERROR_EXPECTED_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_FIRST_ERROR_ACTUAL_REG_OFFSET) ? DFT_FIRST_ERROR_ACTUAL_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_CURRENT_TEST_REG_OFFSET) ? DFT_CURRENT_TEST_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_CURRENT_PERIPH_REG_OFFSET) ? DFT_CURRENT_PERIPH_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_CURRENT_RAM_WORD_REG_OFFSET) ? DFT_CURRENT_RAM_WORD_WIRE :
        (adr_i[`WB_AW-1:0] == DFT_TIMEOUT_CYCLES_REG_OFFSET) ? DFT_TIMEOUT_CYCLES_REG :
        32'hDEADBEEF;

    always @(posedge clk_i or posedge rst_i)
        if (rst_i)
            ack_o <= 1'b0;
        else if (wb_valid & ~ack_o)
            ack_o <= 1'b1;
        else
            ack_o <= 1'b0;

endmodule
