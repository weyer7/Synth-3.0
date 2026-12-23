// SPDX-License-Identifier: Apache-2.0
// T02 MIDI front end: receiver, decoder, voice arbitrator, mapper, and note RAM.

module t02_front_end (
    input  logic       clk,
    input  logic       nrst,
    input  logic       midi_i,

    // Downstream DSP voice-register-file read interface
    input  logic       voice_read_en_i,
    input  logic [6:0] voice_read_idx_i,
    input  logic       voice_free_i,

    // Decoded note event outputs (retained for compatibility/debug)
    output logic       midi_strobe_o,
    output logic       midi_note_start_o,
    output logic [6:0] midi_note_value_o,

    // Per-current-voice envelope inputs
    output logic [6:0] midi_velocity_o,
    output logic       midi_velocity_start_valid_o,
    output logic       midi_velocity_end_valid_o,
    output logic [6:0] midi_aftertouch_o,
    output logic       midi_aftertouch_valid_o,

    // Global MIDI controls
    output logic [6:0] midi_sustain_o,
    output logic [6:0] midi_sostenuto_o,
    output logic [6:0] midi_una_corda_o,
    output logic       midi_sound_off_o,
    output logic       midi_notes_off_o,
    output logic [13:0] midi_pitch_bend_o,

    // Registered voice-register-file read response to downstream DSP
    output logic [6:0] voice_note_o
);

    // MIDI receiver signals
    logic [7:0] rx_packet;
    logic       rx_strobe;

    // Decoder-to-arbitrator event channels
    logic       midi_strobe;
    logic       midi_note_start;
    logic [6:0] midi_note_value;
    logic [6:0] midi_velocity;
    logic       arbitrator_ack;

    logic       aftertouch_strobe;
    logic [6:0] aftertouch_note;
    logic [6:0] aftertouch_value;
    logic       aftertouch_ack;

    // Arbitrator-to-register-file write interface
    logic [6:0] reg_note;
    logic [6:0] reg_voice;
    logic       reg_write;

    // Registered register-file read response, kept internal
    logic [6:0] voice_read_idx_o;
    logic       voice_read_valid_o;

    // Arbitrator-to-mapper scan qualification
    logic scan_active;
    logic scan_aftertouch;

    //========================================================================
    // MIDI receiver (unchanged)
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

        .midi_strobe_o(midi_strobe),
        .midi_note_start_o(midi_note_start),
        .midi_note_value_o(midi_note_value),
        .midi_velocity_o(midi_velocity),
        .arbitrator_ack_i(arbitrator_ack),

        .aftertouch_strobe_o(aftertouch_strobe),
        .aftertouch_note_o(aftertouch_note),
        .aftertouch_value_o(aftertouch_value),
        .aftertouch_ack_i(aftertouch_ack),

        .midi_sustain_o(midi_sustain_o),
        .midi_sostenuto_o(midi_sostenuto_o),
        .midi_una_corda_o(midi_una_corda_o),
        .midi_sound_off_o(midi_sound_off_o),
        .midi_notes_off_o(midi_notes_off_o),
        .midi_pitch_bend_o(midi_pitch_bend_o)
    );

    assign midi_strobe_o     = midi_strobe;
    assign midi_note_start_o = midi_note_start;
    assign midi_note_value_o = midi_note_value;

    //========================================================================
    // Voice arbitrator
    //========================================================================

    t02_voice_arbitrator t02_voice_arbitrator_inst (
        .clk(clk),
        .nrst(nrst),

        .midi_strobe_i(midi_strobe),
        .midi_start_i(midi_note_start),
        .midi_note_i(midi_note_value),
        .midi_ack_o(arbitrator_ack),

        .aftertouch_strobe_i(aftertouch_strobe),
        .aftertouch_note_i(aftertouch_note),
        .aftertouch_ack_o(aftertouch_ack),

        .reg_note_i(voice_note_o),
        .reg_read_addr_i(voice_read_idx_o),
        .reg_read_valid_i(voice_read_valid_o),

        .reg_note_o(reg_note),
        .reg_voice_o(reg_voice),
        .reg_write_o(reg_write),
        .reg_free_i(voice_free_i),

        .scan_active_o(scan_active),
        .scan_aftertouch_o(scan_aftertouch)
    );

    //========================================================================
    // Voice mapper
    //========================================================================

    t02_voice_mapper t02_voice_mapper_inst (
        .midi_strobe_i(midi_strobe),
        .midi_note_start_i(midi_note_start),
        .midi_note_i(midi_note_value),
        .midi_velocity_i(midi_velocity),

        .aftertouch_strobe_i(aftertouch_strobe),
        .aftertouch_note_i(aftertouch_note),
        .aftertouch_value_i(aftertouch_value),

        .scan_active_i(scan_active),
        .scan_aftertouch_i(scan_aftertouch),

        .reg_write_i(reg_write),
        .reg_write_addr_i(reg_voice),
        .reg_write_note_i(reg_note),

        .reg_read_note_i(voice_note_o),
        .reg_read_addr_i(voice_read_idx_o),
        .reg_read_valid_i(voice_read_valid_o),
        .reg_free_i(voice_free_i),

        .velocity_o(midi_velocity_o),
        .velocity_start_valid_o(midi_velocity_start_valid_o),
        .velocity_end_valid_o(midi_velocity_end_valid_o),
        .aftertouch_o(midi_aftertouch_o),
        .aftertouch_valid_o(midi_aftertouch_valid_o)
    );

    //========================================================================
    // Voice register file (unchanged)
    //========================================================================

    t02_voice_reg_file t02_voice_reg_file_inst (
        .clk(clk),
        .nrst(nrst),

        .read_en(voice_read_en_i),
        .voice_read_idx_i(voice_read_idx_i),

        .write_en(reg_write),
        .voice_write_idx_i(reg_voice),
        .note_i(reg_note),

        .note_o(voice_note_o),
        .voice_read_idx_o(voice_read_idx_o),
        .read_valid_o(voice_read_valid_o)
    );

endmodule
