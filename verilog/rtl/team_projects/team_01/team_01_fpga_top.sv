// // Alex Weyer
// // 9/6/2026

// // FPGA top module for Team 01

// // ==============================================
// // uncomment these defines based on what you need
// // ask your PM about preprocessor directives
// `define DIV_CLK
// // `define PLL
// `define WB_SRAM
// `define LA_PORTS
// // `define WB_MASTER_PORTS
// // ==============================================

// `ifdef WB_SRAM
//     `ifndef WB_MASTER_PORTS
//         `define WB_MASTER_PORTS
//     `endif
// `endif

// `default_nettype none

// /*
//  * =========================================================================================
//  * DFT DISPLAY DRIVER INTERFACE SPECIFICATION
//  * =========================================================================================
//  * 
//  * 7-SEGMENT DISPLAY GLYPH LEGEND:
//  *   'P' : Test Passed                     '-' : Idle / Unstarted / Inactive
//  *   'F' : Test Failed                     ' ' : Blank / Off
//  *   'r' : Test Running / In-Progress      [0-F] : 32-bit or 4-bit Hexadecimal Values
//  *
//  * PUSHBUTTON SELECTION MATRIX (Priority order PB[5] -> PB[15]):
//  * -----------------------------------------------------------------------------------------
//  * PB Pin   | Display Target / Mode       | SS7 | SS6 | SS5 | SS4 | SS3 | SS2 | SS1 | SS0 
//  * ---------+-----------------------------+-----+-----+-----+-----+-----+-----+-----+-----
//  * Default  | Summary (Reg/Periph/RAM)    | OVERALL   | REG |     |PERIPH     | RAM |     
//  * PB[0]    | Active Start Trigger        | Controls test execution (must hold for results)
//  * PB[1]    | RAM March-X Pass Status     | P1  | P2  | P3  | P4  | OFF | OFF | OFF | OFF 
//  * PB[2]    | First Failing Address       | [------------ 32-bit Hex Address -------------]
//  * PB[3]    | First Expected Data Value   | [--------- 32-bit Hex Expected Value ---------]
//  * PB[4]    | First Actual Data Value     | [---------- 32-bit Hex Actual Value ----------]
//  * PB[5]    | Error XOR (Expected^Actual) | [------------ 32-bit Hex XOR Mask ------------]
//  * PB[6]    | Progress (Test ID / RAM)    |TSTID| OFF | OFF | OFF |    RAM Word     | OFF 
//  * PB[7]    | Peripheral Test Count       | OFF | OFF | OFF | OFF |Periph Cnt | OFF | OFF 
//  * PB[8]    | Fail Bitmap [31:0]          | [------- 32-bit Hex Fail Bitmap [31:0] -------]
//  * PB[9]    | Fail Bitmap [63:32]         | [------- 32-bit Hex Fail Bitmap [63:32] ------]
//  * PB[10]   | First Failing Peripheral    | [---------- 0x000000 -----------] | First Failing ID  
//  * PB[11]   | Register DFT Status         |  'r'| OFF | REG | OFF | OFF | OFF | OFF | OFF 
//  * PB[12]   | Peripheral DFT Status       |  'P'| OFF |PERIPH     | OFF | OFF | OFF | OFF 
//  * PB[13]   | RAM DFT Status              |  'r'| OFF | RAM | OFF | OFF | OFF | OFF | OFF 
//  * PB[14]   | Overall DFT Status          |  'P'| OFF |OVERALL    | OFF | OFF | OFF | OFF 
//  * PB[15]   | First Error Valid Flag      |  'F'| OFF |VALID| OFF | OFF | OFF | OFF | OFF 
//  * =========================================================================================
//  */

// module top (
//     // I/O ports
//     input  logic hwclk, reset,
//     input  logic [20:0] pb,
//     output logic [7:0] left, right,
//            ss7, ss6, ss5, ss4, ss3, ss2, ss1, ss0,
//     output logic red, green, blue
// );

//     // GPIOs
//     // Don't forget to wire these up to the FPGA I/Os above
//     logic [33:0] gpio_in, gpio_out, gpio_oeb;

//     logic pllclk;

// `ifdef LA_PORTS
//     // Logic Analyzer signals
//     logic [31:0] la_data_in;
//     logic [31:0] la_data_out;
//     logic [31:0] la_data_oenb;
// `endif
// `ifdef WB_MASTER_PORTS
//     // Wishbone Master signals
//     logic [31:0] wb_adr;
//     logic [31:0] wb_dat_m2s; // Master out / Slave in
//     logic [31:0] wb_dat_s2m; // Slave out / Master in
//     logic [3:0] wb_sel;
//     logic wb_we;
//     logic wb_stb;
//     logic wb_cyc;
//     logic wb_ack;
// `endif

//     // ============================
//     // EXTRA INTERNAL SIGNALS BELOW
//     // ============================

//     localparam CLK_DIV = 10000;

//     // DFT Test Results
//     logic test_done;
//     logic test_pass;
//     logic test_fail;

//     // Target DFT register
//     logic reg_test_done;
//     logic reg_test_pass;
//     logic reg_test_fail;

//     // Generic peripheral DFT test
//     logic peripheral_test_done;
//     logic peripheral_test_pass;
//     logic peripheral_test_fail;

//     logic [255:0] peripheral_tested;
//     logic [255:0] peripheral_fail_bitmap;

//     logic [8:0] peripheral_count;
//     logic [7:0] first_peripheral_fail;

//     // RAM BIST
//     logic ram_test_done;
//     logic ram_test_pass;
//     logic ram_test_fail;

//     // RAM March-X pass results
//     logic ram_p1_done;
//     logic ram_p1_pass;
//     logic ram_p1_fail;

//     logic ram_p2_done;
//     logic ram_p2_pass;
//     logic ram_p2_fail;

//     logic ram_p3_done;
//     logic ram_p3_pass;
//     logic ram_p3_fail;

//     logic ram_p4_done;
//     logic ram_p4_pass;
//     logic ram_p4_fail;

//     // First error information
//     logic first_error_valid;
//     logic [31:0] first_fail_addr;
//     logic [31:0] first_fail_expected;
//     logic [31:0] first_fail_actual;

