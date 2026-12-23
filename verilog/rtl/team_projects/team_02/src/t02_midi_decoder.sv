module t02_midi_decoder (
    input logic clk, nrst,

    //from midi rx
    input logic rx_strobe_i,
    input logic [7:0] rx_packet_i,

    //to arbitrator (held until next set of packets are recieved)
    output logic midi_strobe_o,
    output logic midi_note_start_o,
    output logic [6:0] midi_note_value_o,
    
    //from arbitrator
    input logic arbitrator_ack_i,

    //to downstream logic (held until next set of packets are recieved)
    output logic [6:0] midi_velocity_o, midi_aftertouch_o, //velocity is attack or release depending on status 0x9 vs 0x8
    output logic [6:0] midi_sustain_o, midi_sostenuto_o, midi_una_corda_o,
    output logic midi_sound_off_o,
    output logic midi_notes_off_o,
    output logic [13:0] midi_pitch_bend_o
);
    logic [7:0] status, data0, data1;

endmodule