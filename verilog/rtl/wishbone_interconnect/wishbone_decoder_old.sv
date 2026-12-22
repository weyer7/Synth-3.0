`define WB_DECODER_PIPELINED

`ifdef WB_DECODER_PIPELINED
module wishbone_decoder #(
    parameter NUM_TEAMS = 0
)(
    `ifdef USE_POWER_PINS
        inout vccd1,    // User area 1 1.8V supply
        inout vssd1,    // User area 1 digital ground
    `endif

    input  logic                                   CLK,
    input  logic                                   nRST,

    // Muxxing signals that go to manager
    input  logic [NUM_TEAMS + 3:0]                 wbs_ack_i_periph,
    input  logic [(32 * (NUM_TEAMS + 4)) - 1:0]    wbs_dat_i_periph,

    output logic                                   wbs_ack_o_m,
    output logic [31:0]                            wbs_dat_o_m,

    // Muxxing signals that come from manager
    input  logic                                   wbs_cyc_i_m_in,
    input  logic                                   wbs_stb_i_m_in,
    input  logic                                   wbs_we_i_m_in,
    input  logic [31:0]                            wbs_adr_i_m_in,
    input  logic [31:0]                            wbs_dat_i_m_in,
    input  logic [3:0]                             wbs_sel_i_m_in,

    output logic [NUM_TEAMS + 3:0]                 wbs_cyc_o_periph,
    output logic [NUM_TEAMS + 3:0]                 wbs_stb_o_periph,
    output logic [NUM_TEAMS + 3:0]                 wbs_we_o_periph,
    output logic [(32 * (NUM_TEAMS + 4)) - 1:0]    wbs_adr_o_periph,
    output logic [(32 * (NUM_TEAMS + 4)) - 1:0]    wbs_dat_o_periph,
    output logic [(4 * (NUM_TEAMS + 4)) - 1:0]     wbs_sel_o_periph
);

    localparam int NUM_PERIPH = NUM_TEAMS + 4;
    localparam int IDX_WIDTH  = (NUM_PERIPH > 1) ? $clog2(NUM_PERIPH) : 1;

    typedef enum logic [0:0] {
        S_IDLE = 1'b0,
        S_BUSY = 1'b1
    } state_t;

    state_t state_q, state_d;

    // Pipelined Wishbone request stage
    logic        cyc_q, cyc_d;
    logic        stb_q, stb_d;
    logic        we_q,  we_d;
    logic [31:0] adr_q, adr_d;
    logic [31:0] dat_q, dat_d;
    logic [3:0]  sel_q, sel_d;

    // Registered peripheral index and response outputs
    logic [IDX_WIDTH-1:0] sel_idx_q, sel_idx_d;
    logic                 sel_valid_q, sel_valid_d;
    logic                 ack_q, ack_d;
    logic [31:0]          dat_o_q, dat_o_d;

    logic [31:0] wbs_adr_o_periph_2D [NUM_PERIPH-1:0];
    logic [31:0] wbs_dat_o_periph_2D [NUM_PERIPH-1:0];
    logic [3:0]  wbs_sel_o_periph_2D [NUM_PERIPH-1:0];
    logic [31:0] wbs_dat_i_periph_2D [NUM_PERIPH-1:0];

    integer i;
    always_comb begin
        for (i = 0; i < NUM_PERIPH; i = i + 1) begin
            wbs_adr_o_periph[i*32 +: 32] = wbs_adr_o_periph_2D[i];
            wbs_dat_o_periph[i*32 +: 32] = wbs_dat_o_periph_2D[i];
            wbs_sel_o_periph[i*4  +: 4]  = wbs_sel_o_periph_2D[i];
            wbs_dat_i_periph_2D[i]       = wbs_dat_i_periph[i*32 +: 32];
        end
    end

    always_ff @(posedge CLK or negedge nRST) begin
        if (!nRST) begin
            state_q     <= S_IDLE;
            cyc_q       <= 1'b0;
            stb_q       <= 1'b0;
            we_q        <= 1'b0;
            adr_q       <= '0;
            dat_q       <= '0;
            sel_q       <= '0;
            sel_idx_q   <= '0;
            sel_valid_q <= 1'b0;
            ack_q       <= 1'b0;
            dat_o_q     <= '0;
        end else begin
            state_q     <= state_d;
            cyc_q       <= cyc_d;
            stb_q       <= stb_d;
            we_q        <= we_d;
            adr_q       <= adr_d;
            dat_q       <= dat_d;
            sel_q       <= sel_d;
            sel_idx_q   <= sel_idx_d;
            sel_valid_q <= sel_valid_d;
            ack_q       <= ack_d;
            dat_o_q     <= dat_o_d;
        end
    end

    assign wbs_ack_o_m = ack_q;
    assign wbs_dat_o_m = dat_o_q;

    logic [IDX_WIDTH-1:0] decoded_idx;
    logic                 decoded_valid;
    logic [31:0]          team_offset;

    always_comb begin
        // Default registered request pipeline
        cyc_d       = wbs_cyc_i_m_in;
        stb_d       = wbs_stb_i_m_in;
        we_d        = wbs_we_i_m_in;
        adr_d       = wbs_adr_i_m_in;
        dat_d       = wbs_dat_i_m_in;
        sel_d       = wbs_sel_i_m_in;

        state_d     = state_q;
        sel_idx_d   = sel_idx_q;
        sel_valid_d = sel_valid_q;
        ack_d       = 1'b0;
        dat_o_d     = '0;

        decoded_idx   = '0;
        decoded_valid = 1'b0;
        team_offset   = {24'd0, adr_q[23:16]};

        wbs_cyc_o_periph = '0;
        wbs_stb_o_periph = '0;
        wbs_we_o_periph  = '0;

        for (int p = 0; p < NUM_PERIPH; p = p + 1) begin
            wbs_adr_o_periph_2D[p] = '0;
            wbs_dat_o_periph_2D[p] = '0;
            wbs_sel_o_periph_2D[p] = '0;
        end

        // Decode registered address
        casez (adr_q)
            32'h3100????: begin // LA address space
                decoded_idx   = IDX_WIDTH'(2);
                decoded_valid = 1'b1;
            end
            32'h3200????: begin // GPIO address space
                decoded_idx   = IDX_WIDTH'(1);
                decoded_valid = 1'b1;
            end
            32'h3300????: begin // SRAM address space
                decoded_idx   = IDX_WIDTH'(0);
                decoded_valid = 1'b1;
            end
            32'h30??????: begin // User project address space
                if ((3 + team_offset) < NUM_PERIPH) begin
                    decoded_idx   = IDX_WIDTH'(3 + team_offset);
                    decoded_valid = 1'b1;
                end
            end
            default: begin
                decoded_idx   = '0;
                decoded_valid = 1'b0;
            end
        endcase

        case (state_q)
            S_IDLE: begin
                if (cyc_q && stb_q) begin
                    sel_idx_d   = decoded_idx;
                    sel_valid_d = decoded_valid;

                    if (decoded_valid) begin
                        wbs_cyc_o_periph[decoded_idx]    = cyc_q;
                        wbs_stb_o_periph[decoded_idx]    = stb_q;
                        wbs_we_o_periph[decoded_idx]     = we_q;
                        wbs_adr_o_periph_2D[decoded_idx] = adr_q;
                        wbs_dat_o_periph_2D[decoded_idx] = dat_q;
                        wbs_sel_o_periph_2D[decoded_idx] = sel_q;
                    end

                    // Complete single-cycle or acknowledge immediately when ready
                    if (!decoded_valid) begin
                        ack_d   = 1'b1;
                        dat_o_d = '0;
                        state_d = S_IDLE;
                    end else if (wbs_ack_i_periph[decoded_idx]) begin
                        ack_d   = 1'b1;
                        dat_o_d = wbs_dat_i_periph_2D[decoded_idx];
                        state_d = S_IDLE;
                    end else begin
                        state_d = S_BUSY;
                    end
                end
            end

            S_BUSY: begin
                if (sel_valid_q && cyc_q && stb_q) begin
                    wbs_cyc_o_periph[sel_idx_q]    = cyc_q;
                    wbs_stb_o_periph[sel_idx_q]    = stb_q;
                    wbs_we_o_periph[sel_idx_q]     = we_q;
                    wbs_adr_o_periph_2D[sel_idx_q] = adr_q;
                    wbs_dat_o_periph_2D[sel_idx_q] = dat_q;
                    wbs_sel_o_periph_2D[sel_idx_q] = sel_q;

                    if (wbs_ack_i_periph[sel_idx_q]) begin
                        ack_d       = 1'b1;
                        dat_o_d     = wbs_dat_i_periph_2D[sel_idx_q];
                        sel_valid_d = 1'b0;
                        state_d     = S_IDLE;
                    end
                end else if (!cyc_q || !stb_q) begin
                    sel_valid_d = 1'b0;
                    state_d     = S_IDLE;
                end
            end

            default: begin
                state_d = S_IDLE;
            end
        endcase
    end

endmodule

`else
//decoder to route the important wishbone signals to their respective peripheral
//
// the structure I imagine is 
//  
//  Master1,    Master2,     Master3
//      |           |           |
//      V           V           V
//     --------Arbitrator--------
//                  |           
//                  V
//               Decoder
//                | | |
//                V V V
//    team_0C/team_01/samp/la/gpio/sram
//

module wishbone_decoder #(
    parameter NUM_TEAMS = 0
)(
    `ifdef USE_POWER_PINS
        inout vccd1,	// User area 1 1.8V supply
        inout vssd1,	// User area 1 digital ground
    `endif

    input logic CLK,
    input logic nRST,

    //muxxing signals that go to manager
    input logic [NUM_TEAMS + 3:0]       wbs_ack_i_periph, 
    input logic [(32 * (NUM_TEAMS + 4)) - 1:0] wbs_dat_i_periph, //flat signal

    output logic                        wbs_ack_o_m,
    output logic                 [31:0] wbs_dat_o_m,

    //muxxing signals that come from manager
    input logic                     wbs_cyc_i_m_in,  
    input logic                     wbs_stb_i_m_in,
    input logic                     wbs_we_i_m_in,
    input logic              [31:0] wbs_adr_i_m_in, 
    input logic              [31:0] wbs_dat_i_m_in,
    input logic              [3:0]  wbs_sel_i_m_in,      

    output logic [NUM_TEAMS + 3:0]      wbs_cyc_o_periph,
    output logic [NUM_TEAMS + 3:0]      wbs_stb_o_periph, 
    output logic [NUM_TEAMS + 3:0]      wbs_we_o_periph, 
    output logic [(32 * (NUM_TEAMS + 4)) - 1:0] wbs_adr_o_periph, //flat signal
    output logic [(32 * (NUM_TEAMS + 4)) - 1:0] wbs_dat_o_periph, //flat signal
    output logic [(4 * (NUM_TEAMS + 4)) - 1:0] wbs_sel_o_periph  //flat signal
);

logic        wbs_cyc_i_m;
logic        wbs_stb_i_m;
logic        wbs_we_i_m;
logic [31:0] wbs_adr_i_m;
logic [31:0] wbs_dat_i_m;
logic [3:0]  wbs_sel_i_m;

assign wbs_cyc_i_m = wbs_cyc_i_m_in;
assign wbs_stb_i_m = wbs_stb_i_m_in;
assign wbs_we_i_m = wbs_we_i_m_in;
assign wbs_adr_i_m = wbs_adr_i_m_in;
assign wbs_dat_i_m = wbs_dat_i_m_in;
assign wbs_sel_i_m = wbs_sel_i_m_in;

logic [31:0] wbs_adr_o_periph_2D [NUM_TEAMS+3: 0];
logic [31:0] wbs_dat_o_periph_2D [NUM_TEAMS+3: 0];
logic [3:0]  wbs_sel_o_periph_2D [NUM_TEAMS+3: 0];
logic [31:0] wbs_dat_i_periph_2D [NUM_TEAMS+3: 0];

// Flattening / Unflattening of port signals
integer i;
always @* begin
    for (i = 0; i <= NUM_TEAMS+3; i = i + 1) begin
        wbs_adr_o_periph[i*32 +: 32] = wbs_adr_o_periph_2D[i];
        wbs_dat_o_periph[i*32 +: 32] = wbs_dat_o_periph_2D[i];
        wbs_sel_o_periph[i*4 +: 4] = wbs_sel_o_periph_2D[i];

        wbs_dat_i_periph_2D[i] = wbs_dat_i_periph[i*32 +: 32];
    end
end

logic [NUM_TEAMS + 4:0] curr_state;
logic [NUM_TEAMS + 4:0] next_state;

logic ack_reg, next_ack_reg;
logic [31:0] dat_reg, next_dat_reg;


integer state_idx;

always_ff @ (posedge CLK, negedge nRST) begin
    if(~nRST) begin
        curr_state <= 1;
        ack_reg    <= '0;
        dat_reg    <= '0;
    end
    else begin
        curr_state <= next_state;
        ack_reg    <= next_ack_reg;
        dat_reg    <= next_dat_reg;
    end
end

assign wbs_ack_o_m = ack_reg;

// Data output to Interconnect - Contains SRAM special case
assign wbs_dat_o_m = (curr_state == 1 << 1) ? wbs_dat_i_periph_2D[0] : dat_reg;

    integer i2;


always @(*) begin
    //defaults
    next_state   = curr_state;
    next_ack_reg = ack_reg;
    next_dat_reg = dat_reg;

    wbs_cyc_o_periph = '0;
    wbs_stb_o_periph = '0;
    wbs_we_o_periph  = '0;

    // Below loop basically does: 
    // wbs_adr_o_periph_2D = '0;
    // wbs_dat_o_periph_2D = '0;
    // wbs_sel_o_periph_2D = '0;
    for (i2 = 0; i2 <= NUM_TEAMS+3; i2 = i2 + 1) begin
        wbs_adr_o_periph_2D[i2] = '0;
        wbs_dat_o_periph_2D[i2] = '0;
        wbs_sel_o_periph_2D[i2] = '0;
    end

    // wbs_ack_o_m = '0;
    // wbs_dat_o_m = '0;

    for(state_idx = 0; state_idx <= (NUM_TEAMS + 4); state_idx++) begin
        if(curr_state[state_idx]) begin
            if((state_idx == 0) && wbs_cyc_i_m && wbs_stb_i_m) begin
                //this means we're in IDLE so we look at the adress to decode
                casez(wbs_adr_i_m) 
                    32'h3100????: begin //LA address space
                        next_state = 1 << 3;
                        
                        wbs_cyc_o_periph[2] = wbs_cyc_i_m;
                        wbs_stb_o_periph[2] = wbs_stb_i_m;
                        wbs_we_o_periph[2]  = wbs_we_i_m;
                        wbs_adr_o_periph_2D[2] = wbs_adr_i_m;
                        wbs_dat_o_periph_2D[2] = wbs_dat_i_m;
                        wbs_sel_o_periph_2D[2] = wbs_sel_i_m;
                        next_dat_reg        = wbs_dat_i_periph_2D[2];
                        next_ack_reg        = 1'b1;
                    end
                    32'h3200????: begin //GPIO address space
                        next_state = 1 << 2;
                        
                        wbs_cyc_o_periph[1] = wbs_cyc_i_m;
                        wbs_stb_o_periph[1] = wbs_stb_i_m;
                        wbs_we_o_periph[1]  = wbs_we_i_m;
                        wbs_adr_o_periph_2D[1] = wbs_adr_i_m;
                        wbs_dat_o_periph_2D[1] = wbs_dat_i_m;
                        wbs_sel_o_periph_2D[1] = wbs_sel_i_m;
                        next_dat_reg        = wbs_dat_i_periph_2D[1];
                        next_ack_reg        = 1'b1;
                    end
                    32'h3300????: begin //SRAM address space
                        next_state = 1 << 1;
                        
                        wbs_cyc_o_periph[0] = wbs_cyc_i_m;
                        wbs_stb_o_periph[0] = wbs_stb_i_m;
                        wbs_we_o_periph[0]  = wbs_we_i_m;
                        wbs_adr_o_periph_2D[0] = wbs_adr_i_m;
                        wbs_dat_o_periph_2D[0] = wbs_dat_i_m;
                        wbs_sel_o_periph_2D[0] = wbs_sel_i_m;
                        next_dat_reg        = wbs_dat_i_periph_2D[0];
                        next_ack_reg        = 1'b1;
                    end
                    32'h30??????: begin // user project address space (0x30XX----)
                        next_state = 1 << (4 + wbs_adr_i_m[23:16]); 
                        
                        wbs_cyc_o_periph[3 + wbs_adr_i_m[23:16]] = wbs_cyc_i_m;
                        wbs_stb_o_periph[3 + wbs_adr_i_m[23:16]] = wbs_stb_i_m;
                        wbs_we_o_periph[3 + wbs_adr_i_m[23:16]]  = wbs_we_i_m;
                        wbs_adr_o_periph_2D[3 + {24'd0, wbs_adr_i_m[23:16]}] = wbs_adr_i_m;
                        wbs_dat_o_periph_2D[3 + {24'd0, wbs_adr_i_m[23:16]}] = wbs_dat_i_m;
                        wbs_sel_o_periph_2D[3 + {24'd0, wbs_adr_i_m[23:16]}] = wbs_sel_i_m;
                        next_dat_reg        = wbs_dat_i_periph_2D[3 + {24'd0, wbs_adr_i_m[23:16]}];
                        next_ack_reg        = 1'b1;
                    end
                    default: begin
                        next_ack_reg        = 1'b1;
                    end
                endcase
            end
            else if(wbs_cyc_i_m && wbs_stb_i_m) begin
                wbs_cyc_o_periph[state_idx - 1] = wbs_cyc_i_m;
                wbs_stb_o_periph[state_idx - 1] = wbs_stb_i_m;
                wbs_we_o_periph[state_idx - 1]  = wbs_we_i_m;
                wbs_adr_o_periph_2D[state_idx - 1] = wbs_adr_i_m;
                wbs_dat_o_periph_2D[state_idx - 1] = wbs_dat_i_m;
                wbs_sel_o_periph_2D[state_idx - 1] = wbs_sel_i_m;

                // next_ack_reg = wbs_ack_i_periph[state_idx - 1];

                // wbs_ack_o_m = wbs_ack_i_periph[state_idx - 1];
                // wbs_ack_o_m = 1'b1;
                // wbs_dat_o_m = wbs_dat_i_periph_2D[state_idx - 1];

                // if(wbs_ack_i_periph[state_idx - 1]) begin
                next_state = 1;
                next_ack_reg = '0;
                next_dat_reg = '0;
                // end
            end
        end
    end
end

///////////////////////////////////////////////////
// new above
///////////////////////////////////////////////////
///////////////////////////////////////////////////
// old below
///////////////////////////////////////////////////

// reg next_ack;
// reg [31:0] next_dat;

// always_ff @(posedge CLK, negedge nRST) begin
//     if(~nRST) begin
//         wbs_ack_o_p <= '0;
//         wbs_dat_o_p <= '0;
//     end
//     else begin
//         wbs_ack_o_p <= next_ack;
//         wbs_dat_o_p <= next_dat;
//     end
// end

// always @(*) begin
//     //default cases
//     next_ack    = '0;
//     next_dat    = '0;
//     wbs_cyc_o_proj = '0;
//     wbs_cyc_o_la   = '0;
//     wbs_cyc_o_gpio = '0;
//     wbs_cyc_o_sram = '0;


//     casez(wbs_adr_i_p)
//         32'h3100????: begin //LA address space
//             next_ack = wbs_ack_i_la;
//             next_dat = wbs_dat_i_la;

//             wbs_cyc_o_la = wbs_cyc_i_p;
//         end
//         32'h3200????: begin //GPIO address space
//             next_ack = wbs_ack_i_gpio;
//             next_dat = wbs_dat_i_gpio;

//             wbs_cyc_o_gpio = wbs_cyc_i_p;            
//         end
//         32'h3300????: begin //SRAM address space
//             next_ack = wbs_ack_i_sram;
//             next_dat = wbs_dat_i_sram;

//             wbs_cyc_o_sram = wbs_cyc_i_p;   
//         end
//         32'h30??????: begin //user project address space
//             // if(wbs_adr_i_p[19:16] != 0) begin
//                 next_ack = wbs_ack_i_proj[wbs_adr_i_p[19:16]];
//                 next_dat = wbs_dat_i_proj[wbs_adr_i_p[19:16]];

//                 wbs_cyc_o_proj[wbs_adr_i_p[19:16]] = wbs_cyc_i_p;
//             // end
//         end
//         default: begin
//             next_ack    = '0;
//             next_dat    = '0;
//             wbs_cyc_o_proj = '0;
//             wbs_cyc_o_la   = '0;
//             wbs_cyc_o_gpio = '0;
//             wbs_cyc_o_sram = '0;
//         end
//     endcase
// end
endmodule

`endif
