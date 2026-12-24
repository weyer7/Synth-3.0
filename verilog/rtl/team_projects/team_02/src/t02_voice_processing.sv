module t02_voice_processing #(
    parameter logic [31:0] SRAM_BASE_ADDR = 32'h3300_0000, //128 words
    parameter logic [3:0] SUSTAIN_RATE = 4'd1, //volume steps per envelope tick
    parameter logic [3:0] RELEASE_RATE = 4'd8  //TODO: make wishbone writable
) (
    //all MIDI front-end ports
    input logic clk, nrst,

    //voice register file read interface
    input logic [6:0] voice_note_i,
    output logic voice_read_en_o,
    output logic [6:0] voice_read_idx_o,
    output logic voice_free_o,

    //per-voice events, aligned with the register file read response
    input logic [6:0] midi_note_value_i,
    input logic [6:0] midi_velocity_i,
    input logic midi_velocity_start_valid_i,
    input logic midi_velocity_end_valid_i,
    input logic [6:0] midi_aftertouch_i,
    input logic midi_aftertouch_valid_i,

    //global MIDI controls
    input logic [6:0] midi_sustain_i,
    input logic [6:0] midi_sostenuto_i,
    input logic [6:0] midi_una_corda_i,
    input logic midi_sound_off_i,
    input logic midi_notes_off_i,
    input logic [13:0] midi_pitch_bend_i,

    //wishbone manager port to SRAM
    input logic [31:0] DAT_I,
    input logic ACK_I,
    output logic [31:0] ADR_O,
    output logic [31:0] DAT_O,
    output logic [3:0] SEL_O,
    output logic WE_O, STB_O, CYC_O,

    //qualifies the voice outputs below
    output logic voice_valid_o,
    output logic [6:0] voice_idx_o,

    //outputs to later voice processing
    output logic [18:0] voice_max_cnt_o,
    output logic [18:0] voice_curr_cnt_o,
    output logic [8:0] voice_curr_vol,
    output logic [6:0] midi_aftertouch_o,
    output logic midi_aftertouch_valid_o,
    output logic [6:0] midi_una_corda_o
);
    assign midi_una_corda_o = midi_una_corda_i;

    //tick generation and LUT
    logic env_tick, samp_tick;
    logic [6:0] lut_note;
    logic [18:0] lut_period;

    //voice control <-> envelope
    logic [8:0] vol_rd, vol_new;
    logic [1:0] state_rd, state_new;
    logic gate_rd, gate_new, sost_rd, sost_new;
    logic sound_off_sweep, notes_off_sweep;

    //SRAM
    logic sram_wen, sram_ren, sram_busy;
    logic [6:0] sram_idx;
    logic [31:0] sram_wdata, sram_rdata;

    //aftertouch is delayed to line up with voice_valid_o / voice_idx_o
    logic [6:0] aftertouch_q;
    logic aftertouch_valid_q;

    always_ff @(posedge clk, negedge nrst) begin
        if (!nrst) begin
            aftertouch_q <= '0;
            aftertouch_valid_q <= 1'b0;
            midi_aftertouch_o <= '0;
            midi_aftertouch_valid_o <= 1'b0;
        end else begin
            aftertouch_q <= midi_aftertouch_i;
            aftertouch_valid_q <= midi_aftertouch_valid_i;
            midi_aftertouch_o <= aftertouch_q;
            midi_aftertouch_valid_o <= aftertouch_valid_q;
        end
    end

    t02_tick_gen u_tick_gen (
        .clk(clk), .nrst(nrst),
        .env_tick(env_tick), .samp_tick(samp_tick)
    );

    t02_per_lut u_per_lut (
        .clk(clk), .n_rst(nrst),
        .note_i(lut_note), .rollover_o(lut_period)
    );

    t02_voice_control u_voice_control (
        .clk(clk), .nrst(nrst),
        .sram_write_en_o(sram_wen), .sram_read_en_o(sram_ren),
        .sram_voice_addr_o(sram_idx), .sram_data_o(sram_wdata),
        .sram_busy_i(sram_busy), .sram_data_i(sram_rdata),
        .lut_note_o(lut_note), .lut_period_i(lut_period),
        .voice_note_i(voice_note_i), .voice_read_en_o(voice_read_en_o),
        .voice_addr_o(voice_read_idx_o), .voice_free_o(voice_free_o),
        .samp_tick(samp_tick),
        .vol_o(vol_rd), .state_o(state_rd), .gate_o(gate_rd), .sostenuto_o(sost_rd),
        .vol_i(vol_new), .state_i(state_new), .gate_i(gate_new), .sostenuto_i(sost_new),
        .vel_start_valid_i(midi_velocity_start_valid_i), .new_note_i(midi_note_value_i),
        .sound_off_i(midi_sound_off_i), .notes_off_i(midi_notes_off_i),
        .sostenuto_pedal_i(midi_sostenuto_i), .pitch_bend_i(midi_pitch_bend_i),
        .sound_off_o(sound_off_sweep), .notes_off_o(notes_off_sweep),
        .voice_valid_o(voice_valid_o), .voice_idx_o(voice_idx_o),
        .voice_max_cnt_o(voice_max_cnt_o),
        .voice_curr_cnt_o(voice_curr_cnt_o),
        .voice_curr_vol_o(voice_curr_vol)
    );

    t02_env_gen u_env_gen (
        .vol_i(vol_rd), .state_i(state_rd), .gate_i(gate_rd), .sostenuto_i(sost_rd),
        .vol_o(vol_new), .state_o(state_new), .gate_o(gate_new), .sostenuto_o(sost_new),
        .env_tick(env_tick),
        .sustain_rate(SUSTAIN_RATE), .release_rate(RELEASE_RATE),
        .velocity_i(midi_velocity_i),
        .vel_start_valid_i(midi_velocity_start_valid_i),
        .vel_end_valid_i(midi_velocity_end_valid_i),
        .sustain(midi_sustain_i), .sostenuto(midi_sostenuto_i),
        .sound_off(sound_off_sweep), .notes_off(notes_off_sweep)
    );

    t02_wb_manager u_wb_manager (
        .nRST(nrst), .CLK(clk),
        .DAT_I(DAT_I), .ACK_I(ACK_I),
        .data_i(sram_wdata),
        .addr_i(SRAM_BASE_ADDR + {23'd0, sram_idx, 2'b00}),
        .mask_i(4'hF),
        .wren_i(sram_wen), .ren_i(sram_ren),
        .ADR_O(ADR_O), .DAT_O(DAT_O), .SEL_O(SEL_O),
        .WE_O(WE_O), .STB_O(STB_O), .CYC_O(CYC_O),
        .data_o(sram_rdata), .busy_o(sram_busy)
    );

endmodule