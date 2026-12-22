//improved slack at 40MHz with ChatGPT

// Timing-optimized Wishbone decoder.
// Preserves the existing request/ACK pipeline and S_IDLE/S_BUSY/S_ACK_WAIT
// transaction behavior. Optimizations are combinational only, except for
// sideband registers that precompute the watchdog terminal count / decode-valid
// flag alongside the existing request registers.

// `define WB_DECODER_DETAILED_DEBUG

module wishbone_decoder #(
    parameter integer NUM_TEAMS = 0,
    // The SRAM is peripheral 0. Its address/data/select inputs may be driven
    // continuously as long as CYC/STB/WE remain gated by the selected target.
    // Set to 0 if the SRAM wrapper has side effects while deselected.
    parameter SRAM_ADDR_BYPASS = 1'b1
)(
`ifdef USE_POWER_PINS
    inout vccd1,
    inout vssd1,
`endif
    input  logic                                  CLK,
    input  logic                                  nRST,

    input  logic [NUM_TEAMS + 3:0]                wbs_ack_i_periph,
    input  logic [(32 * (NUM_TEAMS + 4)) - 1:0]   wbs_dat_i_periph,

    output logic                                  wbs_ack_o_m,
    output logic [31:0]                           wbs_dat_o_m,

    input  logic                                  wbs_cyc_i_m_in,
    input  logic                                  wbs_stb_i_m_in,
    input  logic                                  wbs_we_i_m_in,
    input  logic [31:0]                           wbs_adr_i_m_in,
    input  logic [31:0]                           wbs_dat_i_m_in,
    input  logic [3:0]                            wbs_sel_i_m_in,

    output logic [NUM_TEAMS + 3:0]                wbs_cyc_o_periph,
    output logic [NUM_TEAMS + 3:0]                wbs_stb_o_periph,
    output logic [NUM_TEAMS + 3:0]                wbs_we_o_periph,
    output logic [(32 * (NUM_TEAMS + 4)) - 1:0]   wbs_adr_o_periph,
    output logic [(32 * (NUM_TEAMS + 4)) - 1:0]   wbs_dat_o_periph,
    output logic [(4 * (NUM_TEAMS + 4)) - 1:0]    wbs_sel_o_periph
);

    localparam integer NUM_PERIPH = NUM_TEAMS + 4;
    localparam logic [31:0] TIMEOUT_ADDR      = 32'h3400_0000;
    localparam logic [31:0] TIMEOUT_SIGNATURE = 32'h5449_4D45; // ASCII "TIME"

    // Pad the data mux to a power of two so its OR tree is balanced.
    // NUM_PERIPH is at least four because it is NUM_TEAMS + 4.
    localparam integer DATA_TREE_LEAVES = (1 << $clog2(NUM_PERIPH));

    typedef enum logic [1:0] {
        S_IDLE     = 2'b00,
        S_BUSY     = 2'b01,
        S_ACK_WAIT = 2'b10
    } state_t;

    state_t state_q, state_d;

    // Request pipeline.
    logic        cyc_q, stb_q, we_q;
    logic [31:0] adr_q, dat_q;
    logic [3:0]  sel_q;

    // Address predecode is registered with the request.
    logic [NUM_PERIPH-1:0] decoded_sel_in;
    logic [NUM_PERIPH-1:0] decoded_sel_q;
    logic                  decoded_valid_in;
    logic                  decoded_valid_q;
    logic                  timeout_sel_in, timeout_sel_q;

    logic [NUM_PERIPH-1:0] selected_sel_q, selected_sel_d;
    logic                  selected_valid_q, selected_valid_d;

    // Watchdog configuration. timeout_limit_q stores (configured_cycles - 1),
    // allowing a direct equality comparison in the active transaction path.
    // timeout_cycles_q is retained for the existing SIM diagnostics.
    logic [31:0] timeout_cycles_q, timeout_cycles_d;
    logic [31:0] timeout_limit_q, timeout_limit_d;
    logic        timeout_enabled_q, timeout_enabled_d;
    logic [31:0] timeout_count_q, timeout_count_d;
    logic [31:0] timeout_count_inc;
    logic [31:0] timeout_limit_from_dat;
    logic        timeout_expired;

    logic [NUM_PERIPH-1:0] active_sel;
    logic                 selected_ack;
    logic [31:0]          selected_dat;

    logic idle_request;
    logic busy_request;
    logic ack_timeout_reg;
    logic ack_unmapped;
    logic ack_peripheral;
    logic ack_watchdog;

    logic        ack_q, ack_d;
    logic [31:0] dat_o_q, dat_o_d;

    // ---------------------------------------------------------------------
    // Parallel address decode.
    // These address regions are mutually exclusive, so the original
    // priority chain is unnecessary.
    // ---------------------------------------------------------------------
    always_comb begin
        decoded_sel_in = '0;
        timeout_sel_in = (wbs_adr_i_m_in == TIMEOUT_ADDR);

        decoded_sel_in[0] = (wbs_adr_i_m_in[31:16] == 16'h3300); // SRAM
        decoded_sel_in[1] = (wbs_adr_i_m_in[31:16] == 16'h3200); // GPIO
        decoded_sel_in[2] = (wbs_adr_i_m_in[31:16] == 16'h3100); // Logic analyzer

        for (int p = 3; p < NUM_PERIPH; p = p + 1) begin // team macros. 30000000 is sample project, 30010000 is DFT macro
            decoded_sel_in[p] =
                (wbs_adr_i_m_in[31:24] == 8'h30) &&
                (wbs_adr_i_m_in[23:16] == (p - 3));
        end
    end

    assign decoded_valid_in = |decoded_sel_in;

    // ---------------------------------------------------------------------
    // Watchdog arithmetic.
    // Use small parallel chunks for increment/decrement rather than one
    // 32-bit carry chain. The count is monotonic while waiting and is reset
    // on completion/abort, so equality to the programmed terminal count is
    // equivalent to the original >= comparison for every reachable state.
    // ---------------------------------------------------------------------
    always_comb begin
        timeout_count_inc[7:0]   = timeout_count_q[7:0]   + 8'd1;
        timeout_count_inc[15:8]  = timeout_count_q[15:8]  + {7'b0, (&timeout_count_q[7:0])};
        timeout_count_inc[23:16] = timeout_count_q[23:16] + {7'b0, (&timeout_count_q[15:0])};
        timeout_count_inc[31:24] = timeout_count_q[31:24] + {7'b0, (&timeout_count_q[23:0])};

        timeout_limit_from_dat[7:0]   = dat_q[7:0]   - 8'd1;
        timeout_limit_from_dat[15:8]  = dat_q[15:8]  - {7'b0, (~|dat_q[7:0])};
        timeout_limit_from_dat[23:16] = dat_q[23:16] - {7'b0, (~|dat_q[15:0])};
        timeout_limit_from_dat[31:24] = dat_q[31:24] - {7'b0, (~|dat_q[23:0])};
    end

    assign timeout_expired = timeout_enabled_q &&
                             (timeout_count_q == timeout_limit_q);

    // ---------------------------------------------------------------------
    // Active target selection.
    // The two terms are mutually exclusive FSM states. Keeping the masks
    // explicit lets synthesis implement a parallel one-hot selection.
    // ---------------------------------------------------------------------
    assign active_sel =
        (decoded_sel_q & {NUM_PERIPH{(state_q == S_IDLE) && cyc_q && stb_q}}) |
        (selected_sel_q & {NUM_PERIPH{(state_q == S_BUSY) && selected_valid_q && cyc_q && stb_q}});

    // ---------------------------------------------------------------------
    // Peripheral request outputs.
    // Generate blocks make every output bit's source explicit and preserve
    // the SRAM address/data/select bypass exactly as in the original module.
    // ---------------------------------------------------------------------
    genvar op;
    generate
        for (op = 0; op < NUM_PERIPH; op = op + 1) begin : gen_peripheral_outputs
            assign wbs_cyc_o_periph[op] = active_sel[op];
            assign wbs_stb_o_periph[op] = active_sel[op];
            assign wbs_we_o_periph[op]  = active_sel[op] & we_q;

            if ((op == 0) && SRAM_ADDR_BYPASS) begin : gen_sram_bypass
                assign wbs_adr_o_periph[op*32 +: 32] = adr_q;
                assign wbs_dat_o_periph[op*32 +: 32] = dat_q;
                assign wbs_sel_o_periph[op*4  +: 4]  = sel_q;
            end else begin : gen_gated_payload
                assign wbs_adr_o_periph[op*32 +: 32] = adr_q & {32{active_sel[op]}};
                assign wbs_dat_o_periph[op*32 +: 32] = dat_q & {32{active_sel[op]}};
                assign wbs_sel_o_periph[op*4  +: 4]  = sel_q & {4{active_sel[op]}};
            end
        end
    endgenerate

    // ---------------------------------------------------------------------
    // Balanced one-hot response mux.
    // ACK is a reduction tree; data is a balanced binary OR tree rather than
    // a procedural accumulation chain across all peripherals.
    // ---------------------------------------------------------------------
    assign selected_ack = |(wbs_ack_i_periph & active_sel);

    wire [31:0] data_tree [1:(2*DATA_TREE_LEAVES)-1];

    genvar dp;
    generate
        for (dp = 0; dp < DATA_TREE_LEAVES; dp = dp + 1) begin : gen_data_leaves
            if (dp < NUM_PERIPH) begin : gen_valid_leaf
                assign data_tree[DATA_TREE_LEAVES + dp] =
                    wbs_dat_i_periph[dp*32 +: 32] & {32{active_sel[dp]}};
            end else begin : gen_padding_leaf
                assign data_tree[DATA_TREE_LEAVES + dp] = 32'b0;
            end
        end
    endgenerate

    genvar dn;
    generate
        for (dn = 1; dn < DATA_TREE_LEAVES; dn = dn + 1) begin : gen_data_tree
            assign data_tree[dn] = data_tree[2*dn] | data_tree[2*dn + 1];
        end
    endgenerate

    assign selected_dat = data_tree[1];

    // ---------------------------------------------------------------------
    // Decode completion events once, then use them for ACK/data generation
    // and the FSM. The conditions preserve the original priority:
    // peripheral ACK beats timeout; unmapped beats watchdog; timeout-address
    // accesses are handled locally.
    // ---------------------------------------------------------------------
    assign idle_request = (state_q == S_IDLE) && cyc_q && stb_q;
    assign busy_request = (state_q == S_BUSY) && selected_valid_q && cyc_q && stb_q;

    assign ack_timeout_reg = idle_request && timeout_sel_q;
    assign ack_unmapped    = idle_request && !timeout_sel_q && !decoded_valid_q;

    assign ack_peripheral =
        (idle_request && !timeout_sel_q && decoded_valid_q && selected_ack) |
        (busy_request && selected_ack);

    assign ack_watchdog =
        (idle_request && !timeout_sel_q && decoded_valid_q &&
         !selected_ack && timeout_expired) |
        (busy_request && !selected_ack && timeout_expired);

    assign ack_d = ack_timeout_reg | ack_unmapped | ack_peripheral | ack_watchdog;

    // One-hot response selection avoids the nested priority mux on the
    // peripheral data path. All response sources are mutually exclusive.
    assign dat_o_d =
        (selected_dat & {32{ack_peripheral}}) |
        (32'hDEAD4ADD & {32{ack_unmapped}}) |
        ((we_q ? 32'd0 : TIMEOUT_SIGNATURE) &
            {32{ack_timeout_reg | ack_watchdog}});

`ifdef SIM
    always @(timeout_cycles_d) begin
        if (!timeout_cycles_d)
            `ifdef WB_DECODER_DETAILED_DEBUG
            $display("[%0t] %m: Wishbone timeout disabled", $time);
            `else
            $display("Wishbone timeout disabled");
            `endif
        else
            `ifdef WB_DECODER_DETAILED_DEBUG
            $display("[%0t] %m: Wishbone timeout set to %d cycles", $time, dat_q);
            `else
            $display("Wishbone timeout set to %d cycles", dat_q);
            `endif
    end
`endif

`ifdef SIM
    logic        debug_error_q;
    logic        debug_timeout_ack_d;
    logic        debug_timeout_sel_q;
    logic [31:0] debug_adr_q;
    logic [31:0] debug_dat_q;
    logic [31:0] debug_response_q;
    logic [3:0]  debug_sel_q;
    logic        debug_we_q;
    logic [NUM_PERIPH-1:0] debug_active_sel_q;
    logic [NUM_PERIPH-1:0] debug_ack_vec_q;
    logic [31:0] debug_timeout_count_q;
    logic [31:0] debug_timeout_limit_q;

    assign debug_timeout_ack_d = ack_watchdog;

    // Snapshot the transaction at the same edge that registers its ACK.
    always_ff @(posedge CLK or negedge nRST) begin
        if (!nRST) begin
            debug_error_q         <= 1'b0;
            debug_timeout_sel_q   <= 1'b0;
            debug_adr_q           <= '0;
            debug_dat_q           <= '0;
            debug_response_q      <= '0;
            debug_sel_q           <= '0;
            debug_we_q            <= 1'b0;
            debug_active_sel_q    <= '0;
            debug_ack_vec_q       <= '0;
            debug_timeout_count_q <= '0;
            debug_timeout_limit_q <= '0;
        end else if (ack_d) begin
            debug_adr_q           <= adr_q;
            debug_dat_q           <= dat_q;
            debug_sel_q           <= sel_q;
            debug_we_q            <= we_q;
            debug_response_q      <= dat_o_d;
            debug_active_sel_q    <= active_sel;
            debug_ack_vec_q       <= wbs_ack_i_periph;
            debug_timeout_sel_q   <= timeout_sel_q;
            debug_timeout_count_q <= timeout_count_q;
            debug_timeout_limit_q <= timeout_cycles_q;

            debug_error_q <= debug_timeout_ack_d ||
                             (!timeout_sel_q && !(|active_sel));
        end
    end
`endif

    // ---------------------------------------------------------------------
    // FSM and next-state datapath.
    // ACK/data are decoded independently above to keep their critical paths
    // out of the larger state/next-state priority mux.
    // ---------------------------------------------------------------------
    always_comb begin
        state_d          = state_q;
        selected_sel_d   = selected_sel_q;
        selected_valid_d = selected_valid_q;
        timeout_cycles_d = timeout_cycles_q;
        timeout_limit_d  = timeout_limit_q;
        timeout_enabled_d = timeout_enabled_q;
        timeout_count_d  = timeout_count_q;

        case (state_q)
            S_IDLE: begin
                if (cyc_q && stb_q) begin
                    if (timeout_sel_q) begin
                        // Decoder-owned watchdog control register.
                        // Reads return the signature but must not reprogram it.
                        if (we_q) begin
                            timeout_cycles_d  = dat_q;
                            timeout_limit_d   = timeout_limit_from_dat;
                            timeout_enabled_d = |dat_q;
                        end
                        selected_valid_d = 1'b0;
                        selected_sel_d   = '0;
                    end else begin
                        selected_sel_d   = decoded_sel_q;
                        selected_valid_d = decoded_valid_q;

                        if (!decoded_valid_q || selected_ack || timeout_expired)
                            selected_valid_d = 1'b0;

                        // Match the original selected_sel_q retention when a
                        // peripheral ACK wins, but clear it for unmapped and
                        // watchdog-completed requests.
                        if (!decoded_valid_q || (timeout_expired && !selected_ack))
                            selected_sel_d = '0;
                    end

                    if (ack_d) begin
                        state_d         = S_ACK_WAIT;
                        timeout_count_d = '0;
                    end else begin
                        state_d         = S_BUSY;
                        timeout_count_d = timeout_count_inc;
                    end
                end else begin
                    timeout_count_d = '0;
                end
            end

            S_BUSY: begin
                if (selected_valid_q && cyc_q && stb_q) begin
                    if (selected_ack) begin
                        state_d          = S_ACK_WAIT;
                        selected_valid_d = 1'b0;
                        timeout_count_d  = '0;
                    end else if (timeout_expired) begin
                        state_d          = S_ACK_WAIT;
                        selected_valid_d = 1'b0;
                        selected_sel_d   = '0;
                        timeout_count_d  = '0;
                    end else begin
                        timeout_count_d = timeout_count_inc;
                    end
                end else if (!cyc_q || !stb_q) begin
                    selected_valid_d = 1'b0;
                    selected_sel_d   = '0;
                    timeout_count_d  = '0;
                    state_d          = S_IDLE;
                end
            end

            S_ACK_WAIT: begin
                if (!cyc_q || !stb_q) begin
                    state_d          = S_IDLE;
                    selected_valid_d = 1'b0;
                    selected_sel_d   = '0;
                    timeout_count_d  = '0;
                end
            end

            default: begin
                state_d          = S_IDLE;
                selected_valid_d = 1'b0;
                selected_sel_d   = '0;
                timeout_count_d  = '0;
            end
        endcase
    end

    // ---------------------------------------------------------------------
    // Registers. The extra decode-valid and watchdog-terminal registers are
    // updated in parallel with the original request/configuration registers;
    // they do not add a transaction cycle.
    // ---------------------------------------------------------------------
    always_ff @(posedge CLK or negedge nRST) begin
        if (!nRST) begin
            state_q           <= S_IDLE;
            cyc_q             <= 1'b0;
            stb_q             <= 1'b0;
            we_q              <= 1'b0;
            adr_q             <= '0;
            dat_q             <= '0;
            sel_q             <= '0;
            decoded_sel_q     <= '0;
            decoded_valid_q   <= 1'b0;
            timeout_sel_q     <= 1'b0;
            selected_sel_q    <= '0;
            selected_valid_q  <= 1'b0;
            timeout_cycles_q  <= 32'd0;
            timeout_limit_q   <= 32'd0;
            timeout_enabled_q <= 1'b0;
            timeout_count_q   <= '0;
            ack_q             <= 1'b0;
            dat_o_q           <= '0;
        end else begin
            // Original one-cycle request capture stage.
            cyc_q           <= wbs_cyc_i_m_in;
            stb_q           <= wbs_stb_i_m_in;
            we_q            <= wbs_we_i_m_in;
            adr_q           <= wbs_adr_i_m_in;
            dat_q           <= wbs_dat_i_m_in;
            sel_q           <= wbs_sel_i_m_in;
            decoded_sel_q   <= decoded_sel_in;
            decoded_valid_q <= decoded_valid_in;
            timeout_sel_q   <= timeout_sel_in;

            state_q           <= state_d;
            selected_sel_q    <= selected_sel_d;
            selected_valid_q  <= selected_valid_d;
            timeout_cycles_q  <= timeout_cycles_d;
            timeout_limit_q   <= timeout_limit_d;
            timeout_enabled_q <= timeout_enabled_d;
            timeout_count_q   <= timeout_count_d;
            ack_q             <= ack_d;
            dat_o_q           <= dat_o_d;
        end
    end

    assign wbs_ack_o_m = ack_q;
    assign wbs_dat_o_m = dat_o_q;

`ifdef SIM
    logic debug_ack_prev_q;

    always @(posedge CLK or negedge nRST) begin
        if (!nRST)
            debug_ack_prev_q <= 1'b0;
        else
            debug_ack_prev_q <= ack_q;
    end

    always @(negedge CLK) begin
        if (nRST && ack_q && !debug_ack_prev_q) begin
            `ifdef WB_DECODER_DETAILED_DEBUG
            $display("[%0t] %m: Wishbone transaction we=%0b adr=0x%08h dat=0x%08h sel=0x%01h -> 0x%08h",
                     $time, debug_we_q, debug_adr_q, debug_dat_q,
                     debug_sel_q, debug_response_q);
            `else
            if (debug_we_q)
                $display("WB write to  0x%08h dat=0x%08h", debug_adr_q, debug_dat_q);
            else
                $display("WB read from 0x%08h dat=0x%08h", debug_adr_q, debug_response_q);
            `endif
        end
    end

`ifdef WB_DECODER_DETAILED_DEBUG
    always @(posedge CLK) begin
        if (nRST && state_q == S_ACK_WAIT)
            $display("[%0t] WB ACK_WAIT: cyc_in=%b stb_in=%b cyc_q=%b stb_q=%b",
                     $time, wbs_cyc_i_m_in, wbs_stb_i_m_in, cyc_q, stb_q);
    end
`endif
`endif

endmodule