//     // Progress/debug
//     logic [2:0] current_test;
//     logic [7:0] current_peripheral;
//     logic [31:0] current_ram_word;

//     // ============================
//     // EXTRA INTERNAL SIGNALS ABOVE
//     // ============================
  
//     // Team 01 Design Instance
//     team_01 team_01_inst (
// `ifdef LA_PORTS
//         //LA ports
//         .la_data_in(la_data_in),
//         .la_data_out(la_data_out),
//         .la_oenb(la_data_oenb),
// `endif
// `ifdef WB_MASTER_PORTS
//         // WB Master Ports (i.e., CPU teams)
//         // You could also instantiate RAM below if using SRAM
//         .ADR_O(wb_adr),
//         .DAT_O(wb_dat_m2s),
//         .SEL_O(wb_sel),
//         .WE_O(wb_we),
//         .STB_O(wb_stb),
//         .CYC_O(wb_cyc),
//         .ACK_I(wb_ack),
//         .DAT_I(wb_dat_s2m),
// `endif
//         .clk(pllclk),
//         .nrst(~reset),
//         .en(1'b1),

//         .gpio_in(gpio_in),
//         .gpio_out(gpio_out),
//         .gpio_oeb(gpio_oeb),

//         // =========================================
//         // Add other WB register ports below if used
//         // =========================================

//         // DFT Test Results
//         .test_done(test_done),
//         .test_pass(test_pass),
//         .test_fail(test_fail),
    
//         // Target DFT register
//         .reg_test_done(reg_test_done),
//         .reg_test_pass(reg_test_pass),
//         .reg_test_fail(reg_test_fail),
    
//         // Generic peripheral DFT test
//         .peripheral_test_done(peripheral_test_done),
//         .peripheral_test_pass(peripheral_test_pass),
//         .peripheral_test_fail(peripheral_test_fail),
    
//         .peripheral_tested(peripheral_tested),
//         .peripheral_fail_bitmap(peripheral_fail_bitmap),
    
//         .peripheral_count(peripheral_count),
//         .first_peripheral_fail(first_peripheral_fail),
    
//         // RAM BIST
//         .ram_test_done(ram_test_done),
//         .ram_test_pass(ram_test_pass),
//         .ram_test_fail(ram_test_fail),
    
//         // RAM March-X pass results
//         .ram_p1_done(ram_p1_done),
//         .ram_p1_pass(ram_p1_pass),
//         .ram_p1_fail(ram_p1_fail),

//         .ram_p2_done(ram_p2_done),
//         .ram_p2_pass(ram_p2_pass),
//         .ram_p2_fail(ram_p2_fail),

//         .ram_p3_done(ram_p3_done),
//         .ram_p3_pass(ram_p3_pass),
//         .ram_p3_fail(ram_p3_fail),

//         .ram_p4_done(ram_p4_done),
//         .ram_p4_pass(ram_p4_pass),
//         .ram_p4_fail(ram_p4_fail),
    
//         // First error information
//         .first_error_valid(first_error_valid),
//         .first_fail_addr(first_fail_addr),
//         .first_fail_expected(first_fail_expected),
//         .first_fail_actual(first_fail_actual),
    
//         // Progress/debug
//         .current_test(current_test),
//         .current_peripheral(current_peripheral),
//         .current_ram_word(current_ram_word)

//     );
    
//     // ==========================
//     // ADD EXTRA FPGA LOGIC BELOW
//     // ==========================

//     assign gpio_in = '0;
//     assign blue = !gpio_out[3]; //test done
//     assign green = gpio_out[4]; //test pass
//     assign red = gpio_out[5]; //test fail
//     assign la_data_in[0] = pb[0]; //start test

//     // assign {ss3, ss2, ss1, ss0} = la_data_out;
//     assign {left, right} = pb[1] ? la_data_out[15:0] :
//                            pb[2] ? la_data_out[31:16] : current_test[2:0];

//     dft_display_driver display_inst (
//         .clk(sclk), .rst(reset),
//         .la_data_out(la_data_out),
//         .current_test(current_test),
//         .first_error_valid(first_error_valid),
//         .first_fail_addr(first_fail_addr),
//         .first_fail_expected(first_fail_expected),
//         .first_fail_actual(first_fail_actual),
//         .peripheral_tested(peripheral_tested),
//         .peripheral_fail_bitmap(peripheral_fail_bitmap),
//         .peripheral_count(peripheral_count),
//         .first_peripheral_fail(first_peripheral_fail),
//         .current_ram_word(current_ram_word),
//         .pb(pb), .ss7(ss7), .ss6(ss6), .ss5(ss5), .ss4(ss4),
//         .ss3(ss3), .ss2(ss2), .ss1(ss1), .ss0(ss0)
//     );

//     // la_data_out[0] : done
//     // la_data_out[1] : pass
//     // la_data_out[2] : fail
//     // la_data_out[3] : reg_done
//     // la_data_out[4] : reg_pass
//     // la_data_out[5] : reg_fail
//     // la_data_out[6] : periph_done
//     // la_data_out[7] : periph_pass
//     // la_data_out[8] : periph_fail
//     // la_data_out[9] : ram_done
//     // la_data_out[10]: ram_pass
//     // la_data_out[11]: ram_fail
//     // la_data_out[12]: ram_p1_done
//     // la_data_out[13]: ram_p1_pass
//     // la_data_out[14]: ram_p1_fail
//     // la_data_out[15]: ram_p2_done
//     // la_data_out[16]: ram_p2_pass
//     // la_data_out[17]: ram_p2_fail
//     // la_data_out[18]: ram_p3_done
//     // la_data_out[19]: ram_p3_pass
//     // la_data_out[20]: ram_p3_fail
//     // la_data_out[21]: ram_p4_done
//     // la_data_out[22]: ram_p4_pass
//     // la_data_out[23]: ram_p4_fail
//     // la_data_out[24]: first_err_valid

// `ifdef DIV_CLK
//     //clock divider
//     logic sclk;
//     logic [31:0] count_d, count_q;

//     always_ff @(posedge hwclk, posedge reset) begin
//         if (reset) begin
//             count_q <= '0;
//         end else begin
//             count_q <= count_d;
//         end
//     end

