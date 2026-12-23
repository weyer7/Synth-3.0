// SPDX-License-Identifier: Apache-2.0
// Converts arbitrator activity into events for the currently-read voice.
// No per-voice velocity or aftertouch storage is required.

module t02_voice_mapper (
    // Note event held by the decoder while the arbitrator services it
    input  logic       midi_strobe_i,
    input  logic       midi_note_start_i,
    input  logic [6:0] midi_note_i,
    input  logic [6:0] midi_velocity_i,

    // Polyphonic aftertouch event held by the decoder during its scan
    input  logic       aftertouch_strobe_i,
    input  logic [6:0] aftertouch_note_i,
    input  logic [6:0] aftertouch_value_i,

    // Arbitrator scan qualification
    input  logic       scan_active_i,
    input  logic       scan_aftertouch_i,

    // Arbitrator's register-file write request (nonzero note = allocation)
    input  logic       reg_write_i,
    input  logic [6:0] reg_write_addr_i,
    input  logic [6:0] reg_write_note_i,

    // Registered voice-register-file read response
    input  logic [6:0] reg_read_note_i,
    input  logic [6:0] reg_read_addr_i,
    input  logic       reg_read_valid_i,
    input  logic       reg_free_i,

    // Events aligned to the voice currently being processed
    output logic [6:0] velocity_o,
    output logic       velocity_start_valid_o,
    output logic       velocity_end_valid_o,
    output logic [6:0] aftertouch_o,
    output logic       aftertouch_valid_o
);

    // Values are meaningful only when their corresponding valid is asserted.
    // Keeping them directly connected avoids unnecessary per-voice storage.
    always_comb begin
        velocity_o             = midi_velocity_i;
        aftertouch_o           = aftertouch_value_i;
        velocity_start_valid_o = 1'b0;
        velocity_end_valid_o   = 1'b0;
        aftertouch_valid_o     = 1'b0;

        // A Note On allocation is written against the same registered read
        // address currently being processed. The register file is read-first,
        // but this write notification identifies the newly allocated voice.
        if (reg_read_valid_i && reg_write_i &&
            reg_write_note_i != 7'd0 &&
            reg_write_addr_i == reg_read_addr_i &&
            midi_strobe_i && midi_note_start_i) begin
            velocity_start_valid_o = 1'b1;
        end

        // Do not deliver a new event to a voice that is simultaneously being
        // retired by the DSP's zero-volume indication.
        if (scan_active_i && reg_read_valid_i && !reg_free_i &&
            reg_read_note_i != 7'd0) begin
            if (scan_aftertouch_i) begin
                if (aftertouch_strobe_i &&
                    reg_read_note_i == aftertouch_note_i)
                    aftertouch_valid_o = 1'b1;
            end else begin
                if (midi_strobe_i && !midi_note_start_i &&
                    reg_read_note_i == midi_note_i)
                    velocity_end_valid_o = 1'b1;
            end
        end
    end


endmodule
