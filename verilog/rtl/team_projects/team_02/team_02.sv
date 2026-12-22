// $Id: $
// File name:   team_02.sv
// Created:     
// Author:      
// Description: 

`default_nettype none

module team_02 (
    `ifdef USE_POWER_PINS
        inout vccd1,	// User area 1 1.8V supply
        inout vssd1,	// User area 1 digital ground
    `endif
    // HW
    input logic clk, nrst,
    
    input logic en, //This signal is an enable signal for your chip. Your design should disable if this is low.
    
    // Logic Analyzer - Grant access to all 128 LA
    // input logic [31:0] la_data_in,
    // output logic [31:0] la_data_out,
    // input logic [31:0] la_oenb,


    // Wishbone master interface
    // output wire [31:0] ADR_O,
    // output wire [31:0] DAT_O,
    // output wire [3:0]  SEL_O,
    // output wire        WE_O,
    // output wire        STB_O,
    // output wire        CYC_O,
    // input wire [31:0]  DAT_I,
    // input wire         ACK_I,

    //DFT ports (DO NOT MODIFY)
    input  logic [31:0] dft_wdata,
    output logic [31:0] dft_rdata,

    // Caravel's 38 GPIOs
    input  logic [37:0] gpio_in, // Breakout Board Pins
    output logic [37:0] gpio_out, // Breakout Board Pins
    output logic [37:0] gpio_oeb // Active Low Output Enable
    
    /*
    * Add other I/O ports that you wish to interface with the
    * Wishbone bus to the management core. For examples you can 
    * add registers that can be written to with the Wishbone bus
    */

    // You can also have input registers controlled by the Caravel Harness's on chip processor
);
    assign dft_rdata = dft_wdata; //DO NOT MODIFY

    // assign {gpio_out[37:32], gpio_out[15:0]} = '0;
    assign gpio_out = '0;
    assign gpio_oeb = 32'h0000FFFF;

    // t02_vol_lut u_vol_lut (.clk(clk), .n_rst(nrst), .volume_i(gpio_in[15:0]), .q0p16_mult_o(gpio_out[31:16]));
    // t02_per_lut u_per_lut (.clk(clk), .n_rst(nrst), .note_i(gpio_in[15:0]), .rollover_o(gpio_out[31:16]));


endmodule