module t02_wb_manager(
    //clock and reset of course
    input logic nRST, CLK,
    
    //input from wishbone interconnect
    input logic [31:0] DAT_I,
    input logic        ACK_I,

    //input from user design
    input logic [31:0] data_i,
    input logic [31:0] addr_i,
    input logic [3:0]  mask_i,
    input logic        wren_i,
    input logic        ren_i,

    //output to wishbone interconnect
    output logic [31:0] ADR_O,
    output logic [31:0] DAT_O,
    output logic [3:0]  SEL_O,
    output logic        WE_O,
    output logic        STB_O,
    output logic        CYC_O,

    //output to user design
    output logic [31:0] data_o,
    output logic        busy_o
);

typedef enum logic[1:0] {
    IDLE_WB,
    WRITE_WB,
    READ_WB
 } state;


state curr_state;
state next_state;

logic [31:0] next_ADR_O;
logic [31:0] next_DAT_O;
logic [3:0]  next_SEL_O;
logic        next_WE_O;
logic        next_STB_O;
logic        next_CYC_O;

logic [31:0] next_data_o;
logic        next_busy_o;


always_ff @(posedge CLK, negedge nRST) begin : All_ffs
    if(~nRST) begin
        //state machine
        curr_state <= IDLE_WB;

        //registers for user project outputs
        data_o <= '0;
        busy_o    <= '0;

        //signals going to interconnect
        ADR_O     <= '0;
        DAT_O     <= '0;
        SEL_O     <= '0;
        WE_O      <= '0;
        STB_O     <= '0;
        CYC_O     <= '0;
    end
    else begin
        curr_state <= next_state;

        data_o  <= next_data_o;
        busy_o     <= next_busy_o;

        ADR_O      <= next_ADR_O;
        DAT_O      <= next_DAT_O;
        SEL_O      <= next_SEL_O;
        WE_O       <= next_WE_O;
        STB_O      <= next_STB_O;
        CYC_O      <= next_CYC_O;
    end
end


always_comb begin
    next_state = curr_state;

    next_ADR_O  = ADR_O;
    next_DAT_O  = DAT_O;
    next_SEL_O  = SEL_O;
    next_WE_O   = WE_O;
    next_STB_O  = STB_O;
    next_CYC_O  = CYC_O;
    next_busy_o = busy_o;    
    
    case(curr_state)
        IDLE_WB: begin
            if(wren_i && !ren_i) begin
                next_ADR_O  = addr_i;
                next_DAT_O  = data_i;
                next_SEL_O  = mask_i;
                next_WE_O   = 1'b1;
                next_STB_O  = 1'b1;
                next_CYC_O  = 1'b1;
                next_busy_o = 1'b1;
                next_state  = WRITE_WB;
            end
            if(!wren_i && ren_i) begin
                next_ADR_O  = addr_i;
                next_DAT_O  = '0;
                next_SEL_O  = mask_i;
                next_WE_O   = '0;
                next_STB_O  = 1'b1;
                next_CYC_O  = 1'b1;
                next_busy_o = 1'b1;
                next_state  = READ_WB;
            end
        end     
        WRITE_WB, READ_WB: begin
            if(ACK_I) begin
                next_state = IDLE_WB;

                next_ADR_O  = '0;
                next_DAT_O  = '0;
                next_SEL_O  = '0;
                next_WE_O   = '0;
                next_STB_O  = '0;
                next_CYC_O  = '0;
                next_busy_o = '0;
            end
        end
        default: next_state = curr_state;
    endcase
end



logic prev_busy_o;
logic busy_o_edge;

always_ff @(posedge CLK, negedge nRST) begin : busy_o_edge_detector
    if(!nRST) begin
        prev_busy_o <= '0;
    end
    else begin
        prev_busy_o <= busy_o;
    end
end

//detects the falling edge of busy_o to indicate the end of a transaction
assign busy_o_edge = (!busy_o && prev_busy_o);

//this always comb is for the logic to latch the data input on a read transaction
always_comb begin
    next_data_o = 32'hBAD1BAD1;

    if((curr_state == READ_WB) && ACK_I) begin
        next_data_o = DAT_I;
    end
    else if(busy_o_edge) begin
        next_data_o = data_o;
    end
end
endmodule