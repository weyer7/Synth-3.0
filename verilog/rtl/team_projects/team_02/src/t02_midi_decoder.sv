// SPDX-License-Identifier: Apache-2.0
// MIDI protocol decoder for the T02 synthesizer front end.
// Note events and polyphonic-aftertouch events are held until acknowledged.

module t02_midi_decoder (
    input  logic       clk,
    input  logic       nrst,

    // From MIDI receiver
    input  logic       rx_strobe_i,
    input  logic [7:0] rx_packet_i,

    // Note event to voice arbitrator (held until acknowledged)
    output logic       midi_strobe_o,
    output logic       midi_note_start_o,
    output logic [6:0] midi_note_value_o,
    output logic [6:0] midi_velocity_o,
    input  logic       arbitrator_ack_i,

    // Polyphonic key pressure to voice arbitrator (held until acknowledged)
    output logic       aftertouch_strobe_o,
    output logic [6:0] aftertouch_note_o,
    output logic [6:0] aftertouch_value_o,
    input  logic       aftertouch_ack_i,

    // Global controls to downstream logic (held levels)
    output logic [6:0] midi_sustain_o,
    output logic [6:0] midi_sostenuto_o,
    output logic [6:0] midi_una_corda_o,
    output logic       midi_sound_off_o,
    output logic       midi_notes_off_o,
    output logic [13:0] midi_pitch_bend_o
);

    logic [7:0] status_q, status_d;
    logic [6:0] data0_q, data0_d;
    logic       data_count_q, data_count_d;

    logic       midi_strobe_d, midi_note_start_d;
    logic [6:0] midi_note_value_d, midi_velocity_d;
    logic       aftertouch_strobe_d;
    logic [6:0] aftertouch_note_d, aftertouch_value_d;
    logic [6:0] midi_sustain_d, midi_sostenuto_d, midi_una_corda_d;
    logic       midi_sound_off_d, midi_notes_off_d;
    logic [13:0] midi_pitch_bend_d;

    always_ff @(posedge clk or negedge nrst) begin
        if (!nrst) begin
            status_q              <= '0;
            data0_q               <= '0;
            data_count_q          <= 1'b0;

            midi_strobe_o         <= 1'b0;
            midi_note_start_o     <= 1'b0;
            midi_note_value_o     <= '0;
            midi_velocity_o       <= '0;

            aftertouch_strobe_o   <= 1'b0;
            aftertouch_note_o     <= '0;
            aftertouch_value_o    <= '0;

            midi_sustain_o        <= '0;
            midi_sostenuto_o      <= '0;
            midi_una_corda_o      <= '0;
            midi_sound_off_o      <= 1'b0;
            midi_notes_off_o      <= 1'b0;
            midi_pitch_bend_o     <= 14'd8192;
        end else begin
            status_q              <= status_d;
            data0_q               <= data0_d;
            data_count_q          <= data_count_d;

            midi_strobe_o         <= midi_strobe_d;
            midi_note_start_o     <= midi_note_start_d;
            midi_note_value_o     <= midi_note_value_d;
            midi_velocity_o       <= midi_velocity_d;

            aftertouch_strobe_o   <= aftertouch_strobe_d;
            aftertouch_note_o     <= aftertouch_note_d;
            aftertouch_value_o    <= aftertouch_value_d;

            midi_sustain_o        <= midi_sustain_d;
            midi_sostenuto_o      <= midi_sostenuto_d;
            midi_una_corda_o      <= midi_una_corda_d;
            midi_sound_off_o      <= midi_sound_off_d;
            midi_notes_off_o      <= midi_notes_off_d;
            midi_pitch_bend_o     <= midi_pitch_bend_d;
        end
    end

    always_comb begin
        status_d              = status_q;
        data0_d               = data0_q;
        data_count_d          = data_count_q;

        midi_strobe_d         = midi_strobe_o;
        midi_note_start_d     = midi_note_start_o;
        midi_note_value_d     = midi_note_value_o;
        midi_velocity_d       = midi_velocity_o;

        aftertouch_strobe_d   = aftertouch_strobe_o;
        aftertouch_note_d     = aftertouch_note_o;
        aftertouch_value_d    = aftertouch_value_o;

        midi_sustain_d        = midi_sustain_o;
        midi_sostenuto_d      = midi_sostenuto_o;
        midi_una_corda_d      = midi_una_corda_o;
        midi_sound_off_d      = midi_sound_off_o;
        midi_notes_off_d      = midi_notes_off_o;
        midi_pitch_bend_d     = midi_pitch_bend_o;

        // Acknowledge the two independently-held event channels.
        if (arbitrator_ack_i)
            midi_strobe_d = 1'b0;
        if (aftertouch_ack_i)
            aftertouch_strobe_d = 1'b0;

        if (rx_strobe_i) begin
            if (rx_packet_i[7]) begin
                // MIDI real-time bytes (0xF8-0xFF) may appear between any
                // data bytes. They must not disturb running status or framing.
                if (rx_packet_i[7:4] != 4'hF || !rx_packet_i[3]) begin
                    // Channel status 0x80-0xEF establishes running status.
                    // System-common status 0xF0-0xF7 cancels it.
                    data_count_d = 1'b0;
                    if (rx_packet_i[7:4] >= 4'h8 &&
                        rx_packet_i[7:4] <= 4'hE) begin
                        status_d = rx_packet_i;
                    end else begin
                        status_d = '0;
                    end
                end
            end else if (status_q != '0) begin
                // Program Change (0xC) and Channel Pressure (0xD) use one
                // data byte. They are parsed and discarded by this interface.
                if (status_q[7:4] == 4'hC || status_q[7:4] == 4'hD) begin
                    data_count_d = 1'b0;
                end else if (!data_count_q) begin
                    data0_d = rx_packet_i[6:0];
                    data_count_d = 1'b1;
                end else begin
                    data_count_d = 1'b0;
                    case (status_q[7:4])
                        4'h8: begin
                            // Note Off: velocity is the release velocity.
                            // Preserve an outstanding event until it is acked.
                            if (!midi_strobe_o) begin
                                midi_note_value_d = data0_q;
                                midi_velocity_d   = rx_packet_i[6:0];
                                midi_note_start_d = 1'b0;
                                midi_strobe_d     = 1'b1;
                            end
                        end

                        4'h9: begin
                            // Note On with velocity zero is Note Off.
                            if (!midi_strobe_o) begin
                                midi_note_value_d = data0_q;
                                midi_velocity_d   = rx_packet_i[6:0];
                                midi_note_start_d = (rx_packet_i[6:0] != 0);
                                midi_strobe_d     = 1'b1;
                            end
                        end

                        4'hA: begin
                            // Polyphonic key pressure: note followed by pressure.
                            if (!aftertouch_strobe_o) begin
                                aftertouch_note_d   = data0_q;
                                aftertouch_value_d  = rx_packet_i[6:0];
                                aftertouch_strobe_d = 1'b1;
                            end
                        end

                        4'hB: begin
                            // Control Change. The controller values remain
                            // available as levels to the downstream pipeline.
                            midi_sound_off_d = 1'b0;
                            midi_notes_off_d = 1'b0;
                            case (data0_q)
                                7'd64:  midi_sustain_d   = rx_packet_i[6:0];
                                7'd66:  midi_sostenuto_d = rx_packet_i[6:0];
                                7'd67:  midi_una_corda_d = rx_packet_i[6:0];
                                7'd120: midi_sound_off_d = 1'b1;
                                7'd123: midi_notes_off_d = 1'b1;
                                default: begin
                                end
                            endcase
                        end

                        4'hE: begin
                            // Pitch bend: LSB first, then MSB.
                            midi_pitch_bend_d = {rx_packet_i[6:0], data0_q};
                        end

                        default: begin
                        end
                    endcase
                end
            end
        end
    end

endmodule