//     always_comb begin
//         count_d = count_q + 1;
//         sclk = 1'b0;
//         if (count_q >= CLK_DIV) begin
//             sclk = 1'b1;
//             count_d = '0;
//         end
//     end
// `endif
// `ifndef DIV_CLK
//     logic sclk; //slow clock
//     assign sclk = hwclk;
// `endif

//     // ==========================
//     // ADD EXTRA FPGA LOGIC ABOVE
//     // ==========================

// `ifdef WB_SRAM
//     // logic sram_sel, sram_ack;
//     // logic [31:0] sram_dat_s2m;
//     // // Match top 20 bits for 0x3300_0xxx range
//     // assign sram_sel = (wb_adr[31:12] == 20'h33000);
//     // // Gate STB to SRAM only when address matches
//     // logic sram_stb;
//     // assign sram_stb = wb_stb && sram_sel;
//     // // Fallback response for unmapped/out-of-bounds addresses
//     // logic unmapped_access, unmapped_ack;
//     // assign unmapped_access = wb_cyc && wb_stb && !sram_sel;
//     // // Single-cycle ACK generation for out-of-bounds accesses
//     // always_ff @(posedge sclk, posedge reset) begin
//     //     if (reset) begin
//     //         unmapped_ack <= 1'b0;
//     //     end else begin
//     //         // Pulse ACK for 1 cycle on unmapped access, then drop it to prevent repeat ACKs
//     //         unmapped_ack <= unmapped_access && !unmapped_ack;
//     //     end
//     // end
//     // // Route ACK and DAT back to master
//     // assign wb_ack     = sram_sel ? sram_ack : unmapped_ack;
//     // assign wb_dat_s2m = sram_sel ? sram_dat_s2m : 32'hDEAD_BEEF; // Read back DEADBEEF on illegal read
//     // // SRAM instantiation
//     // CF_SRAM_1024x32_wb_wrapper sram (
//     //     .wb_clk_i(sclk),
//     //     .wb_rst_i(reset),
//     //     // Wishbone Slave Interface
//     //     .wbs_stb_i(sram_stb),
//     //     .wbs_cyc_i(wb_cyc),
//     //     .wbs_we_i(wb_we),
//     //     .wbs_sel_i(wb_sel),
//     //     .wbs_dat_i(wb_dat_m2s),
//     //     .wbs_adr_i(wb_adr),
//     //     .wbs_ack_o(sram_ack),
//     //     .wbs_dat_o(sram_dat_s2m)
//     // );

//     logic sram_sel, sram_ack;
//     logic [31:0] sram_dat_s2m;
//     // Match top 18 bits for 0x3300_Xxxx range
//     assign sram_sel = (wb_adr[31:14] == (32'h3300_0000 >> 14));
//     // Gate STB to SRAM only when address matches
//     logic sram_stb;
//     assign sram_stb = wb_stb && sram_sel;
//     // Fallback response for unmapped/out-of-bounds addresses
//     logic unmapped_access, unmapped_ack;
//     assign unmapped_access = wb_cyc && wb_stb && !sram_sel;
//     // Single-cycle ACK generation for out-of-bounds accesses
//     always_ff @(posedge pllclk, posedge reset) begin
//         if (reset) begin
//             unmapped_ack <= 1'b0;
//         end else begin
//             // Pulse ACK for 1 cycle on unmapped access, then drop it to prevent repeat ACKs
//             unmapped_ack <= unmapped_access && !unmapped_ack;
//         end
//     end
//     // Route ACK and DAT back to master
//     assign wb_ack     = sram_sel ? sram_ack : unmapped_ack;
//     assign wb_dat_s2m = sram_sel ? sram_dat_s2m : 32'hDEAD_BEEF; // Read back DEADBEEF on illegal read
//     // SRAM instantiation
//     CF_SRAM_4096x32 sram (
//         .wb_clk_i(pllclk),
//         .wb_rst_i(reset),
//         // Wishbone Slave Interface
//         .wbs_stb_i(sram_stb),
//         .wbs_cyc_i(wb_cyc),
//         .wbs_we_i(wb_we),
//         .wbs_sel_i(wb_sel),
//         .wbs_dat_i(wb_dat_m2s),
//         .wbs_adr_i(wb_adr),
//         .wbs_ack_o(sram_ack),
//         .wbs_dat_o(sram_dat_s2m)
//     );
// `endif

// `ifdef PLL
// // Example calculation (SIMPLE):
// //
// //    Fref * (DIVF + 1)
// // ---------------------------- = out
// //    2^(DIVQ + 2) * (DIVR + 1)
// //
// //     12  *  (95 + 1)
// // ---------------------------- = 288
// //      2^(0 + 2) * (0 + 1)

// // Example calculation (PHASE_AND_DELAY):
// // 
// //      Fref * (DIVF + 1)
// //   ---------------------------- = out
// //          (DIVR + 1)
// //
// //       12  * (21 + 1)
// //   ---------------------------- = 264
// //          ( 0 + 1 )

// // As an example, we want the serial clock for the UART to be about 2 * 16 * 115200 = 3686400
// //       12  * ( 3 + 1)
// //   ---------------------------- = 3692307.7  (within 0.16% of target)
// //          (12 + 1 )


// // FOR PLL INSTANCE BELOW: Setting the clock frequency to 40 MHz
// //       12  * (9 + 1)
// //   ---------------------------- = 40
// //          ( 2 + 1 )


//     /* The PLL instance */
//     wire BYPASS = 0;
//     wire RESETB = 1;
//     wire serclk;
//     SB_PLL40_CORE #(
//         .FEEDBACK_PATH("PHASE_AND_DELAY"),
//         .DELAY_ADJUSTMENT_MODE_FEEDBACK("FIXED"),
//         .DELAY_ADJUSTMENT_MODE_RELATIVE("FIXED"),
//         .PLLOUT_SELECT("SHIFTREG_0deg"),
//         .SHIFTREG_DIV_MODE(1'b0), // 0 => div-by-4; 1 => div-by-7
//         .FDA_FEEDBACK(4'b0000),
//         .FDA_RELATIVE(4'b0000),
//         .DIVR(4'd2),
//         .DIVF(7'd9),
//         .DIVQ(3'd0),
//         .FILTER_RANGE(3'b001), // 1
//     ) pll (
//         .REFERENCECLK (hwclk),
//         .PLLOUTCORE   (pllclk),
//         .BYPASS       (BYPASS),
//         .RESETB       (RESETB)
//         //.LOCK (LOCK)
//     );
// `else
//     assign pllclk = hwclk; //bypass
// `endif

