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


module team_00_WB (
`ifdef USE_POWER_PINS
    inout wire vccd1,
    inout wire vssd1,
`endif
    `WB_SLAVE_PORTS,
    input wire [32-1:0] la_data_in,
    output wire [32-1:0] la_data_out,
    input wire [32-1:0] la_oenb,
    input wire [38-1:0] gpio_in,
    output wire [38-1:0] gpio_out,
    output wire [38-1:0] gpio_oeb,
input wire nrst
);

    localparam EN_VAL_REG_OFFSET = `WB_AW'h0000;
    localparam DFT_REG_REG_OFFSET = `WB_AW'h0004;
    localparam PRESCALER_VAL_REG_OFFSET = `WB_AW'h0008;
    localparam IM_REG_OFFSET = `WB_AW'hFF00;
    localparam MIS_REG_OFFSET = `WB_AW'hFF04;
    localparam RIS_REG_OFFSET = `WB_AW'hFF08;
    localparam IC_REG_OFFSET = `WB_AW'hFF0C;

    wire clk = clk_i;


    `WB_CTRL_SIGNALS

    wire [1-1:0] en;
    wire [14-1:0] prescaler;
    wire [1-1:0] done;
    wire [32-1:0] dft_rdata;
    wire [32-1:0] dft_wdata;

    reg [1-1:0] EN_VAL_REG;
    assign en = EN_VAL_REG;
    `WB_REG(EN_VAL_REG, 0, 1)

    reg [32-1:0] DFT_REG_REG;
    wire [32-1:0] DFT_REG_WIRE;
    assign DFT_REG_WIRE[31:0] = dft_rdata;
    assign dft_wdata = DFT_REG_REG[31:0];
    `WB_REG(DFT_REG_REG, 0, 32)

    reg [14-1:0] PRESCALER_VAL_REG;
    assign prescaler = PRESCALER_VAL_REG;
    `WB_REG(PRESCALER_VAL_REG, 0, 14)

    reg [0:0] IM_REG;
    reg [0:0] IC_REG;
    reg [0:0] RIS_REG;

    `WB_MIS_REG(1)
    `WB_REG(IM_REG, 0, 1)
    `WB_IC_REG(1)

    wire [0:0] DONE_ASSERT = done;
    integer _i_;
    `WB_BLOCK(RIS_REG, 0) else begin
        for (_i_ = 0; _i_ < 1; _i_ = _i_ + 1) begin
            if (IC_REG[_i_]) RIS_REG[_i_] <= 1'b0;
            else if (DONE_ASSERT[_i_ - 0]) RIS_REG[_i_] <= 1'b1;
        end
    end

    assign IRQ = |MIS_REG;

    team_00 instance_to_wrap (
        .clk(clk),
        .nrst(nrst),
        .en(en),
        .prescaler(prescaler),
        .done(done),
        .dft_rdata(dft_rdata),
        .dft_wdata(dft_wdata),
        .la_data_in(la_data_in),
        .la_data_out(la_data_out),
        .la_oenb(la_oenb),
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
        (adr_i[`WB_AW-1:0] == DFT_REG_REG_OFFSET) ? DFT_REG_WIRE :
        (adr_i[`WB_AW-1:0] == PRESCALER_VAL_REG_OFFSET) ? PRESCALER_VAL_REG :
        (adr_i[`WB_AW-1:0] == IM_REG_OFFSET) ? IM_REG :
        (adr_i[`WB_AW-1:0] == MIS_REG_OFFSET) ? MIS_REG :
        (adr_i[`WB_AW-1:0] == RIS_REG_OFFSET) ? RIS_REG :
        32'hDEADBEEF;

    always @(posedge clk_i or posedge rst_i)
        if (rst_i)
            ack_o <= 1'b0;
        else if (wb_valid & ~ack_o)
            ack_o <= 1'b1;
        else
            ack_o <= 1'b0;

endmodule
