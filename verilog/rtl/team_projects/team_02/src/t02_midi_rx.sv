module t02_midi_rx (
    input logic clk, nrst,
    input logic midi_i,

    output logic [7:0] rx_packet, //MIDI packet data
    output logic rx_strobe //pulses high with new recieved packet
);

    //MIDI input synchronizer
    logic [1:0] midi_sync;
    always_ff @(posedge clk, negedge nrst) begin
        if (!nrst) begin
            midi_sync <= '1;
        end else begin
            midi_sync[0] <= midi_i;
            midi_sync[1] <= midi_sync[0];
        end
    end

    logic [7:0] packet_d, packet_q;
    logic [10:0] baud_count_d, baud_count_q;
    logic [3:0] bit_count_d, bit_count_q;

    typedef enum logic [2:0] {
        IDLE,
        SYNC,
        SHIFT,
        WAIT,
        DONE
    } state_t;

    state_t state_d, state_q;

    always_ff @(posedge clk, negedge nrst) begin
        if (!nrst) begin
            packet_q <= '0;
            baud_count_q <= '0;
            state_q <= IDLE;
            bit_count_q <= '0;
        end else begin
            packet_q <= packet_d;
            baud_count_q <= baud_count_d;
            state_q <= state_d;
            bit_count_q <= bit_count_d;
        end
    end

    always_comb begin
        packet_d = packet_q;
        state_d = state_q;
        rx_strobe = 0;
        baud_count_d = baud_count_q;
        bit_count_d = bit_count_q;
        case (state_q)
            IDLE: begin
                baud_count_d = '0;
                if (!midi_sync[1]) begin
                    state_d = SYNC;
                end
            end
            SYNC: begin
                if (baud_count_q == 1919) begin // 1 + 1/2 baud period at 40MHz sys clock
                    baud_count_d = '0;
                    state_d = SHIFT;
                end else begin
                    baud_count_d = baud_count_q + 1;
                end
            end
            SHIFT: begin
                packet_d = {midi_sync[1], packet_q[7:1]}; //sample and shift
                bit_count_d = bit_count_q + 1;
                baud_count_d = 0;
                state_d = WAIT;
            end
            WAIT: begin
                if (bit_count_q == 8) begin
                    if (baud_count_q == 1279) begin
                        baud_count_d = 0;
                        bit_count_d  = 0;
                        if (midi_sync[1]) begin //basic framing check
                            state_d = DONE;
                        end else begin
                            state_d = IDLE;
                        end
                    end else begin
                        baud_count_d = baud_count_q + 1;
                    end
                end else if (baud_count_q == 1279) begin
                    baud_count_d = 0;
                    state_d = SHIFT;
                end else begin
                    baud_count_d = baud_count_q + 1;
                end
            end
            DONE: begin
                rx_strobe = 1;
                state_d = IDLE;
            end
            default: state_d = IDLE;
        endcase
    end

    assign rx_packet = packet_q;
endmodule
