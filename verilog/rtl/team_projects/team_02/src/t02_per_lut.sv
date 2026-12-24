module t02_per_lut (
    input logic clk, n_rst,
    input logic [6:0] note_i,
    output logic [18:0] rollover_o
);

logic [18:0] rollover_d;

always_ff @(posedge clk, negedge n_rst) begin
    if (!n_rst) begin
        rollover_o <= '0;
    end else begin
        rollover_o <= rollover_d;
    end
end

always_comb begin
    rollover_d = '0;
    case (note_i)
        7'd0: rollover_d = 19'd305781; // 8.1758 Hz
        7'd1: rollover_d = 19'd288618; // 8.6620 Hz
        7'd2: rollover_d = 19'd272419; // 9.1770 Hz
        7'd3: rollover_d = 19'd257130; // 9.7227 Hz
        7'd4: rollover_d = 19'd242698; // 10.3009 Hz
        7'd5: rollover_d = 19'd229077; // 10.9134 Hz
        7'd6: rollover_d = 19'd216219; // 11.5623 Hz
        7'd7: rollover_d = 19'd204084; // 12.2499 Hz
        7'd8: rollover_d = 19'd192630; // 12.9783 Hz
        7'd9: rollover_d = 19'd181818; // 13.7500 Hz
        7'd10: rollover_d = 19'd171614; // 14.5676 Hz
        7'd11: rollover_d = 19'd161982; // 15.4339 Hz
        7'd12: rollover_d = 19'd152890; // 16.3516 Hz
        7'd13: rollover_d = 19'd144309; // 17.3239 Hz
        7'd14: rollover_d = 19'd136210; // 18.3540 Hz
        7'd15: rollover_d = 19'd128565; // 19.4454 Hz
        7'd16: rollover_d = 19'd121349; // 20.6017 Hz
        7'd17: rollover_d = 19'd114538; // 21.8268 Hz
        7'd18: rollover_d = 19'd108110; // 23.1247 Hz
        7'd19: rollover_d = 19'd102042; // 24.4997 Hz
        7'd20: rollover_d = 19'd96315; // 25.9565 Hz
        7'd21: rollover_d = 19'd90909; // 27.5000 Hz
        7'd22: rollover_d = 19'd85807; // 29.1352 Hz
        7'd23: rollover_d = 19'd80991; // 30.8677 Hz
        7'd24: rollover_d = 19'd76445; // 32.7032 Hz
        7'd25: rollover_d = 19'd72155; // 34.6478 Hz
        7'd26: rollover_d = 19'd68105; // 36.7081 Hz
        7'd27: rollover_d = 19'd64282; // 38.8909 Hz
        7'd28: rollover_d = 19'd60675; // 41.2034 Hz
        7'd29: rollover_d = 19'd57269; // 43.6535 Hz
        7'd30: rollover_d = 19'd54055; // 46.2493 Hz
        7'd31: rollover_d = 19'd51021; // 48.9994 Hz
        7'd32: rollover_d = 19'd48157; // 51.9131 Hz
        7'd33: rollover_d = 19'd45455; // 55.0000 Hz
        7'd34: rollover_d = 19'd42903; // 58.2705 Hz
        7'd35: rollover_d = 19'd40495; // 61.7354 Hz
        7'd36: rollover_d = 19'd38223; // 65.4064 Hz
        7'd37: rollover_d = 19'd36077; // 69.2957 Hz
        7'd38: rollover_d = 19'd34052; // 73.4162 Hz
        7'd39: rollover_d = 19'd32141; // 77.7817 Hz
        7'd40: rollover_d = 19'd30337; // 82.4069 Hz
        7'd41: rollover_d = 19'd28635; // 87.3071 Hz
        7'd42: rollover_d = 19'd27027; // 92.4986 Hz
        7'd43: rollover_d = 19'd25511; // 97.9989 Hz
        7'd44: rollover_d = 19'd24079; // 103.8262 Hz
        7'd45: rollover_d = 19'd22727; // 110.0000 Hz
        7'd46: rollover_d = 19'd21452; // 116.5409 Hz
        7'd47: rollover_d = 19'd20248; // 123.4708 Hz
        7'd48: rollover_d = 19'd19111; // 130.8128 Hz
        7'd49: rollover_d = 19'd18039; // 138.5913 Hz
        7'd50: rollover_d = 19'd17026; // 146.8324 Hz
        7'd51: rollover_d = 19'd16071; // 155.5635 Hz
        7'd52: rollover_d = 19'd15169; // 164.8138 Hz
        7'd53: rollover_d = 19'd14317; // 174.6141 Hz
        7'd54: rollover_d = 19'd13514; // 184.9972 Hz
        7'd55: rollover_d = 19'd12755; // 195.9977 Hz
        7'd56: rollover_d = 19'd12039; // 207.6523 Hz
        7'd57: rollover_d = 19'd11364; // 220.0000 Hz
        7'd58: rollover_d = 19'd10726; // 233.0819 Hz
        7'd59: rollover_d = 19'd10124; // 246.9417 Hz
        7'd60: rollover_d = 19'd9556; // 261.6256 Hz
        7'd61: rollover_d = 19'd9019; // 277.1826 Hz
        7'd62: rollover_d = 19'd8513; // 293.6648 Hz
        7'd63: rollover_d = 19'd8035; // 311.1270 Hz
        7'd64: rollover_d = 19'd7584; // 329.6276 Hz
        7'd65: rollover_d = 19'd7159; // 349.2282 Hz
        7'd66: rollover_d = 19'd6757; // 369.9944 Hz
        7'd67: rollover_d = 19'd6378; // 391.9954 Hz
        7'd68: rollover_d = 19'd6020; // 415.3047 Hz
        7'd69: rollover_d = 19'd5682; // 440.0000 Hz
        7'd70: rollover_d = 19'd5363; // 466.1638 Hz
        7'd71: rollover_d = 19'd5062; // 493.8833 Hz
        7'd72: rollover_d = 19'd4778; // 523.2511 Hz
        7'd73: rollover_d = 19'd4510; // 554.3653 Hz
        7'd74: rollover_d = 19'd4257; // 587.3295 Hz
        7'd75: rollover_d = 19'd4018; // 622.2540 Hz
        7'd76: rollover_d = 19'd3792; // 659.2551 Hz
        7'd77: rollover_d = 19'd3579; // 698.4565 Hz
        7'd78: rollover_d = 19'd3378; // 739.9888 Hz
        7'd79: rollover_d = 19'd3189; // 783.9909 Hz
        7'd80: rollover_d = 19'd3010; // 830.6094 Hz
        7'd81: rollover_d = 19'd2841; // 880.0000 Hz
        7'd82: rollover_d = 19'd2681; // 932.3275 Hz
        7'd83: rollover_d = 19'd2531; // 987.7666 Hz
        7'd84: rollover_d = 19'd2389; // 1046.5023 Hz
        7'd85: rollover_d = 19'd2255; // 1108.7305 Hz
        7'd86: rollover_d = 19'd2128; // 1174.6591 Hz
        7'd87: rollover_d = 19'd2009; // 1244.5079 Hz
        7'd88: rollover_d = 19'd1896; // 1318.5102 Hz
        7'd89: rollover_d = 19'd1790; // 1396.9129 Hz
        7'd90: rollover_d = 19'd1689; // 1479.9777 Hz
        7'd91: rollover_d = 19'd1594; // 1567.9817 Hz
        7'd92: rollover_d = 19'd1505; // 1661.2188 Hz
        7'd93: rollover_d = 19'd1420; // 1760.0000 Hz
        7'd94: rollover_d = 19'd1341; // 1864.6550 Hz
        7'd95: rollover_d = 19'd1265; // 1975.5332 Hz
        7'd96: rollover_d = 19'd1194; // 2093.0045 Hz
        7'd97: rollover_d = 19'd1127; // 2217.4610 Hz
        7'd98: rollover_d = 19'd1064; // 2349.3181 Hz
        7'd99: rollover_d = 19'd1004; // 2489.0159 Hz
        7'd100: rollover_d = 19'd948; // 2637.0205 Hz
        7'd101: rollover_d = 19'd895; // 2793.8259 Hz
        7'd102: rollover_d = 19'd845; // 2959.9554 Hz
        7'd103: rollover_d = 19'd797; // 3135.9635 Hz
        7'd104: rollover_d = 19'd752; // 3322.4376 Hz
        7'd105: rollover_d = 19'd710; // 3520.0000 Hz
        7'd106: rollover_d = 19'd670; // 3729.3101 Hz
        7'd107: rollover_d = 19'd633; // 3951.0664 Hz
        7'd108: rollover_d = 19'd597; // 4186.0090 Hz
        7'd109: rollover_d = 19'd564; // 4434.9221 Hz
        7'd110: rollover_d = 19'd532; // 4698.6363 Hz
        7'd111: rollover_d = 19'd502; // 4978.0317 Hz
        7'd112: rollover_d = 19'd474; // 5274.0409 Hz
        7'd113: rollover_d = 19'd447; // 5587.6517 Hz
        7'd114: rollover_d = 19'd422; // 5919.9108 Hz
        7'd115: rollover_d = 19'd399; // 6271.9270 Hz
        7'd116: rollover_d = 19'd376; // 6644.8752 Hz
        7'd117: rollover_d = 19'd355; // 7040.0000 Hz
        7'd118: rollover_d = 19'd335; // 7458.6202 Hz
        7'd119: rollover_d = 19'd316; // 7902.1328 Hz
        7'd120: rollover_d = 19'd299; // 8372.0181 Hz
        7'd121: rollover_d = 19'd282; // 8869.8442 Hz
        7'd122: rollover_d = 19'd266; // 9397.2726 Hz
        7'd123: rollover_d = 19'd251; // 9956.0635 Hz
        7'd124: rollover_d = 19'd237; // 10548.0818 Hz
        7'd125: rollover_d = 19'd224; // 11175.3034 Hz
        7'd126: rollover_d = 19'd211; // 11839.8215 Hz
        7'd127: rollover_d = 19'd199; // 12543.8540 Hz
    endcase
end
endmodule