// endmodule








// Alex Weyer
// 9/6/2026

// FPGA top module for Team 01

// ==============================================
// uncomment these defines based on what you need
// ask your PM about preprocessor directives
`define PLL 40 //set clock frequency (MHz)
`define WB_SRAM
`define LA_PORTS
// `define WB_MASTER_PORTS
// ==============================================

`ifdef WB_SRAM
    `ifndef WB_MASTER_PORTS
        `define WB_MASTER_PORTS
    `endif
`endif

`default_nettype none

/*
 * =========================================================================================
 * DFT DISPLAY DRIVER INTERFACE SPECIFICATION
 * =========================================================================================
 * 
 * 7-SEGMENT DISPLAY GLYPH LEGEND:
 *   'P' : Test Passed                     '-' : Idle / Unstarted / Inactive
 *   'F' : Test Failed                     ' ' : Blank / Off
 *   'r' : Test Running / In-Progress      [0-F] : 32-bit or 4-bit Hexadecimal Values
 *
 * PUSHBUTTON SELECTION MATRIX (Priority order PB[5] -> PB[15]):
 * -----------------------------------------------------------------------------------------
 * PB Pin   | Display Target / Mode       | SS7 | SS6 | SS5 | SS4 | SS3 | SS2 | SS1 | SS0 
 * ---------+-----------------------------+-----+-----+-----+-----+-----+-----+-----+-----
 * Default  | Summary (Reg/Periph/RAM)    | OVERALL   | REG |     |PERIPH     | RAM |     
 * PB[0]    | Active Start Trigger        | Controls test execution (must hold for results)
 * PB[1]    | RAM March-X Pass Status     | P1  | P2  | P3  | P4  | OFF | OFF | OFF | OFF 
 * PB[2]    | First Failing Address       | [------------ 32-bit Hex Address -------------]
 * PB[3]    | First Expected Data Value   | [--------- 32-bit Hex Expected Value ---------]
 * PB[4]    | First Actual Data Value     | [---------- 32-bit Hex Actual Value ----------]
 * PB[5]    | Error XOR (Expected^Actual) | [------------ 32-bit Hex XOR Mask ------------]
 * PB[6]    | Progress (Test ID / RAM)    |TSTID| OFF | OFF | OFF |    RAM Word     | OFF 
 * PB[7]    | Peripheral Test Count       | OFF | OFF | OFF | OFF |Periph Cnt | OFF | OFF 
 * PB[8]    | Fail Bitmap [31:0]          | [------- 32-bit Hex Fail Bitmap [31:0] -------]
 * PB[9]    | Fail Bitmap [63:32]         | [------- 32-bit Hex Fail Bitmap [63:32] ------]
 * PB[10]   | First Failing Peripheral    | [---------- 0x000000 -----------] | First Failing ID  
 * PB[11]   | Register DFT Status         |  'r'| OFF | REG | OFF | OFF | OFF | OFF | OFF 
 * PB[12]   | Peripheral DFT Status       |  'P'| OFF |PERIPH     | OFF | OFF | OFF | OFF 
 * PB[13]   | RAM DFT Status              |  'r'| OFF | RAM | OFF | OFF | OFF | OFF | OFF 
 * PB[14]   | Overall DFT Status          |  'P'| OFF |OVERALL    | OFF | OFF | OFF | OFF 
 * PB[15]   | First Error Valid Flag      |  'F'| OFF |VALID| OFF | OFF | OFF | OFF | OFF 
 * =========================================================================================
 */

module top (
    // I/O ports
    input  logic hwclk, reset,
    input  logic [20:0] pb,
    output logic [7:0] left, right,
           ss7, ss6, ss5, ss4, ss3, ss2, ss1, ss0,
    output logic red, green, blue
);

    // GPIOs
    // Don't forget to wire these up to the FPGA I/Os above
    logic [37:0] gpio_in, gpio_out, gpio_oeb;

    logic pllclk;

`ifdef LA_PORTS
    // Logic Analyzer signals
    logic [31:0] la_data_in;
    logic [31:0] la_data_out;
    logic [31:0] la_data_oenb;
`endif
`ifdef WB_MASTER_PORTS
    // Wishbone Master signals (Team 01 -> Arbitrator)
    logic [31:0] wb_adr;
    logic [31:0] wb_dat_m2s; // Master out / Slave in
    logic [31:0] wb_dat_s2m; // Slave out / Master in
    logic [3:0]  wb_sel;
    logic        wb_we;
    logic        wb_stb;
    logic        wb_cyc;
    logic        wb_ack;
`endif

