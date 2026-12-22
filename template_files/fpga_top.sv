// Alex Weyer
// 9/6/2026

// FPGA top module for Team ##

// ==============================================
// uncomment these defines based on what you need
// ask your PM about preprocessor directives
// `define PLL 40 //set clock frequency (MHz)
// `define WB_SRAM
// `define LA_PORTS
// `define WB_MASTER_PORTS
// ==============================================

`ifdef WB_SRAM
    `ifndef WB_MASTER_PORTS
        `define WB_MASTER_PORTS
    `endif
`endif

`default_nettype none

/* 
 * The hwclk frequency is 12 MHz, but caravel will have
 * clock frequency of 10 MHz with the PLL disabled.
 * To get this clock frequency, set above PLL to 20 MHz
 * and divide pllclk clock by 2, then pass this divided
 * clock into all submodules in this file. To see all
 * possible PLL output frequencies you will have 
 * avalible on caravel, run "make caravel-pll-calc".
 * The maximum clock frequency you can use is 40 MHz.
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
    // Wishbone Master signals (Team ## -> Arbitrator)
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
    assign wbs_dat_i_projects_flat = '1;
    assign wbs_ack_i_la            = 1'b1;
    assign wbs_dat_i_la            = 32'hDEADBEEF;
    assign wbs_ack_i_gpio          = 1'b1;
    assign wbs_dat_i_gpio          = 32'hDEADBEEF;
`endif

    // ============================
    // EXTRA INTERNAL SIGNALS BELOW
    // ============================


    
    // ============================
    // EXTRA INTERNAL SIGNALS ABOVE
    // ============================
  
    // Team ## Design Instance
    team_## team_##_inst (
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
        .gpio_oeb(gpio_oeb)

        // =========================================
        // Add other WB register ports below if used
        // =========================================



    );

    // ==========================
    // ADD EXTRA FPGA LOGIC BELOW
    // ==========================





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
    // Wishbone Arbitrator (single Wishbone master: team_##)
    wishbone_arbitrator #(
        .NUM_MANAGERS(1)
    ) wb_arbitrator (
        .CLK(pllclk),
        .nRST(!reset),

        // Manager (team_##) to arbitrator
        .A_ADR_I(wb_adr),
        .A_DAT_I(wb_dat_m2s),
        .A_SEL_I(wb_sel),
        .A_WE_I(wb_we),
        .A_STB_I(wb_stb),
        .A_CYC_I(wb_cyc),

        // Arbitrator to manager (team_##)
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
        .nRST(!reset),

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
		.PLLOUTCORE(clock_out)
		);

endmodule
