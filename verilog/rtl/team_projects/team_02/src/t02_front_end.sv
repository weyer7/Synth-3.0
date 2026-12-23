module t02_front_end (
    input logic clk, nrst,

    input logic midi_i,

    //From downstream DSP logic: voice register file read interface
    input logic voice_read_en_i,
    input logic [6:0] voice_read_idx_i,
    input logic voice_free_i,

    //Decoded MIDI signals to downstream synth logic
    output logic midi_strobe_o,
    output logic midi_note_start_o,
    output logic [6:0] midi_note_value_o,

    output logic [6:0] midi_velocity_o, midi_aftertouch_o,
    output logic [6:0] midi_sustain_o, midi_sostenuto_o, midi_una_corda_o,
    output logic midi_sound_off_o,
    output logic midi_notes_off_o,
    output logic [13:0] midi_pitch_bend_o,

    //Voice register file read response to downstream DSP logic
    output logic [6:0] voice_note_o
    // output logic [6:0] voice_read_idx_o,
    // output logic voice_read_valid_o
);

    //========================================================================
    // Internal signals
    //========================================================================

    logic [7:0] rx_packet;
    logic rx_strobe;

    logic arbitrator_ack;

    logic [6:0] reg_note;
    logic [6:0] reg_voice;
    logic reg_write;

    // logic [6:0] voice_note_o,
    logic [6:0] voice_read_idx_o;
    logic voice_read_valid_o;

    //========================================================================
    // MIDI receiver
    //========================================================================

    t02_midi_rx t02_midi_rx_inst (
        .clk(clk),
        .nrst(nrst),
        .midi_i(midi_i),

        .rx_packet(rx_packet),
        .rx_strobe(rx_strobe)
    );

    //========================================================================
    // MIDI decoder
    //========================================================================

    t02_midi_decoder t02_midi_decoder_inst (
        .clk(clk),
        .nrst(nrst),

        .rx_strobe_i(rx_strobe),
        .rx_packet_i(rx_packet),

        .midi_strobe_o(midi_strobe_o),
        .midi_note_start_o(midi_note_start_o),
        .midi_note_value_o(midi_note_value_o),

        .arbitrator_ack_i(arbitrator_ack),

        .midi_velocity_o(midi_velocity_o),
        .midi_aftertouch_o(midi_aftertouch_o),
        .midi_sustain_o(midi_sustain_o),
        .midi_sostenuto_o(midi_sostenuto_o),
        .midi_una_corda_o(midi_una_corda_o),
        .midi_sound_off_o(midi_sound_off_o),
        .midi_notes_off_o(midi_notes_off_o),
        .midi_pitch_bend_o(midi_pitch_bend_o)
    );

    //========================================================================
    // Voice arbitrator
    //========================================================================

    t02_voice_arbitrator t02_voice_arbitrator_inst (
        .clk(clk),
        .nrst(nrst),

        //Decoded MIDI note event
        .midi_strobe_i(midi_strobe_o),
        .midi_start_i(midi_note_start_o),
        .midi_note_i(midi_note_value_o),
        .midi_ack_o(arbitrator_ack),

        //Registered register-file read response
        .reg_note_i(voice_note_o),
        .reg_read_addr_i(voice_read_idx_o),
        .reg_read_valid_i(voice_read_valid_o),
        .reg_free_i(voice_free_i),

        //Register-file write request
        .reg_note_o(reg_note),
        .reg_voice_o(reg_voice),
        .reg_write_o(reg_write)
    );

    //========================================================================
    // Voice register file
    //========================================================================

    t02_voice_reg_file t02_voice_reg_file_inst (
        .clk(clk),
        .nrst(nrst),

        //Read port owned by downstream DSP logic
        .read_en(voice_read_en_i),
        .voice_read_idx_i(voice_read_idx_i),

        //Write port owned by front-end arbitration logic
        .write_en(reg_write),
        .voice_write_idx_i(reg_voice),
        .note_i(reg_note),

        //Registered read response shared with DSP and arbitrator
        .note_o(voice_note_o),
        .voice_read_idx_o(voice_read_idx_o),
        .read_valid_o(voice_read_valid_o)
    );

endmodule