`ifdef WB_SRAM
    localparam int DECODER_NUM_TEAMS = 0; // Adjust if wishbone_decoder uses 1-based team count

    // Arbitrator <-> Decoder interconnect
    logic        wbs_ack_o_m;
    logic [31:0] wbs_dat_o_m;
    logic        wbs_cyc_i_m;
    logic        wbs_stb_i_m;
    logic        wbs_we_i_m;
    logic [31:0] wbs_adr_i_m;
    logic [31:0] wbs_dat_i_m;
    logic [3:0]  wbs_sel_i_m;

    // Decoder <-> RAM interconnect
    logic        wbs_ack_i_ram;
    logic [31:0] wbs_dat_i_ram;
    logic        wbs_cyc_o_ram;
    logic        wbs_stb_o_ram;
    logic        wbs_we_o_ram;
    logic [31:0] wbs_adr_o_ram;
    logic [31:0] wbs_dat_o_ram;
    logic [3:0]  wbs_sel_o_ram;

    // Tie off unused peripheral return signals (LA, GPIO, and team slots)
    logic [DECODER_NUM_TEAMS:0]      wbs_ack_i_projects;
    logic [32*(DECODER_NUM_TEAMS+1)-1:0] wbs_dat_i_projects_flat;
    logic                            wbs_ack_i_la;
    logic [31:0]                     wbs_dat_i_la;
    logic                            wbs_ack_i_gpio;
    logic [31:0]                     wbs_dat_i_gpio;

    // Unused peripheral forward outputs from decoder
    logic [DECODER_NUM_TEAMS:0]      wbs_cyc_o_projects_unused;
    logic [DECODER_NUM_TEAMS:0]      wbs_stb_o_projects_unused;
    logic [DECODER_NUM_TEAMS:0]      wbs_we_o_projects_unused;
    logic [32*(DECODER_NUM_TEAMS+1)-1:0] wbs_adr_o_projects_unused;
    logic [32*(DECODER_NUM_TEAMS+1)-1:0] wbs_dat_o_projects_unused;
    logic [4*(DECODER_NUM_TEAMS+1)-1:0]  wbs_sel_o_projects_unused;

    logic        wbs_cyc_o_la_unused,   wbs_stb_o_la_unused,   wbs_we_o_la_unused;
    logic [31:0] wbs_adr_o_la_unused,   wbs_dat_o_la_unused;
    logic [3:0]  wbs_sel_o_la_unused;

    logic        wbs_cyc_o_gpio_unused, wbs_stb_o_gpio_unused, wbs_we_o_gpio_unused;
    logic [31:0] wbs_adr_o_gpio_unused, wbs_dat_o_gpio_unused;
    logic [3:0]  wbs_sel_o_gpio_unused;

    assign wbs_ack_i_projects      = '1;
    assign wbs_dat_i_projects_flat = '0;
    assign wbs_ack_i_la            = 1'b1;
    assign wbs_dat_i_la            = 32'hDEADBEEF;
    assign wbs_ack_i_gpio          = 1'b1;
    assign wbs_dat_i_gpio          = 32'hDEADBEEF;
`endif

    // ============================
    // EXTRA INTERNAL SIGNALS BELOW
    // ============================

    localparam CLK_DIV = 10000;

    // DFT Test Results
    logic test_done;
    logic test_pass;
    logic test_fail;

    // Target DFT register
    logic reg_test_done;
    logic reg_test_pass;
    logic reg_test_fail;

    // Generic peripheral DFT test
    logic peripheral_test_done;
    logic peripheral_test_pass;
    logic peripheral_test_fail;

    logic [255:0] peripheral_tested;
    logic [255:0] peripheral_fail_bitmap;

    logic [8:0] peripheral_count;
    logic [7:0] first_peripheral_fail;

    // RAM BIST
    logic ram_test_done;
    logic ram_test_pass;
    logic ram_test_fail;

    // RAM March-X pass results
    logic ram_p1_done;
    logic ram_p1_pass;
    logic ram_p1_fail;

    logic ram_p2_done;
    logic ram_p2_pass;
    logic ram_p2_fail;

    logic ram_p3_done;
    logic ram_p3_pass;
    logic ram_p3_fail;

    logic ram_p4_done;
    logic ram_p4_pass;
    logic ram_p4_fail;

    // First error information
    logic first_error_valid;
    logic [31:0] first_fail_addr;
    logic [31:0] first_fail_expected;
    logic [31:0] first_fail_actual;

    // Progress/debug
    logic [2:0] current_test;
    logic [7:0] current_peripheral;
    logic [31:0] current_ram_word;
    
    // ============================
    // EXTRA INTERNAL SIGNALS ABOVE
    // ============================
  
    // Team 01 Design Instance
    team_01 team_01_inst (
`ifdef LA_PORTS
        //LA ports
        .la_data_in(la_data_in),
        .la_data_out(la_data_out),
        .la_oenb(la_data_oenb),
`endif
`ifdef WB_MASTER_PORTS
        // WB Master Ports (i.e., CPU teams)
        .ADR_O(wb_adr),
        .DAT_O(wb_dat_m2s),
        .SEL_O(wb_sel),
        .WE_O(wb_we),
        .STB_O(wb_stb),
        .CYC_O(wb_cyc),
        .ACK_I(wb_ack),
        .DAT_I(wb_dat_s2m),
`endif
        .clk(pllclk),
        .nrst(~reset),
        .en(1'b1),

        .gpio_in(gpio_in),
        .gpio_out(gpio_out),
        .gpio_oeb(gpio_oeb),

        // =========================================
        // Add other WB register ports below if used
        // =========================================

        // DFT Test Results
        .test_done(test_done),
        .test_pass(test_pass),
        .test_fail(test_fail),
    
        // Target DFT register
        .reg_test_done(reg_test_done),
        .reg_test_pass(reg_test_pass),
        .reg_test_fail(reg_test_fail),
    
        // Generic peripheral DFT test
        .peripheral_test_done(peripheral_test_done),
        .peripheral_test_pass(peripheral_test_pass),
        .peripheral_test_fail(peripheral_test_fail),
    
        .peripheral_tested(peripheral_tested),
        .peripheral_fail_bitmap(peripheral_fail_bitmap),
    
        .peripheral_count(peripheral_count),
        .first_peripheral_fail(first_peripheral_fail),
    
        // RAM BIST
        .ram_test_done(ram_test_done),
        .ram_test_pass(ram_test_pass),
        .ram_test_fail(ram_test_fail),
    
        // RAM March-X pass results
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
    
        // First error information
        .first_error_valid(first_error_valid),
        .first_fail_addr(first_fail_addr),
        .first_fail_expected(first_fail_expected),
        .first_fail_actual(first_fail_actual),
    
        // Progress/debug
        .current_test(current_test),
        .current_peripheral(current_peripheral),
        .current_ram_word(current_ram_word)

    );

    // ==========================
    // ADD EXTRA FPGA LOGIC BELOW
    // ==========================

    assign gpio_in = '0;
    assign blue = !gpio_out[3]; //test done
    assign green = gpio_out[4]; //test pass
    assign red = gpio_out[5]; //test fail
    assign la_data_in[0] = pb[0]; //start test

    // assign {ss3, ss2, ss1, ss0} = la_data_out;
    assign {left, right} = pb[1] ? la_data_out[15:0] :
                           pb[2] ? la_data_out[31:16] : current_test[2:0];

    dft_display_driver display_inst (
        .clk(sclk), .rst(reset),
        .la_data_out(la_data_out),
        .current_test(current_test),
        .first_error_valid(first_error_valid),
        .first_fail_addr(first_fail_addr),
        .first_fail_expected(first_fail_expected),
        .first_fail_actual(first_fail_actual),
        .peripheral_tested(peripheral_tested),
        .peripheral_fail_bitmap(peripheral_fail_bitmap),
        .peripheral_count(peripheral_count),
        .first_peripheral_fail(first_peripheral_fail),
        .current_ram_word(current_ram_word),
        .pb(pb), .ss7(ss7), .ss6(ss6), .ss5(ss5), .ss4(ss4),
        .ss3(ss3), .ss2(ss2), .ss1(ss1), .ss0(ss0)
    );

    // la_data_out[0] : done
    // la_data_out[1] : pass
    // la_data_out[2] : fail
    // la_data_out[3] : reg_done
    // la_data_out[4] : reg_pass
    // la_data_out[5] : reg_fail
    // la_data_out[6] : periph_done
    // la_data_out[7] : periph_pass
    // la_data_out[8] : periph_fail
    // la_data_out[9] : ram_done
    // la_data_out[10]: ram_pass
    // la_data_out[11]: ram_fail
    // la_data_out[12]: ram_p1_done
    // la_data_out[13]: ram_p1_pass
    // la_data_out[14]: ram_p1_fail
    // la_data_out[15]: ram_p2_done
    // la_data_out[16]: ram_p2_pass
    // la_data_out[17]: ram_p2_fail
    // la_data_out[18]: ram_p3_done
    // la_data_out[19]: ram_p3_pass
    // la_data_out[20]: ram_p3_fail
    // la_data_out[21]: ram_p4_done
    // la_data_out[22]: ram_p4_pass
    // la_data_out[23]: ram_p4_fail
    // la_data_out[24]: first_err_valid

`ifdef DIV_CLK
    //clock divider
    logic sclk;
    logic [31:0] count_d, count_q;

    always_ff @(posedge hwclk, posedge reset) begin
        if (reset) begin
            count_q <= '0;
        end else begin
            count_q <= count_d;
        end
    end

    always_comb begin
        count_d = count_q + 1;
        sclk = 1'b0;
        if (count_q >= CLK_DIV) begin
            sclk = 1'b1;
            count_d = '0;
        end
    end
`endif
`ifndef DIV_CLK
    logic sclk; //slow clock
    assign sclk = hwclk;
`endif

    // ==========================
    // ADD EXTRA FPGA LOGIC ABOVE
    // ==========================

`ifdef PLL
    pll pll_inst (
        .clock_in(hwclk),
        .clock_out(pllclk),
        .locked()
    );
`else
    assign pllclk = hwclk; //bypass
`endif

`ifdef WB_SRAM
    // Wishbone Arbitrator (single Wishbone master: team_01)
    wishbone_arbitrator #(
        .NUM_MANAGERS(1)
    ) wb_arbitrator (
        .CLK(pllclk),
        .nRST(~reset),

        // Manager (team_01) to arbitrator
        .A_ADR_I(wb_adr),
        .A_DAT_I(wb_dat_m2s),
        .A_SEL_I(wb_sel),
        .A_WE_I(wb_we),
        .A_STB_I(wb_stb),
        .A_CYC_I(wb_cyc),

        // Arbitrator to manager (team_01)
        .A_DAT_O(wb_dat_s2m),
        .A_ACK_O(wb_ack),

        // Arbitrator to peripheral (decoder)
        .DAT_I(wbs_dat_o_m),
        .ACK_I(wbs_ack_o_m),

        .ADR_O(wbs_adr_i_m),
        .DAT_O(wbs_dat_i_m),
        .SEL_O(wbs_sel_i_m),
        .WE_O(wbs_we_i_m),
        .STB_O(wbs_stb_i_m),
        .CYC_O(wbs_cyc_i_m)
    );

    // Wishbone Decoder
    wishbone_decoder #(
        .NUM_TEAMS(DECODER_NUM_TEAMS)
    ) wb_decoder (
        .CLK(pllclk),
        .nRST(~reset),

        // Muxxing signals that go to manager (via arbitrator)
        .wbs_ack_i_periph({wbs_ack_i_projects, wbs_ack_i_la, wbs_ack_i_gpio, wbs_ack_i_ram}),
        .wbs_dat_i_periph({wbs_dat_i_projects_flat, wbs_dat_i_la, wbs_dat_i_gpio, wbs_dat_i_ram}),

        .wbs_ack_o_m(wbs_ack_o_m),
        .wbs_dat_o_m(wbs_dat_o_m),

        // Muxxing signals that come from manager (via arbitrator)
        .wbs_cyc_i_m_in(wbs_cyc_i_m),
        .wbs_stb_i_m_in(wbs_stb_i_m),
        .wbs_we_i_m_in(wbs_we_i_m),
        .wbs_adr_i_m_in(wbs_adr_i_m),
        .wbs_dat_i_m_in(wbs_dat_i_m),
        .wbs_sel_i_m_in(wbs_sel_i_m),

        .wbs_cyc_o_periph({wbs_cyc_o_projects_unused, wbs_cyc_o_la_unused, wbs_cyc_o_gpio_unused, wbs_cyc_o_ram}),
        .wbs_stb_o_periph({wbs_stb_o_projects_unused, wbs_stb_o_la_unused, wbs_stb_o_gpio_unused, wbs_stb_o_ram}),
        .wbs_we_o_periph({wbs_we_o_projects_unused, wbs_we_o_la_unused, wbs_we_o_gpio_unused, wbs_we_o_ram}),
        .wbs_adr_o_periph({wbs_adr_o_projects_unused, wbs_adr_o_la_unused, wbs_adr_o_gpio_unused, wbs_adr_o_ram}),
        .wbs_dat_o_periph({wbs_dat_o_projects_unused, wbs_dat_o_la_unused, wbs_dat_o_gpio_unused, wbs_dat_o_ram}),
        .wbs_sel_o_periph({wbs_sel_o_projects_unused, wbs_sel_o_la_unused, wbs_sel_o_gpio_unused, wbs_sel_o_ram})
    );

    // SRAM instantiation (4096x32)
    CF_SRAM_4096x32 sram (
        .wb_clk_i(pllclk),
        .wb_rst_i(reset),

        // Wishbone Slave Interface
        .wbs_stb_i(wbs_stb_o_ram),
        .wbs_cyc_i(wbs_cyc_o_ram),
        .wbs_we_i(wbs_we_o_ram),
        .wbs_sel_i(wbs_sel_o_ram),
        .wbs_dat_i(wbs_dat_o_ram),
        .wbs_adr_i(wbs_adr_o_ram),
        .wbs_ack_o(wbs_ack_i_ram),
        .wbs_dat_o(wbs_dat_i_ram)
    );
