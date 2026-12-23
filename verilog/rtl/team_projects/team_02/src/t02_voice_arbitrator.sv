// SPDX-License-Identifier: Apache-2.0
// Serializes Note On allocation, Note Off scans, and polyphonic-aftertouch scans.

module t02_voice_arbitrator (
    input  logic       clk,
    input  logic       nrst,

    // Note event from MIDI decoder (held until acknowledged)
    input  logic       midi_strobe_i,
    input  logic       midi_start_i,
    input  logic [6:0] midi_note_i,
    output logic       midi_ack_o,

    // Polyphonic aftertouch event from MIDI decoder (held until acknowledged)
    input  logic       aftertouch_strobe_i,
    input  logic [6:0] aftertouch_note_i,
    output logic       aftertouch_ack_o,

    // Registered shared-register-file read response
    input  logic [6:0] reg_note_i,
    input  logic [6:0] reg_read_addr_i,
    input  logic       reg_read_valid_i,

    // Register-file write request
    output logic [6:0] reg_note_o,
    output logic [6:0] reg_voice_o,
    output logic       reg_write_o,

    // A note has reached zero volume for the voice at reg_read_addr_i
    input  logic       reg_free_i,

    // Qualifies the read-response stream currently being scanned
    output logic       scan_active_o,
    output logic       scan_aftertouch_o
);

    typedef enum logic [2:0] {
        IDLE,
        WAIT_SCAN,
        SCAN,
        ACK,
        WAIT_RELEASE
    } state_t;

    state_t state_q, state_d;

    logic [6:0] event_note_q, event_note_d;
    logic       event_start_q, event_start_d;
    logic       event_aftertouch_q, event_aftertouch_d;
    logic       scan_entry;

    always_ff @(posedge clk or negedge nrst) begin
        if (!nrst) begin
            state_q             <= IDLE;
            event_note_q        <= '0;
            event_start_q       <= 1'b0;
            event_aftertouch_q  <= 1'b0;
        end else begin
            state_q             <= state_d;
            event_note_q        <= event_note_d;
            event_start_q       <= event_start_d;
            event_aftertouch_q  <= event_aftertouch_d;
        end
    end

    always_comb begin
        state_d             = state_q;
        event_note_d        = event_note_q;
        event_start_d       = event_start_q;
        event_aftertouch_d  = event_aftertouch_q;
        scan_entry          = 1'b0;

        reg_write_o         = 1'b0;
        reg_voice_o         = reg_read_addr_i;
        reg_note_o          = '0;
        midi_ack_o          = 1'b0;
        aftertouch_ack_o    = 1'b0;

        case (state_q)
            IDLE: begin
                // Give note events priority if both request channels are pending.
                if (midi_strobe_i) begin
                    event_note_d       = midi_note_i;
                    event_start_d      = midi_start_i;
                    event_aftertouch_d = 1'b0;
                    // MIDI note 0 is reserved as the empty-voice marker.
                    // A Note On for note 0 is acknowledged and discarded.
                    if (midi_start_i && midi_note_i == 7'd0)
                        state_d = ACK;
                    else
                        state_d = WAIT_SCAN;
                end else if (aftertouch_strobe_i) begin
                    event_note_d       = aftertouch_note_i;
                    event_start_d      = 1'b0;
                    event_aftertouch_d = 1'b1;
                    state_d            = WAIT_SCAN;
                end
            end

            WAIT_SCAN: begin
                // Start each full scan at voice 0. The first response is also
                // processed in this cycle.
                if (reg_read_valid_i && reg_read_addr_i == 7'd0) begin
                    scan_entry = 1'b1;
                    state_d    = SCAN;
                end
            end

            SCAN: begin
                if (reg_read_valid_i)
                    scan_entry = 1'b1;
            end

            ACK: begin
                if (event_aftertouch_q)
                    aftertouch_ack_o = 1'b1;
                else
                    midi_ack_o = 1'b1;
                state_d = WAIT_RELEASE;
            end

            WAIT_RELEASE: begin
                if (event_aftertouch_q) begin
                    if (!aftertouch_strobe_i)
                        state_d = IDLE;
                end else begin
                    if (!midi_strobe_i)
                        state_d = IDLE;
                end
            end

            default: state_d = IDLE;
        endcase

        // Process the currently returned voice during each scan entry.
        if (scan_entry) begin
            if (!event_aftertouch_q && event_start_q) begin
                // Allocate the first empty entry. A nonzero note is required
                // because note 0 is the proof-of-concept empty marker.
                if ((reg_note_i == 7'd0 || reg_free_i) && event_note_q != 7'd0) begin
                    reg_write_o = 1'b1;
                    reg_note_o  = event_note_q;
                    reg_voice_o = reg_read_addr_i;
                    state_d     = ACK;
                end else if (reg_read_addr_i == 7'd127) begin
                    // Full voice table: acknowledge and drop the Note On.
                    state_d = ACK;
                end
            end else begin
                // Note Off and aftertouch both scan all voices. They do not
                // modify the note register; the mapper delivers their events
                // to the current voice and the envelope later frees it.
                if (reg_read_addr_i == 7'd127)
                    state_d = ACK;
            end
        end

        // Free completed voices through the same write port. A Note On may
        // reuse a voice on the same cycle that reg_free_i retires it; in that
        // case the allocation write intentionally takes priority.
        if (reg_read_valid_i && reg_free_i && !reg_write_o) begin
            reg_write_o = 1'b1;
            reg_note_o  = '0;
            reg_voice_o = reg_read_addr_i;
        end

        // These outputs qualify the exact registered read response being
        // consumed by the arbitrator and mapper, including the first entry.
        scan_active_o      = scan_entry;
        scan_aftertouch_o  = event_aftertouch_q;
    end

endmodule
