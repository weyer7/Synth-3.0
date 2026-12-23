module t02_front_end (
    input logic clk, nrst,

    input logic midi_i,

    //all of the decoded midi signals and the read ports from the voice reg file to downstream synth logic
    output logic
);
    t02_midi_rx #() t02_midi_rx_inst (.clk(), .nrst(), .midi_i(), .rx_packet(), .rx_strobe());
    t02_midi_decoder #() t02_midi_decoder_inst (.clk(), .nrst(), .rx_strobe_i(), .rx_packet_i(), .midi_strobe_o(), .midi_note_start_o(), .midi_note_value_o(), .arbitrator_ack_i(), .midi_velocity_o(), .midi_aftertouch_o(), .midi_sustain_o(), .midi_sostenuto_o(), .midi_una_corda_o(), .midi_sound_off_o(), .midi_notes_off_o(), .midi_pitch_bend_o());
    t02_voice_arbitrator #() t02_voice_arbitrator_inst (.clk(), .nrst(), .midi_strobe_i(), .midi_start_i(), .midi_note_i(), .midi_ack_o(), .reg_note_i(), .reg_read_addr_i(), .reg_read_valid_i(), .reg_note_o(), .reg_voice_o(), .reg_write_o());
    t02_voice_reg_file #() t02_voice_reg_file_inst (.clk(), .nrst(), .read_en(), .write_en(), .voice_read_idx_i(), .voice_write_idx_i(), .note_i(), .note_o(), .voice_read_idx_o(), .read_valid_o());

endmodule