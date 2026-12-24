module t02_tick_gen (
    input logic clk, nrst,

    output logic env_tick, //is this sample a volume change sample
    output logic samp_tick //40KHz sample sync pulse
);
    parameter ENVELOPE_ROLLOVER_VAL = 16'd400; //400 samples = 10ms
    logic [15:0] count_d, count_q;
    logic [15:0] samp_count_d, samp_count_q;
    logic env_tick_d;

    always_ff @(posedge clk, negedge nrst) begin
        if (!nrst) begin
            count_q <= '0;
            samp_count_q <= '0;
            env_tick <= '0;
        end else begin
            count_q <= count_d;
            samp_count_q <= samp_count_d;
            env_tick <= env_tick_d;
        end
    end

    always_comb begin
        count_d = count_q;
        samp_count_d = samp_count_q;
        env_tick_d = env_tick;
        samp_tick = 0;
        if (count_q < 16'd999) begin
            count_d = count_q + 1;
        end else begin
            samp_tick = 1;
            count_d = '0;
            if (samp_count_q < ENVELOPE_ROLLOVER_VAL - 1) begin
                samp_count_d = samp_count_q + 1;
                env_tick_d = 0;
            end else begin
                env_tick_d = 1;
                samp_count_d = '0;
            end
        end
    end

endmodule