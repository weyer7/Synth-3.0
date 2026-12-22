// $Id: $
// File name:   team_01.sv
// Created:
// Author: Alex Weyer
// Description:

`default_nettype none

module team_01 (
    `ifdef USE_POWER_PINS
        inout vccd1,
        inout vssd1,
    `endif

    input logic clk,
    input logic nrst,

    input logic en,

    // Auto-generated BusWrap ports for DFT_REG
    input  logic [31:0] dft_wdata,
    output logic [31:0] dft_rdata,

    // Logic Analyzer
    input  logic [31:0] la_data_in,
    output logic [31:0] la_data_out,
    input logic [31:0] la_oenb,

    // Wishbone Master Interface
    output wire [31:0] ADR_O,
    output wire [31:0] DAT_O,
    output wire [3:0]  SEL_O,
    output wire        WE_O,
    output wire        STB_O,
    output wire        CYC_O,

    input wire [31:0] DAT_I,
    input wire        ACK_I,

    // GPIO
    input  logic [33:0] gpio_in,
    output logic [33:0] gpio_out,
    output logic [33:0] gpio_oeb,

    input logic [31:0] timeout_cycles,

    // DFT Test Results
    output logic        test_done,
    output logic        test_pass,
    output logic        test_fail,

    // Target DFT register
    output logic        reg_test_done,
    output logic        reg_test_pass,
    output logic        reg_test_fail,

    // Generic peripheral DFT test
    output logic        peripheral_test_done,
    output logic        peripheral_test_pass,
    output logic        peripheral_test_fail,

    output logic [255:0] peripheral_tested,
    output logic [255:0] peripheral_fail_bitmap,

    output logic [8:0] peripheral_count,
    output logic [7:0] first_peripheral_fail,

    // RAM BIST
    output logic ram_test_done,
    output logic ram_test_pass,
    output logic ram_test_fail,

    // RAM March-X pass results
    output logic ram_p1_done,
    output logic ram_p1_pass,
    output logic ram_p1_fail,

    output logic ram_p2_done,
    output logic ram_p2_pass,
    output logic ram_p2_fail,

    output logic ram_p3_done,
    output logic ram_p3_pass,
    output logic ram_p3_fail,

    output logic ram_p4_done,
    output logic ram_p4_pass,
    output logic ram_p4_fail,

    // First error information
    output logic        first_error_valid,
    output logic [31:0] first_fail_addr,
    output logic [31:0] first_fail_expected,
    output logic [31:0] first_fail_actual,

    // Progress/debug
    output logic [2:0]  current_test,
    output logic [7:0]  current_peripheral,
    output logic [31:0] current_ram_word
);
    // DFT Register
    // Loop written slave data back to read port for instant
    // Wishbone loopback verification.
    assign dft_rdata = dft_wdata;

    // DFT Test Control
    logic start_test;
    assign start_test = la_data_in[0] && en;

    // DFT Tester
    t01_dft_tester dft_tester_inst (
        .CLK(clk),
        .nRST(nrst && en),

        // Wishbone Master
        .DAT_I(DAT_I),
        .ACK_I(ACK_I),
        .ADR_O(ADR_O),
        .DAT_O(DAT_O),
        .SEL_O(SEL_O),
        .WE_O(WE_O),
        .STB_O(STB_O),
        .CYC_O(CYC_O),

        // Test Control
        .start_test_i(start_test),

        .timeout_cycles(timeout_cycles),

        // Overall result
        .test_done_o(test_done),
        .test_pass_o(test_pass),
        .test_fail_o(test_fail),

        // Target register test
        .reg_test_done_o(reg_test_done),
        .reg_test_pass_o(reg_test_pass),
        .reg_test_fail_o(reg_test_fail),

        // Peripheral test
        .peripheral_test_done_o(peripheral_test_done),
        .peripheral_test_pass_o(peripheral_test_pass),
        .peripheral_test_fail_o(peripheral_test_fail),
        .peripheral_tested_o(peripheral_tested),
        .peripheral_fail_bitmap_o(peripheral_fail_bitmap),
        .peripheral_count_o(peripheral_count),
        .first_peripheral_fail_o(first_peripheral_fail),

        // RAM BIST
        .ram_test_done_o(ram_test_done),
        .ram_test_pass_o(ram_test_pass),
        .ram_test_fail_o(ram_test_fail),

        // RAM Pass 1
        .ram_p1_done_o(ram_p1_done),
        .ram_p1_pass_o(ram_p1_pass),
        .ram_p1_fail_o(ram_p1_fail),

        // RAM Pass 2
        .ram_p2_done_o(ram_p2_done),
        .ram_p2_pass_o(ram_p2_pass),
        .ram_p2_fail_o(ram_p2_fail),

        // RAM Pass 3
        .ram_p3_done_o(ram_p3_done),
        .ram_p3_pass_o(ram_p3_pass),
        .ram_p3_fail_o(ram_p3_fail),

        // RAM Pass 4
        .ram_p4_done_o(ram_p4_done),
        .ram_p4_pass_o(ram_p4_pass),
        .ram_p4_fail_o(ram_p4_fail),

        // First error
        .first_error_valid_o(first_error_valid),
        .first_fail_addr_o(first_fail_addr),
        .first_fail_expected_o(first_fail_expected),
        .first_fail_actual_o(first_fail_actual),

        // Progress / debug
        .current_test_o(current_test),
        .current_peripheral_o(current_peripheral),
        .current_ram_word_o(current_ram_word)
    );

    // GPIO Status
    // Preserve the original three externally visible status flags.
    // GPIO 0 remains the start input.
    // GPIO 3 = done
    // GPIO 4 = pass
    // GPIO 5 = fail
    // 0 1 2 3 4 5 6 7
    // 0         1 2 3
    assign gpio_out[3] = test_done;
    assign gpio_out[4] = test_pass;
    assign gpio_out[5] = test_fail;

    assign gpio_out[33:6] = '0;
    assign gpio_out[2:0]  = '0;

    always_comb begin
        gpio_oeb = '0;

        // GPIO 0 is an input.
        gpio_oeb[0] = 1'b1;
    end

    // Logic Analyzer Status
    assign la_data_out[0] = test_done;
    assign la_data_out[1] = test_pass;
    assign la_data_out[2] = test_fail;

    assign la_data_out[3] = reg_test_done;
    assign la_data_out[4] = reg_test_pass;
    assign la_data_out[5] = reg_test_fail;

    assign la_data_out[6] = peripheral_test_done;
    assign la_data_out[7] = peripheral_test_pass;
    assign la_data_out[8] = peripheral_test_fail;

    assign la_data_out[9] = ram_test_done;
    assign la_data_out[10] = ram_test_pass;
    assign la_data_out[11] = ram_test_fail;

    assign la_data_out[12] = ram_p1_done;
    assign la_data_out[13] = ram_p1_pass;
    assign la_data_out[14] = ram_p1_fail;

    assign la_data_out[15] = ram_p2_done;
    assign la_data_out[16] = ram_p2_pass;
    assign la_data_out[17] = ram_p2_fail;

    assign la_data_out[18] = ram_p3_done;
    assign la_data_out[19] = ram_p3_pass;
    assign la_data_out[20] = ram_p3_fail;

    assign la_data_out[21] = ram_p4_done;
    assign la_data_out[22] = ram_p4_pass;
    assign la_data_out[23] = ram_p4_fail;

    assign la_data_out[24] = first_error_valid;

    assign la_data_out[31:25] = '0;

    // Prevent Unused Inputs From Being Optimized Away
    (* keep *) logic unused;
    assign unused = |{
            gpio_in[33:1],
            la_data_in[31:1],
            la_oenb,
            peripheral_tested,
            peripheral_fail_bitmap,
            peripheral_count,
            first_peripheral_fail,
            first_fail_addr,
            first_fail_expected,
            first_fail_actual,
            current_test,
            current_peripheral,
            current_ram_word};

endmodule

`default_nettype wire
