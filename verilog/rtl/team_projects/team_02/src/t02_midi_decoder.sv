//ports specified by me, implemented by ChatGPT

module t02_midi_decoder (
    input logic clk, nrst,

    //from midi rx
    input logic rx_strobe_i,
    input logic [7:0] rx_packet_i,

    //to arbitrator (held until acknowledged)
    output logic midi_strobe_o,
    output logic midi_note_start_o,
    output logic [6:0] midi_note_value_o,

    //from arbitrator
    input logic arbitrator_ack_i,

    //to downstream logic (held until next matching message)
    output logic [6:0] midi_velocity_o, midi_aftertouch_o,
    output logic [6:0] midi_sustain_o, midi_sostenuto_o, midi_una_corda_o,
    output logic midi_sound_off_o,
    output logic midi_notes_off_o,
    output logic [13:0] midi_pitch_bend_o
);
    logic [7:0] status_q, status_d;
    logic [6:0] data0_q, data0_d;
    logic data_count_q, data_count_d;

    logic midi_strobe_d, midi_note_start_d;
    logic [6:0] midi_note_value_d;
    logic [6:0] midi_velocity_d, midi_aftertouch_d;
    logic [6:0] midi_sustain_d, midi_sostenuto_d, midi_una_corda_d;
    logic midi_sound_off_d, midi_notes_off_d;
    logic [13:0] midi_pitch_bend_d;

    always_ff @(posedge clk, negedge nrst) begin
        if (!nrst) begin
            status_q            <= '0;
            data0_q             <= '0;
            data_count_q        <= '0;

            midi_strobe_o       <= 1'b0;
            midi_note_start_o   <= 1'b0;
            midi_note_value_o   <= '0;

            midi_velocity_o     <= '0;
            midi_aftertouch_o   <= '0;
            midi_sustain_o      <= '0;
            midi_sostenuto_o    <= '0;
            midi_una_corda_o    <= '0;
            midi_sound_off_o    <= 1'b0;
            midi_notes_off_o    <= 1'b0;
            midi_pitch_bend_o   <= 14'd8192;
        end else begin
            status_q            <= status_d;
            data0_q             <= data0_d;
            data_count_q        <= data_count_d;

            midi_strobe_o       <= midi_strobe_d;
            midi_note_start_o   <= midi_note_start_d;
            midi_note_value_o   <= midi_note_value_d;

            midi_velocity_o     <= midi_velocity_d;
            midi_aftertouch_o   <= midi_aftertouch_d;
            midi_sustain_o      <= midi_sustain_d;
            midi_sostenuto_o    <= midi_sostenuto_d;
            midi_una_corda_o    <= midi_una_corda_d;
            midi_sound_off_o    <= midi_sound_off_d;
            midi_notes_off_o    <= midi_notes_off_d;
            midi_pitch_bend_o   <= midi_pitch_bend_d;
        end
    end

    always_comb begin
        status_d             = status_q;
        data0_d              = data0_q;
        data_count_d         = data_count_q;

        midi_strobe_d        = midi_strobe_o;
        midi_note_start_d    = midi_note_start_o;
        midi_note_value_d    = midi_note_value_o;

        midi_velocity_d      = midi_velocity_o;
        midi_aftertouch_d    = midi_aftertouch_o;
        midi_sustain_d       = midi_sustain_o;
        midi_sostenuto_d     = midi_sostenuto_o;
        midi_una_corda_d     = midi_una_corda_o;
        midi_sound_off_d     = midi_sound_off_o;
        midi_notes_off_d     = midi_notes_off_o;
        midi_pitch_bend_d    = midi_pitch_bend_o;

        //Arbitrator handshake
        if (arbitrator_ack_i)
            midi_strobe_d = 1'b0;

        if (rx_strobe_i) begin
            if (rx_packet_i[7]) begin
                //Status byte
                data_count_d = 1'b0;

                if (rx_packet_i[7:4] >= 4'h8 &&
                    rx_packet_i[7:4] <= 4'hE) begin
                    status_d = rx_packet_i;
                end else if (rx_packet_i[7:4] == 4'hF) begin
                    //System common cancels running status; realtime does not
                    if (rx_packet_i[3:0] < 4'h8)
                        status_d = '0;
                end else begin
                    status_d = '0;
                end
            end else if (status_q != '0) begin
                //Data byte
                if (!data_count_q) begin
                    data0_d = rx_packet_i[6:0];
                    data_count_d = 1'b1;

                    //One-data-byte channel messages
                    if (status_q[7:4] == 4'hD) begin
                        midi_aftertouch_d = rx_packet_i[6:0];
                        data_count_d = 1'b0;
                    end
                end else begin
                    data_count_d = 1'b0;

                    case (status_q[7:4])
                        4'h8: begin
                            //Note Off
                            midi_note_value_d = data0_q;
                            midi_velocity_d = rx_packet_i[6:0];
                            midi_note_start_d = 1'b0;
                            midi_strobe_d = 1'b1;
                        end

                        4'h9: begin
                            //Note On; velocity zero is Note Off
                            midi_note_value_d = data0_q;
                            midi_velocity_d = rx_packet_i[6:0];
                            midi_note_start_d = (rx_packet_i[6:0] != 0);
                            midi_strobe_d = 1'b1;
                        end

                        4'hA: begin
                            //Polyphonic key pressure
                            midi_aftertouch_d = rx_packet_i[6:0];
                        end

                        4'hB: begin
                            //Control Change
                            midi_sound_off_d = 1'b0;
                            midi_notes_off_d = 1'b0;

                            case (data0_q)
                                7'd64: midi_sustain_d   = rx_packet_i[6:0];
                                7'd66: midi_sostenuto_d = rx_packet_i[6:0];
                                7'd67: midi_una_corda_d = rx_packet_i[6:0];

                                7'd120: midi_sound_off_d = 1'b1;
                                7'd123: midi_notes_off_d = 1'b1;

                                default: begin
                                end
                            endcase
                        end

                        4'hE: begin
                            //Pitch bend: LSB first, then MSB
                            midi_pitch_bend_d = {
                                rx_packet_i[6:0],
                                data0_q
                            };
                        end

                        default: begin
                        end
                    endcase
                end
            end
        end
    end

endmodule