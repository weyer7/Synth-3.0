module t02_voice_arbitrator (
    input logic clk, nrst,

    // From MIDI decoder
    input logic midi_strobe_i,
    input logic midi_start_i,
    input logic [6:0] midi_note_i,

    // To MIDI decoder
    output logic midi_ack_o,

    // To register file
    output logic [6:0] reg_note_o,
    output logic reg_write_o,
    output logic reg_read_o,
    output logic [6:0] reg_voice_o,

    // From register file
    input logic [6:0] reg_note_i
);

    typedef enum logic [2:0] {
        IDLE,
        READ_VOICE,
        CHECK_VOICE,
        WRITE_NOTE,
        WRITE_BLANK,
        ACK,
        WAIT_RELEASE
    } state_t;

    state_t state_d, state_q;

    logic [6:0] reg_pointer_d, reg_pointer_q;
    logic [6:0] midi_note_q;
    logic midi_start_q;
    logic request_latch;

    always_ff @(posedge clk, negedge nrst) begin
        if (!nrst) begin
            reg_pointer_q <= '0;
            state_q       <= IDLE;
            midi_note_q   <= '0;
            midi_start_q  <= 1'b0;
        end else begin
            reg_pointer_q <= reg_pointer_d;
            state_q       <= state_d;

            if (request_latch) begin
                midi_note_q  <= midi_note_i;
                midi_start_q <= midi_start_i;
            end
        end
    end

    always_comb begin
        reg_pointer_d = reg_pointer_q;
        state_d       = state_q;

        request_latch = 1'b0;
        reg_write_o   = 1'b0;
        reg_read_o    = 1'b0;
        reg_voice_o   = reg_pointer_q;
        reg_note_o    = '0;
        midi_ack_o    = 1'b0;

        case (state_q)
            IDLE: begin
                if (midi_strobe_i) begin
                    request_latch = 1'b1;
                    reg_pointer_d = '0;
                    state_d       = READ_VOICE;
                end
            end

            READ_VOICE: begin
                reg_read_o = 1'b1;
                state_d    = CHECK_VOICE;
            end

            CHECK_VOICE: begin
                if (midi_start_q && reg_note_i == '0) begin
                    state_d = WRITE_NOTE;
                end else if (!midi_start_q &&
                             reg_note_i == midi_note_q) begin
                    state_d = WRITE_BLANK;
                end else if (reg_pointer_q == 7'd127) begin
                    state_d = ACK;
                end else begin
                    reg_pointer_d = reg_pointer_q + 7'd1;
                    state_d       = READ_VOICE;
                end
            end

            WRITE_NOTE: begin
                reg_write_o = 1'b1;
                reg_note_o  = midi_note_q;
                state_d     = ACK;
            end

            WRITE_BLANK: begin
                reg_write_o = 1'b1;
                reg_note_o  = '0;
                state_d     = CHECK_VOICE;
            end

            ACK: begin
                midi_ack_o = 1'b1;
                state_d    = WAIT_RELEASE;
            end

            WAIT_RELEASE: begin
                if (!midi_strobe_i)
                    state_d = IDLE;
            end

            default: state_d = IDLE;
        endcase
    end

endmodule
