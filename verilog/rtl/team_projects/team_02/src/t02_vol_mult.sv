module t02_vol_mult (
    input  wire clk,
    input  wire nrst,
    input  wire signed [15:0] sample, //Q16.0
    input  wire [15:0] q0p16_mult, //Q0.16
    output reg signed [31:0] scaled_sample //Q16.16
);

    // Explicit sign-extension for sample and zero-extension for q0p16_mult
    // (17-bit x 17-bit -> 34-bit internal product, upper bit is redundant sign)
    wire signed [16:0] sample_ext = {sample[15], sample};
    wire signed [16:0] mult_ext   = {1'b0, q0p16_mult};

    wire signed [33:0] product = sample_ext * mult_ext;

    always @(posedge clk, negedge nrst) begin
        if (!nrst) begin
            scaled_sample <= 32'd0;
        end else begin
            // Truncate only the redundant top sign bits; full Q16.16-scaled
            // precision is preserved in-flight for the mixer accumulator.
            scaled_sample <= product[31:0];
        end
    end

endmodule