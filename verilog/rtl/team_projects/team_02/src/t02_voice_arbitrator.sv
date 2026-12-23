module t02_voice_arbitrator (
    input logic clk, nrst,

    //from MIDI decoder
    input logic midi_strobe_i,
    input logic midi_start_i,
    input logic [6:0] midi_note_i,
    // input logic vel_i,

    //to MIDI decoder
    output logic midi_ack_o, //the above data should be held until this is high again

    //to reg file
    output logic [6:0] reg_note_o, //data to write to voice
    output logic reg_write_o, //write enable
    output logic reg_read_o, //read enable (probably not necessary)
    output logic [6:0] reg_voice_o, //addr

    //from reg file
    input logic [6:0] reg_note_i
);
    //this module should sequentially comb through the voice mask and place incoming notes where they're avalible
    //we can do this because the MIDI 1.0 TX rate allows 10s of thousands of cycles to process each start/stop

    //only need to find a free bit to place a note with a voice
    //need to get each voice's note to clear notes matching the MIDI stop note
    // logic [127:0] voice_avail_mask_d, voice_avail_mask_q;

    // always_ff @(posedge clk, negedge nrst) begin
    //     if (!nrst) begin
    //         voice_avail_mask_q <= '1;
    //     end else begin
    //         voice avail_mask_q <= voice_avail_mask_d;
    //     end
    // end

    //use MIDI request latch instead of forcing decoder to hold

    typedef enum logic [2:0] {
        IDLE,
        SEARCH_FREE,
        WRITE_NOTE,
        SEARCH_NOTES,
        WRITE_BLANK
    } state_t;

    logic [6:0] reg_pointer_d, reg_pointer_q; //there are 128 voices in the reg file
    state_t state_d, state_q;
    // logic min_volume_d, min_volume_q; //in the case of no free notes, we write to the note with the lowest volume
    //this is stored in SRAM, so this may be a bad idea.
    
    always_ff @(posedge clk, negedge nrst) begin
        if (!nrst) begin
            reg_pointer_q <= '0;
            state_q <= IDLE;
        end else begin
            reg_pointer_q <= reg_pointer_d;
            state_q <= state_d;
        end
    end

    always_comb begin
        reg_pointer_d = reg_pointer_q;
        reg_write_o = 0;
        reg_read_o = 0;
        reg_voice_o = '0;
        reg_note_o = '0;
        midi_ack_o = 0;
        state_d = state_q;
        case (state_q)
            IDLE: begin
                midi_ack_o = 1;
                if (midi_strobe_i && midi_start_i) begin
                    state_d = SEARCH_FREE; //note to be assigned to a voice
                    reg_pointer_d = '0;
                    midi_ack_o = 0;
                end
                if (midi_strobe_i && !midi_start_i) begin
                    state_d = SEARCH_NOTES;
                    reg_pointer_d = '0;
                    midi_ack_o = 0;
                end
            end
            SEARCH_FREE: begin
                reg_read_o = 1;
                reg_voice_o = reg_pointer_q; //address
                reg_pointer_d = reg_pointer_q + 1;
                if (reg_note_i == '0) begin //found empty note
                    state_d = WRITE_NOTE;
                    reg_pointer_d = reg_pointer_q; //don't increment
                end else if (reg_pointer_d == 7'd0) begin //nothing free
                    state_d = IDLE;
                    midi_ack_o = 1; //ack without starting the note
                end
            end
            WRITE_NOTE: begin
                reg_write_o = 1;
                reg_note_o = midi_note_i;
                reg_voice_o = reg_pointer_q;
                state_d = IDLE;
                midi_ack_o = 1; //successfully wrote the note
            end
            SEARCH_NOTES: begin
                reg_read_o = 1;
                reg_voice_o = reg_pointer_q; //address
                reg_pointer_d = reg_pointer_q + 1;
                if (reg_note_i == midi_note_i) begin
                    state_d = WRITE_BLANK;
                    reg_pointer_d = reg_pointer_q;
                end else if (reg_pointer_d == 7'd0) begin //no not was found to end
                    state_d = IDLE;
                    midi_ack_o = 1; //ack without clearing a voice
                end
            end
            WRITE_BLANK: begin
                reg_write_o = 1;
                reg_note_o = '0;
                reg_voice_o = reg_pointer_q;
                state_d = IDLE;
                midi_ack_o = 1; //successfully cleared the note
            end
            default: state_d = SEARCH_NOTES;
        endcase
    end

endmodule