`endif

endmodule

`default_nettype wire

module dft_display_driver (
    input  wire        clk,
    input  wire        rst,
    input  wire [31:0] la_data_out,
    input  wire [2:0]  current_test,

    // DFT debug information
    input  wire        first_error_valid,
    input  wire [31:0] first_fail_addr,
    input  wire [31:0] first_fail_expected,
    input  wire [31:0] first_fail_actual,
    input  wire [255:0] peripheral_tested,
    input  wire [255:0] peripheral_fail_bitmap,
    input  wire [8:0]   peripheral_count,
    input  wire [7:0]   first_peripheral_fail,
    input  wire [31:0] current_ram_word,
    input  wire [20:0] pb,
    output reg [7:0] ss7,
    output reg [7:0] ss6,
    output reg [7:0] ss5,
    output reg [7:0] ss4,
    output reg [7:0] ss3,
    output reg [7:0] ss2,
    output reg [7:0] ss1,
    output reg [7:0] ss0
);

    // Active-HIGH seven-segment encoding
    // {dp, g, f, e, d, c, b, a}

    localparam [7:0] HEX_0   = 8'b00111111;
    localparam [7:0] HEX_1   = 8'b00000110;
    localparam [7:0] HEX_2   = 8'b01011011;
    localparam [7:0] HEX_3   = 8'b01001111;
    localparam [7:0] HEX_4   = 8'b01100110;
    localparam [7:0] HEX_5   = 8'b01101101;
    localparam [7:0] HEX_6   = 8'b01111101;
    localparam [7:0] HEX_7   = 8'b00000111;
    localparam [7:0] HEX_8   = 8'b01111111;
    localparam [7:0] HEX_9   = 8'b01101111;
    localparam [7:0] HEX_A   = 8'b01110111;
    localparam [7:0] HEX_B   = 8'b01111100;
    localparam [7:0] HEX_C   = 8'b00111001;
    localparam [7:0] HEX_D   = 8'b01011110;
    localparam [7:0] HEX_E   = 8'b01111001;
    localparam [7:0] HEX_F   = 8'b01110001;
    localparam [7:0] HEX_P   = 8'b01110011;
    localparam [7:0] HEX_R   = 8'b01010000;
    localparam [7:0] HEX_I   = 8'b00000110;
    localparam [7:0] HEX_OFF = 8'b00000000;
    localparam [7:0] HEX_DASH = 8'b01000000;

    // Status decoder
    function automatic [7:0] status_glyph (input done, input pass, input fail);
        begin
            if (fail) status_glyph = HEX_F;
            else if (pass) status_glyph = HEX_P;
            else if (!done && pb[0]) status_glyph = HEX_R;
            else status_glyph = HEX_DASH;
        end
    endfunction

    wire [7:0] overall_glyph = status_glyph(la_data_out[0], la_data_out[1], la_data_out[2]);
    wire [7:0] reg_glyph = status_glyph(la_data_out[3], la_data_out[4], la_data_out[5]);
    wire [7:0] periph_glyph = status_glyph(la_data_out[6], la_data_out[7], la_data_out[8]);
    wire [7:0] ram_glyph = status_glyph(la_data_out[9], la_data_out[10], la_data_out[11]);
    wire [7:0] march_p1_glyph = status_glyph(la_data_out[12], la_data_out[13], la_data_out[14]);
    wire [7:0] march_p2_glyph =status_glyph(la_data_out[15], la_data_out[16], la_data_out[17]);
    wire [7:0] march_p3_glyph =status_glyph(la_data_out[18], la_data_out[19], la_data_out[20]);
    wire [7:0] march_p4_glyph =status_glyph(la_data_out[21], la_data_out[22], la_data_out[23]);

    // Hexadecimal digit decoder
    function automatic [7:0] hex_glyph(input [3:0] value);
        begin
            case (value)
                4'h0: hex_glyph = HEX_0;
                4'h1: hex_glyph = HEX_1;
                4'h2: hex_glyph = HEX_2;
                4'h3: hex_glyph = HEX_3;
                4'h4: hex_glyph = HEX_4;
                4'h5: hex_glyph = HEX_5;
                4'h6: hex_glyph = HEX_6;
                4'h7: hex_glyph = HEX_7;
                4'h8: hex_glyph = HEX_8;
                4'h9: hex_glyph = HEX_9;
                4'hA: hex_glyph = HEX_A;
                4'hB: hex_glyph = HEX_B;
                4'hC: hex_glyph = HEX_C;
                4'hD: hex_glyph = HEX_D;
                4'hE: hex_glyph = HEX_E;
                4'hF: hex_glyph = HEX_F;
            endcase
        end
    endfunction

    // Display a 32-bit hexadecimal value
    // ss7 ... ss0 = most significant -> least significant
    task automatic display_hex32(input [31:0] value);
        begin
            ss7 <= hex_glyph(value[31:28]);
            ss6 <= hex_glyph(value[27:24]);
            ss5 <= hex_glyph(value[23:20]);
            ss4 <= hex_glyph(value[19:16]);
            ss3 <= hex_glyph(value[15:12]);
            ss2 <= hex_glyph(value[11:8]);
            ss1 <= hex_glyph(value[7:4]);
            ss0 <= hex_glyph(value[3:0]);
        end
    endtask

    // Display
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            ss7 <= HEX_OFF;
            ss6 <= HEX_OFF;
            ss5 <= HEX_OFF;
            ss4 <= HEX_OFF;
            ss3 <= HEX_OFF;
            ss2 <= HEX_OFF;
            ss1 <= HEX_OFF;
            ss0 <= HEX_OFF;
        end
        // PB5: Expected ^ Actual
        else if (pb[5]) begin
            display_hex32(first_fail_expected ^ first_fail_actual);
        end
        // PB4: Actual value
        else if (pb[4]) begin
            display_hex32(first_fail_actual);
        end
        // PB3: Expected value
        else if (pb[3]) begin
            display_hex32(first_fail_expected);
        end
        // PB2: First failing address
        else if (pb[2]) begin
            display_hex32(first_fail_addr);
        end
        // PB1: March-X P1-P4 results
        else if (pb[1]) begin
            ss7 <= march_p1_glyph;
            ss6 <= march_p2_glyph;
            ss5 <= march_p3_glyph;
            ss4 <= march_p4_glyph;

            ss3 <= HEX_OFF;
            ss2 <= HEX_OFF;
            ss1 <= HEX_OFF;
            ss0 <= HEX_OFF;
        end
        // PB6: Current test / RAM progress
        // Upper four digits: current test
        // Lower four digits: current RAM word
        else if (pb[6]) begin
            ss7 <= hex_glyph({1'b0, current_test});
            ss6 <= HEX_OFF;
            ss5 <= HEX_OFF;

            ss4 <= hex_glyph(current_ram_word[15:12]);
            ss3 <= hex_glyph(current_ram_word[11:8]);
            ss2 <= hex_glyph(current_ram_word[7:4]);
            ss1 <= hex_glyph(current_ram_word[3:0]);
            ss0 <= HEX_OFF;
        end
        // PB7: Peripheral progress
        // Shows the number of peripherals tested.
        else if (pb[7]) begin
            ss7 <= HEX_OFF;
            ss6 <= HEX_OFF;
            ss5 <= HEX_OFF;
            ss4 <= HEX_OFF;

            ss3 <= hex_glyph(peripheral_count[8:4]);
            ss2 <= hex_glyph(peripheral_count[3:0]);
            ss1 <= HEX_OFF;
            ss0 <= HEX_OFF;
        end
        // PB8: Peripheral fail bitmap, low 8 peripherals
        else if (pb[8]) begin
            display_hex32({224'b0, peripheral_fail_bitmap[31:0]});
        end
        // PB9: Peripheral fail bitmap, next 8 peripherals
        else if (pb[9]) begin
            display_hex32({224'b0, peripheral_fail_bitmap[63:32]});
        end
        // PB10: First peripheral failure
        else if (pb[10]) begin
            display_hex32({24'b0, first_peripheral_fail});
        end
        // PB11: Target register DFT
        else if (pb[11]) begin
            ss7 <= HEX_R;
            ss6 <= HEX_OFF;
            ss5 <= reg_glyph;
            ss4 <= HEX_OFF;
            ss3 <= HEX_OFF;
            ss2 <= HEX_OFF;
            ss1 <= HEX_OFF;
            ss0 <= HEX_OFF;
        end
        // PB12: Peripheral DFT
        else if (pb[12]) begin
            ss7 <= HEX_P;
            ss6 <= HEX_OFF;
            ss5 <= periph_glyph;
            ss4 <= HEX_OFF;
            ss3 <= HEX_OFF;
            ss2 <= HEX_OFF;
            ss1 <= HEX_OFF;
            ss0 <= HEX_OFF;
        end
        // PB13: RAM DFT
        else if (pb[13]) begin
            ss7 <= HEX_R;
            ss6 <= HEX_OFF;
            ss5 <= ram_glyph;
            ss4 <= HEX_OFF;
            ss3 <= HEX_OFF;
            ss2 <= HEX_OFF;
            ss1 <= HEX_OFF;
            ss0 <= HEX_OFF;
        end
        // PB14: Overall DFT
        else if (pb[14]) begin
            ss7 <= HEX_P;
            ss6 <= HEX_OFF;
            ss5 <= overall_glyph;
            ss4 <= HEX_OFF;
            ss3 <= HEX_OFF;
            ss2 <= HEX_OFF;
            ss1 <= HEX_OFF;
            ss0 <= HEX_OFF;
        end
        // PB15: First-error status
        else if (pb[15]) begin
            ss7 <= HEX_F;
            ss6 <= HEX_OFF;

            if (first_error_valid)
                ss5 <= HEX_F;
            else
                ss5 <= HEX_DASH;

            ss4 <= HEX_OFF;
            ss3 <= HEX_OFF;
            ss2 <= HEX_OFF;
            ss1 <= HEX_OFF;
            ss0 <= HEX_OFF;
        end
        // Default: overall DFT overview
        else begin
            ss7 <= overall_glyph;
            ss6 <= HEX_OFF;
            ss5 <= reg_glyph;
            ss4 <= HEX_OFF;
            ss3 <= periph_glyph;
            ss2 <= HEX_OFF;
            ss1 <= ram_glyph;
            ss0 <= HEX_OFF;
        end
    end

endmodule

`default_nettype wire

/**
 * PLL configuration
 *
 * This Verilog module was generated automatically
 * using the icepll tool from the IceStorm project.
 * Use at your own risk.
 *
 * Given input frequency:        12.000 MHz
 * Requested output frequency:   40.000 MHz
 * Achieved output frequency:    39.750 MHz
 */

module pll(
	input  clock_in,
	output clock_out,
	output locked
	);

SB_PLL40_CORE #(
		.FEEDBACK_PATH("SIMPLE"),
		.DIVR(4'b0000),		// DIVR =  0
		.DIVF(7'b0110100),	// DIVF = 52
		.DIVQ(3'b100),		// DIVQ =  4
		.FILTER_RANGE(3'b001)	// FILTER_RANGE = 1
	) uut (
		.LOCK(locked),
		.RESETB(1'b1),
		.BYPASS(1'b0),
		.REFERENCECLK(clock_in),
		.PLLOUTCORE(clock_out),

		/* Unused */
		.PLLOUTGLOBAL(),
		.EXTFEEDBACK(),
		.LATCHINPUTVALUE(),
		.SDO(),
		.SDI(),
		.SCLK(),
		.DYNAMICDELAY()
		);

endmodule
