// Alex Weyer
// 9/5/2026
module CF_SRAM_1024x32 (
    output reg  [31:0] DO,
    input  wire [11:0] AD,
    input  wire [31:0] BEN,
    input  wire        CLKin,
    input  wire [31:0] DI,
    input  wire        EN,
    input  wire        R_WB,

    // Unused ASIC pins
    output wire        ScanOutCC,
    input  wire        ScanInCC, ScanInDL, ScanInDR,
    input  wire        SM, TM, WLBI, WLOFF, vpwrac, vpwrpc
    `ifdef USE_PG_PIN
    , input wire       vgnd, vnb, vpb, vpwra, vpwrm, vpwrp
    `endif
);
    assign ScanOutCC = 1'b0;

    // 1024 x 32-bit BRAM Array
    (* ram_style = "block" *) reg [31:0] memory [0:1023];

    // Decode 32-bit BEN back into 4-bit byte-enable lines for BRAM inferencing
    wire [3:0] byte_en = {BEN[24], BEN[16], BEN[8], BEN[0]};

    always @(posedge CLKin) begin
        if (EN) begin
            if (R_WB) begin
                // Synchronous Read
                DO <= memory[AD[9:0]];
            end else begin
                // Synchronous Write with 4-bit Byte Enables
                if (byte_en[0]) memory[AD[9:0]][7:0]   <= DI[7:0];
                if (byte_en[1]) memory[AD[9:0]][15:8]  <= DI[15:8];
                if (byte_en[2]) memory[AD[9:0]][23:16] <= DI[23:16];
                if (byte_en[3]) memory[AD[9:0]][31:24] <= DI[31:24];
                
                // pass-through functionality cannot map to BRAM
                // DO <= DI;
            end
        end
    end

endmodule