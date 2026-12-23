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
    logic [7:0] status, data0, data1;
    logic data_count;

    always_ff @(posedge clk, negedge nrst) begin
        if (!nrst) begin
            status              <= '0;
            data0               <= '0;
            data1               <= '0;
            data_count          <= '0;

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
            //Arbitrator handshake
            if (arbitrator_ack_i)
                midi_strobe_o <= 1'b0;

            if (rx_strobe_i) begin
                if (rx_packet_i[7]) begin
                    //Status byte
                    data_count <= 1'b0;

                    if (rx_packet_i[7:4] >= 4'h8 &&
                        rx_packet_i[7:4] <= 4'hE) begin
                        //Channel voice status; retain for running status
                        status <= rx_packet_i;
                    end else if (rx_packet_i[7:4] == 4'hF) begin
                        //System common messages cancel running status.
                        //Real-time messages (F8-FF) do not.
                        if (rx_packet_i[3:0] < 4'h8)
                            status <= '0;
                    end else begin
                        status <= '0;
                    end
                end else if (status != '0) begin
                    //Data byte
                    if (!data_count) begin
                        data0 <= rx_packet_i;
                        data_count <= 1'b1;

                        //One-data-byte channel messages
                        case (status[7:4])
                            4'hD: begin
                                //Channel pressure
                                midi_aftertouch_o <= rx_packet_i[6:0];
                                data_count <= 1'b0;
                            end

                            default: begin
                                //Wait for second data byte
                            end
                        endcase
                    end else begin
                        data1 <= rx_packet_i;
                        data_count <= 1'b0;

                        //Two-data-byte channel messages
                        case (status[7:4])
                            4'h8: begin
                                //Note Off
                                midi_note_value_o <= data0[6:0];
                                midi_velocity_o <= rx_packet_i[6:0];
                                midi_note_start_o <= 1'b0;
                                midi_strobe_o <= 1'b1;
                            end

                            4'h9: begin
                                //Note On; velocity zero is equivalent to Note Off
                                midi_note_value_o <= data0[6:0];
                                midi_velocity_o <= rx_packet_i[6:0];
                                midi_note_start_o <= (rx_packet_i[6:0] != 0);
                                midi_strobe_o <= 1'b1;
                            end

                            4'hA: begin
                                //Polyphonic key pressure
                                midi_aftertouch_o <= rx_packet_i[6:0];
                            end

                            4'hB: begin
                                //Control Change
                                //Command flags describe the most recent CC.
                                midi_sound_off_o <= 1'b0;
                                midi_notes_off_o <= 1'b0;

                                case (data0[6:0])
                                    7'd64: midi_sustain_o   <= rx_packet_i[6:0];
                                    7'd66: midi_sostenuto_o <= rx_packet_i[6:0];
                                    7'd67: midi_una_corda_o <= rx_packet_i[6:0];

                                    7'd120: midi_sound_off_o <= 1'b1;
                                    7'd123: midi_notes_off_o <= 1'b1;

                                    default: begin
                                        //Unsupported controller
                                    end
                                endcase
                            end

                            4'hE: begin
                                //Pitch bend: LSB first, then MSB
                                midi_pitch_bend_o <= {
                                    rx_packet_i[6:0],
                                    data0[6:0]
                                };
                            end

                            default: begin
                                //Unsupported channel message
                            end
                        endcase
                    end
                end
            end
        end
    end

endmodule