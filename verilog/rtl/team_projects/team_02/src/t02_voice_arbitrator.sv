module t02_voice_arbitrator (
    input logic clk, nrst,

    // From MIDI decoder
    input logic midi_strobe_i,
    input logic midi_start_i,
    input logic [6:0] midi_note_i,

    // To MIDI decoder
    output logic midi_ack_o,

    // From shared register file read port
    input logic [6:0] reg_note_i,
    input logic [6:0] reg_read_addr_i,
    input logic reg_read_valid_i,

    // To register file write port
    output logic [6:0] reg_note_o,
    output logic [6:0] reg_voice_o,
    output logic reg_write_o,

    // A note has reached 0 volume and should be cleared
    // This is guarenteed to be the index at reg_read_addr_i
    input logic reg_free_i
);

    typedef enum logic [2:0] {
        IDLE,
        WAIT_SCAN,
        SCAN,
        ACK,
        WAIT_RELEASE
    } state_t;

    state_t state_d, state_q;

    logic [6:0] midi_note_q;
    logic midi_start_q;
    logic request_latch;
    logic scan_entry;

    always_ff @(posedge clk, negedge nrst) begin
        if (!nrst) begin
            state_q      <= IDLE;
            midi_note_q  <= '0;
            midi_start_q <= 1'b0;
        end else begin
            state_q <= state_d;

            if (request_latch) begin
                midi_note_q  <= midi_note_i;
                midi_start_q <= midi_start_i;
            end
        end
    end

    always_comb begin
        state_d       = state_q;
        request_latch = 1'b0;
        scan_entry    = 1'b0;

        reg_write_o = 1'b0;
        reg_voice_o = reg_read_addr_i;
        reg_note_o  = '0;
        midi_ack_o  = 1'b0;

        case (state_q)
            IDLE: begin
                if (midi_strobe_i) begin
                    request_latch = 1'b1;
                    state_d       = WAIT_SCAN;
                end
            end

            WAIT_SCAN: begin
                if (reg_read_valid_i &&
                    reg_read_addr_i == 7'd0) begin
                    scan_entry = 1'b1;
                    state_d    = SCAN;
                end
            end

            SCAN: begin
                scan_entry = reg_read_valid_i;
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

        // Process voice 0 as well as all subsequent valid results.
        if (scan_entry) begin
            if (midi_start_q && reg_note_i == '0) begin
                reg_write_o = 1'b1;
                reg_note_o  = midi_note_q;
                state_d     = ACK;
            end else begin
                if (!midi_start_q &&
                    reg_note_i == midi_note_q) begin
                    reg_write_o = 1'b1;
                    reg_note_o  = '0;
                end

                if (reg_read_addr_i == 7'd127)
                    state_d = ACK;
            end
        end

        // Clear envelope-finished voices on valid reads when MIDI isn't already writing.
        if (reg_read_valid_i && reg_free_i && !reg_write_o) begin
            reg_write_o = 1'b1;
            reg_note_o  = '0;
        end
    end

endmodule