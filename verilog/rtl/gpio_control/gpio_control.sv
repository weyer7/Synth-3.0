// This is a module to give addresses to gpio configuration registers

// needs a wishbone wrapper
// needs to support alternate function for designs
// needs to support 8 pins per pad

module gpio_control #(
    parameter NUM_TEAMS = 12
)
(
    input logic clk,
    input logic nrst,
    input wire [38*(NUM_TEAMS+1)-1:0] designs_gpio_out_flat,  
    input wire [38*(NUM_TEAMS+1)-1:0] designs_gpio_oeb_flat,

    // 8 bits (1 byte) per pin select allows addressing up to 2^8 = 256 teams per pin.
    // Each 32-bit Wishbone register controls 4 pins.
    input logic [31:0] pin_0to3_sel,
    input logic [31:0] pin_4to7_sel,
    input logic [31:0] pin_8to11_sel,
    input logic [31:0] pin_12to15_sel,
    input logic [31:0] pin_16to19_sel,
    input logic [31:0] pin_20to23_sel,
    input logic [31:0] pin_24to27_sel,
    input logic [31:0] pin_28to31_sel,
    input logic [31:0] pin_32to35_sel,
    input logic [31:0] pin_36to37_sel, // Bits [15:0] used for pins 36 and 37

    // Muxxed output to the gpio pins
    output logic [37:0] muxxed_io_oeb,
    output logic [37:0] muxxed_io_out
);

logic [37:0] io_oeb [NUM_TEAMS:0]; 
logic [37:0] io_out [NUM_TEAMS:0];

// Unflatten the input bus from all team designs
always_comb begin
    for (int i = 0; i <= NUM_TEAMS; i++) begin
        io_out[i] = designs_gpio_out_flat[i*38 +: 38];
        io_oeb[i] = designs_gpio_oeb_flat[i*38 +: 38];
    end
end

// Multiplex GPIO outputs using 8-bit team selection fields
always_comb begin
    // pins 0-3
    for (int i = 0; i < 4; i++) begin
        muxxed_io_oeb[i + 0] = io_oeb[pin_0to3_sel[i*8 +: 8]][i + 0];
        muxxed_io_out[i + 0] = io_out[pin_0to3_sel[i*8 +: 8]][i + 0];
    end
    
    // pins 4-7
    for (int i = 0; i < 4; i++) begin
        muxxed_io_oeb[i + 4] = io_oeb[pin_4to7_sel[i*8 +: 8]][i + 4];
        muxxed_io_out[i + 4] = io_out[pin_4to7_sel[i*8 +: 8]][i + 4];
    end
    
    // pins 8-11
    for (int i = 0; i < 4; i++) begin
        muxxed_io_oeb[i + 8] = io_oeb[pin_8to11_sel[i*8 +: 8]][i + 8];
        muxxed_io_out[i + 8] = io_out[pin_8to11_sel[i*8 +: 8]][i + 8];
    end
    
    // pins 12-15
    for (int i = 0; i < 4; i++) begin
        muxxed_io_oeb[i + 12] = io_oeb[pin_12to15_sel[i*8 +: 8]][i + 12];
        muxxed_io_out[i + 12] = io_out[pin_12to15_sel[i*8 +: 8]][i + 12];
    end
    
    // pins 16-19
    for (int i = 0; i < 4; i++) begin
        muxxed_io_oeb[i + 16] = io_oeb[pin_16to19_sel[i*8 +: 8]][i + 16];
        muxxed_io_out[i + 16] = io_out[pin_16to19_sel[i*8 +: 8]][i + 16];
    end
    
    // pins 20-23
    for (int i = 0; i < 4; i++) begin
        muxxed_io_oeb[i + 20] = io_oeb[pin_20to23_sel[i*8 +: 8]][i + 20];
        muxxed_io_out[i + 20] = io_out[pin_20to23_sel[i*8 +: 8]][i + 20];
    end
    
    // pins 24-27
    for (int i = 0; i < 4; i++) begin
        muxxed_io_oeb[i + 24] = io_oeb[pin_24to27_sel[i*8 +: 8]][i + 24];
        muxxed_io_out[i + 24] = io_out[pin_24to27_sel[i*8 +: 8]][i + 24];
    end
    
    // pins 28-31
    for (int i = 0; i < 4; i++) begin
        muxxed_io_oeb[i + 28] = io_oeb[pin_28to31_sel[i*8 +: 8]][i + 28];
        muxxed_io_out[i + 28] = io_out[pin_28to31_sel[i*8 +: 8]][i + 28];
    end
    
    // pins 32-35
    for (int i = 0; i < 4; i++) begin
        muxxed_io_oeb[i + 32] = io_oeb[pin_32to35_sel[i*8 +: 8]][i + 32];
        muxxed_io_out[i + 32] = io_out[pin_32to35_sel[i*8 +: 8]][i + 32];
    end
    
    // pins 36-37
    for (int i = 0; i < 2; i++) begin
        muxxed_io_oeb[i + 36] = io_oeb[pin_36to37_sel[i*8 +: 8]][i + 36];
        muxxed_io_out[i + 36] = io_out[pin_36to37_sel[i*8 +: 8]][i + 36];
    end
end

endmodule