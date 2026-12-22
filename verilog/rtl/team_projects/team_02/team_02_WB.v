/*
 * Copyright 2024 Purdue University
 * Author: Miguel Isrrael Teran, Aidan Jacobsen (misrrael@purdue.edu, jacobse7@purdue.edu)
 * SPDX-License-Identifier: Apache-2.0
 * See https://www.apache.org/licenses/LICENSE-2.0 for the license text.
 */

/* THIS FILE IS GENERATED, DO NOT EDIT */

`timescale			1ns/1ps
`default_nettype	none

`define				WB_AW		16


module team_02_WB (
`ifdef USE_POWER_PINS
    inout wire vccd1,
    inout wire vssd1,
`endif
    `WB_SLAVE_PORTS,
    input wire [38-1:0] gpio_in,
    output wire [38-1:0] gpio_out,
    output wire [38-1:0] gpio_oeb,
input wire nrst
);

    localparam EN_VAL_REG_OFFSET = `WB_AW'h0000;
    localparam DFT_REG_REG_OFFSET = `WB_AW'h0004;

    wire clk = clk_i;


    `WB_CTRL_SIGNALS

    wire [1-1:0] en;
    wire [32-1:0] dft_rdata;
    wire [32-1:0] dft_wdata;

    reg [1-1:0] EN_VAL_REG;
    assign en = EN_VAL_REG;
    `WB_REG(EN_VAL_REG, 0, 1)

    reg [32-1:0] DFT_REG_REG;
    assign dft_wdata = DFT_REG_REG[31:0];
    `WB_REG(DFT_REG_REG, 0, 32)

    assign IRQ = 1'b0;

    team_02 instance_to_wrap (
        .clk(clk),
        .nrst(nrst),
        .en(en),
        .dft_rdata(dft_rdata),
        .dft_wdata(dft_wdata),
        .gpio_in(gpio_in),
        .gpio_out(gpio_out),
`ifdef USE_POWER_PINS
        .gpio_oeb(gpio_oeb),
        .vccd1(vccd1),
        .vssd1(vssd1)
`else
        .gpio_oeb(gpio_oeb)
`endif
    );

    assign dat_o =
        (adr_i[`WB_AW-1:0] == EN_VAL_REG_OFFSET) ? EN_VAL_REG :
        (adr_i[`WB_AW-1:0] == DFT_REG_REG_OFFSET) ? DFT_REG_REG :
        32'hDEADBEEF;

    always @(posedge clk_i or posedge rst_i)
        if (rst_i)
            ack_o <= 1'b0;
        else if (wb_valid & ~ack_o)
            ack_o <= 1'b1;
        else
            ack_o <= 1'b0;

endmodule
