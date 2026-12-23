module t02_voice_reg_file (
    input logic clk, nrst,

    input logic read_en, write_en,
    input logic [6:0] voice_read_idx_i, voice_write_idx_i,
    input logic [6:0] note_i,

    output logic [6:0] note_o,
    output logic [6:0] voice_read_idx_o,
    output logic read_valid_o
);
    logic [6:0] voices_q [128];
    logic [6:0] voices_d [128];
    logic [6:0] note_d, note_q;

    always_ff @(posedge clk, negedge nrst) begin
        if (!nrst) begin
            for (int i = 0; i < 128; i ++)
                voices_q[i] <= '0;
            note_q <= '0;
            voice_read_idx_o <= '0;
            read_valid_o <= 1'b0;
        end else begin
            for (int i = 0; i < 128; i ++)
                voices_q[i] <= voices_d[i];
            note_q <= note_d;
            voice_read_idx_o <= voice_read_idx_i;
            read_valid_o <= read_en;
        end
    end

    always_comb begin
        for (int i = 0; i < 128; i ++)
            voices_d[i] = voices_q[i];
        note_d = '0;
        if (read_en) begin
            note_d = voices_q[voice_read_idx_i];
        end

        if (write_en) begin
            voices_d[voice_write_idx_i] = note_i;
        end
    end

    assign note_o = note_q; //synchronous read

endmodule