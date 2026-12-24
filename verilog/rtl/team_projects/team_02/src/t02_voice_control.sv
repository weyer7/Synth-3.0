module t02_voice_control (
    input logic clk, nrst,

    //SRAM controller signals
    output logic sram_write_en_o, sram_read_en_o,
    output logic [6:0] sram_voice_addr_o,
    output logic [31:0] sram_data_o,
    input logic sram_busy_i,
    input logic [31:0] sram_data_i,
    // fields     : current count | volume | gate | sostenuto | ADSR state
    // field sizes: 19            | 9      |1     |1          |2

    //period LUT
    output logic [6:0] lut_note_o,
    input logic [18:0] lut_period_i, //this is the note's period rollover value

    //from front-end voice reg file
    input logic [6:0] voice_note_i,
    output logic voice_read_en_o,
    output logic [6:0] voice_addr_o,
    output logic voice_free_o,

    //from tick generation
    input logic samp_tick, //one-cycle pulse at the beginning of each sample (40KHz, 1k cycles)

    //envelope generation
    //read data from SRAM
    output logic [8:0] vol_o,
    output logic [1:0] state_o,
    output logic gate_o,
    output logic sostenuto_o,
    //write data to SRAM
    input logic [8:0] vol_i,
    input logic [1:0] state_i,
    input logic gate_i,
    input logic sostenuto_i,

    //from front-end, aligned with the voice register read response
    input logic vel_start_valid_i, //this voice is being allocated now
    input logic [6:0] new_note_i,  //note being allocated

    //global MIDI controls
    input logic sound_off_i, notes_off_i,
    input logic [6:0] sostenuto_pedal_i,
    input logic [13:0] pitch_bend_i,
    output logic sound_off_o, notes_off_o, //high for exactly one sweep

    //qualifies the main outputs
    output logic voice_valid_o,
    output logic [6:0] voice_idx_o,

    //main outputs to rest of sample pipeline:
    output logic [18:0] voice_max_cnt_o,
    output logic [18:0] voice_curr_cnt_o,
    output logic [8:0] voice_curr_vol_o

);
    // One sweep per sample tick. SRAM order: R0 R1 W0 R2 W1 ... R127 W126 W127,
    // so the SRAM stays busy while the previous voice is being computed.
    //   A: SRAM data for voice k arrives, request note k
    //   B: note valid, envelope updates, period LUT addressed
    //   C: period valid, count updates, write word and outputs ready
    // With 3-cycle SRAM accesses this is 6 cycles per voice (about 772 total).
    typedef enum logic [1:0] {OP_NONE, OP_READ, OP_WRITE} op_t;

    //62.5 LUT counts (2.5MHz units) per 40kHz sample, in Q8.16
    localparam logic signed [23:0] BASE_INC = 24'sd4096000;

    op_t op_q, op_d;
    logic [6:0] op_idx_q, op_idx_d; //voice of the outstanding access
    logic start_sweep, rd_done, wr_done;

    logic [31:0] rd_q; //state word of the voice in A/B
    logic [6:0] b_idx_q, c_idx_q;
    logic b_valid_q, c_valid_q;
    logic c_active_q;
    logic [18:0] c_cnt_q;
    logic [8:0] c_vol_q;
    logic c_gate_q, c_sost_q;
    logic [1:0] c_state_q;
    logic [31:0] wdata_q, c_wdata, wdata;

    //per-sweep globals
    logic [7:0] inc_q;
    logic [15:0] frac_q;
    logic sound_prev_q, notes_prev_q, sost_prev_q, sost_set_q;

    assign start_sweep = samp_tick && (op_q == OP_NONE);
    assign rd_done = (op_q == OP_READ) && !sram_busy_i;
    assign wr_done = (op_q == OP_WRITE) && !sram_busy_i;

    //---------------- pitch bend: linear, +/- 1/8 of the base increment ----
    logic signed [23:0] bend_off, bend_term, inc_total;
    assign bend_off = $signed({10'd0, pitch_bend_i}) - 24'sd8192;
    //bend_off * 125 / 2 == bend_off * 62.5, without a multiplier
    assign bend_term = ((bend_off <<< 7) - (bend_off <<< 1) - bend_off) >>> 1;
    assign inc_total = BASE_INC + bend_term + $signed({8'd0, frac_q});

    //---------------- stage B ----------------------------------------------
    logic [18:0] rd_cnt;
    logic active;

    assign rd_cnt = rd_q[31:13];
    assign vol_o = rd_q[12:4];
    assign gate_o = rd_q[3];
    assign sostenuto_o = rd_q[2] || (sost_set_q && rd_q[3]);
    assign state_o = rd_q[1:0];

    //Depends only on registered values. Using envelope results here would
    //make a combinational loop through the arbitrator and mapper.
    assign voice_free_o = b_valid_q && (voice_note_i != 7'd0) && (vol_o == 9'd0);
    assign active = vel_start_valid_i || ((voice_note_i != 7'd0) && !voice_free_o);
    //the register file still returns the old note while it is being allocated
    assign lut_note_o = vel_start_valid_i ? new_note_i : voice_note_i;

    //---------------- stage C ----------------------------------------------
    logic [19:0] cnt_sum, cnt_wrap;
    assign cnt_sum = {1'b0, c_cnt_q} + {12'd0, inc_q};
    assign cnt_wrap = (cnt_sum >= {1'b0, lut_period_i}) ?
                      cnt_sum - {1'b0, lut_period_i} : cnt_sum;
    assign c_wdata = c_active_q ?
                     {cnt_wrap[18:0], c_vol_q, c_gate_q, c_sost_q, c_state_q} : 32'd0;
    assign wdata = c_valid_q ? c_wdata : wdata_q;

    //---------------- SRAM and register file sequencing --------------------
    assign voice_read_en_o = rd_done;
    assign voice_addr_o = op_idx_q;
    assign sram_data_o = wdata;

    always_comb begin
        op_d = op_q;
        op_idx_d = op_idx_q;
        sram_read_en_o = 1'b0;
        sram_write_en_o = 1'b0;
        sram_voice_addr_o = '0;

        if (start_sweep && !sram_busy_i) begin
            sram_read_en_o = 1'b1;
            op_d = OP_READ;
            op_idx_d = 7'd0;
        end else if (rd_done) begin
            if (op_idx_q == 7'd0) begin //nothing to write yet
                sram_read_en_o = 1'b1;
                sram_voice_addr_o = 7'd1;
                op_idx_d = 7'd1;
            end else begin
                sram_write_en_o = 1'b1;
                sram_voice_addr_o = op_idx_q - 7'd1;
                op_d = OP_WRITE;
                op_idx_d = op_idx_q - 7'd1;
            end
        end else if (wr_done) begin
            if (op_idx_q == 7'd127) begin
                op_d = OP_NONE;
            end else if (op_idx_q == 7'd126) begin //all reads are done
                sram_write_en_o = 1'b1;
                sram_voice_addr_o = 7'd127;
                op_idx_d = 7'd127;
            end else begin
                sram_read_en_o = 1'b1;
                sram_voice_addr_o = op_idx_q + 7'd2;
                op_d = OP_READ;
                op_idx_d = op_idx_q + 7'd2;
            end
        end
    end

    always_ff @(posedge clk, negedge nrst) begin
        if (!nrst) begin
            op_q <= OP_NONE;
            op_idx_q <= '0;
            rd_q <= '0;
            b_valid_q <= 1'b0;
            b_idx_q <= '0;
            c_valid_q <= 1'b0;
            c_idx_q <= '0;
            c_active_q <= 1'b0;
            c_cnt_q <= '0;
            c_vol_q <= '0;
            c_gate_q <= 1'b0;
            c_sost_q <= 1'b0;
            c_state_q <= '0;
            wdata_q <= '0;
            inc_q <= '0;
            frac_q <= '0;
            sound_prev_q <= 1'b0;
            notes_prev_q <= 1'b0;
            sost_prev_q <= 1'b0;
            sost_set_q <= 1'b0;
            sound_off_o <= 1'b0;
            notes_off_o <= 1'b0;
            voice_valid_o <= 1'b0;
            voice_idx_o <= '0;
            voice_max_cnt_o <= '0;
            voice_curr_cnt_o <= '0;
            voice_curr_vol_o <= '0;
        end else begin
            op_q <= op_d;
            op_idx_q <= op_idx_d;

            //wb_manager only holds read data briefly, so capture it at once
            if (rd_done)
                rd_q <= sram_data_i;

            b_valid_q <= voice_read_en_o;
            b_idx_q <= op_idx_q;

            c_valid_q <= b_valid_q;
            if (b_valid_q) begin
                c_idx_q <= b_idx_q;
                c_active_q <= active;
                c_cnt_q <= vel_start_valid_i ? 19'd0 : rd_cnt;
                c_vol_q <= vol_i;
                c_gate_q <= gate_i;
                c_sost_q <= sostenuto_i;
                c_state_q <= state_i;
            end

            voice_valid_o <= c_valid_q;
            if (c_valid_q) begin
                wdata_q <= c_wdata;
                voice_idx_o <= c_idx_q;
                voice_max_cnt_o <= c_active_q ? lut_period_i : 19'd0;
                voice_curr_cnt_o <= c_active_q ? c_cnt_q : 19'd0;
                voice_curr_vol_o <= c_active_q ? c_vol_q : 9'd0;
            end

            if (start_sweep && !sram_busy_i) begin
                inc_q <= inc_total[23:16];
                frac_q <= inc_total[15:0];
                sound_off_o <= sound_off_i && !sound_prev_q;
                notes_off_o <= notes_off_i && !notes_prev_q;
                sost_set_q <= sostenuto_pedal_i[6] && !sost_prev_q;
                sound_prev_q <= sound_off_i;
                notes_prev_q <= notes_off_i;
                sost_prev_q <= sostenuto_pedal_i[6];
            end
        end
    end

endmodule