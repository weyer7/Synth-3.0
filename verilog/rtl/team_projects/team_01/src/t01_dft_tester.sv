`default_nettype none

module t01_dft_tester #(
    parameter logic [31:0] TARGET_BASE_ADDR = 32'h3001_0000,
    parameter logic [31:0] DFT_REG_OFFSET   = 32'h0000_0004,
    parameter logic [31:0] RAM_BASE_ADDR    = 32'h3300_0000,
    parameter integer      WORD_NUM         = 4096,

    // Number of valid peripherals on the bus.
    // Peripheral N has base address 32'h30NN_0000.
    parameter integer      NUM_PERIPHERALS  = 15,

    // Prevent the generic peripheral test from testing TARGET_BASE_ADDR
    // a second time.
    parameter logic SKIP_TARGET_PERIPHERAL = 1'b1,

    // Bit N = 1 disables testing peripheral N.
    // All peripherals are enabled by default.
    parameter logic [255:0] PERIPHERAL_DISABLE_MASK = {{(256 - NUM_PERIPHERALS){1'b1}}, NUM_PERIPHERALS'('b001000000110010)}
)(
    input  logic       CLK,
    input  logic       nRST,

    // Wishbone Manager Interface
    input  logic [31:0] DAT_I,
    input  logic        ACK_I,
    output logic [31:0] ADR_O,
    output logic [31:0] DAT_O,
    output logic [3:0]  SEL_O,
    output logic        WE_O,
    output logic        STB_O,
    output logic        CYC_O,

    // Test Control
    input  logic        start_test_i,
    // Maximum consecutive clock cycles to wait for a Wishbone response.
    // Keep stable during a test. Zero times out on the first busy wait cycle.
    input  logic [31:0] timeout_cycles,

    // Overall result
    output logic test_done_o,
    output logic test_pass_o,
    output logic test_fail_o,

    // Target DFT Register Test
    output logic reg_test_done_o,
    output logic reg_test_pass_o,
    output logic reg_test_fail_o,

    // Generic Peripheral DFT Register Test
    output logic peripheral_test_done_o,
    output logic peripheral_test_pass_o,
    output logic peripheral_test_fail_o,

    // Bit N = peripheral N was tested
    output logic [255:0] peripheral_tested_o,

    // Bit N = peripheral N failed
    output logic [255:0] peripheral_fail_bitmap_o,

    // Number of peripherals actually tested
    output logic [8:0] peripheral_count_o,

    // First peripheral that failed
    output logic [7:0] first_peripheral_fail_o,

    // RAM BIST Overall Result
    output logic ram_test_done_o,
    output logic ram_test_pass_o,
    output logic ram_test_fail_o,

    // RAM March-X Pass Results
    output logic ram_p1_done_o,
    output logic ram_p1_pass_o,
    output logic ram_p1_fail_o,

    output logic ram_p2_done_o,
    output logic ram_p2_pass_o,
    output logic ram_p2_fail_o,

    output logic ram_p3_done_o,
    output logic ram_p3_pass_o,
    output logic ram_p3_fail_o,

    output logic ram_p4_done_o,
    output logic ram_p4_pass_o,
    output logic ram_p4_fail_o,

    // Error Information
    // First error encountered during the complete test sequence
    output logic        first_error_valid_o,
    output logic [31:0] first_fail_addr_o,
    output logic [31:0] first_fail_expected_o,
    // 32'hFFFF_FFFF indicates a Wishbone timeout (no acknowledged response).
    output logic [31:0] first_fail_actual_o,

    // Progress / Debug
    // 0 = idle
    // 1 = target register
    // 2 = peripheral test
    // 3 = RAM test
    // 4 = done
    output logic [2:0] current_test_o,

    output logic [7:0]  current_peripheral_o,
    output logic [31:0] current_ram_word_o
);

    // Test Patterns
    localparam logic [31:0] PATTERN_A = 32'h5A5A_A5A5;
    localparam logic [31:0] PATTERN_B = 32'hA5A5_5A5A;

    // Test IDs
    localparam logic [2:0] TEST_IDLE       = 3'd0;
    localparam logic [2:0] TEST_REG        = 3'd1;
    localparam logic [2:0] TEST_PERIPHERAL = 3'd2;
    localparam logic [2:0] TEST_RAM        = 3'd3;
    localparam logic [2:0] TEST_DONE       = 3'd4;

    // Wishbone Manager Signals
    logic [31:0] mgr_data_i;
    logic [31:0] mgr_addr_i;
    logic [3:0]  mgr_mask_i;
    logic        mgr_wren_i;
    logic        mgr_ren_i;
    logic [31:0] mgr_data_o;
    logic        mgr_busy_o;

    // Timeout watchdog. The manager is locally reset after a timeout so
    // that it releases Wishbone CYC/STB even when ACK_I never arrives.
    logic [31:0] timeout_counter;
    logic        wb_wait_state;
    logic        timeout_expired;
    logic        wb_timeout_event;
    logic        wb_timeout_latched;
    logic        wb_mgr_nRST;

    t01_wb_manager wb_mgr_inst (
        .CLK(CLK),
        .nRST(wb_mgr_nRST),
        .DAT_I(DAT_I),
        .ACK_I(ACK_I),
        .data_i(mgr_data_i),
        .addr_i(mgr_addr_i),
        .mask_i(mgr_mask_i),
        .wren_i(mgr_wren_i),
        .ren_i(mgr_ren_i),
        .ADR_O(ADR_O),
        .DAT_O(DAT_O),
        .SEL_O(SEL_O),
        .WE_O(WE_O),
        .STB_O(STB_O),
        .CYC_O(CYC_O),
        .data_o(mgr_data_o),
        .busy_o(mgr_busy_o)
    );

    // FSM
    typedef enum logic [5:0] {
        ST_IDLE,
        // Target register
        ST_REG_WRITE_TRIG,
        ST_REG_WRITE_WAIT,
        ST_REG_READ_TRIG,
        ST_REG_READ_WAIT,
        ST_REG_VERIFY,
        // Generic peripheral test
        ST_PERIPH_CHECK,
        ST_PERIPH_WRITE_TRIG,
        ST_PERIPH_WRITE_WAIT,
        ST_PERIPH_READ_TRIG,
        ST_PERIPH_READ_WAIT,
        ST_PERIPH_VERIFY,
        ST_PERIPH_NEXT,
        // RAM Pass 1
        // Write A upwards
        ST_RAM_P1_WRITE_TRIG,
        ST_RAM_P1_WRITE_WAIT,
        // RAM Pass 2
        // Read A / Write B upwards
        ST_RAM_P2_READ_TRIG,
        ST_RAM_P2_READ_WAIT,
        ST_RAM_P2_WRITE_TRIG,
        ST_RAM_P2_WRITE_WAIT,
        // RAM Pass 3
        // Read B / Write A downwards
        ST_RAM_P3_READ_TRIG,
        ST_RAM_P3_READ_WAIT,
        ST_RAM_P3_WRITE_TRIG,
        ST_RAM_P3_WRITE_WAIT,
        // RAM Pass 4
        // Read A downwards
        ST_RAM_P4_READ_TRIG,
        ST_RAM_P4_READ_WAIT,
        // Done
        ST_DONE

    } state_t;

    state_t curr_state;
    state_t next_state;

    // Identify every state in which the FSM is waiting for a Wishbone
    // transaction to complete. The timeout counter is reset between requests.
    always_comb begin
        case (curr_state)
            ST_REG_WRITE_WAIT,
            ST_REG_READ_WAIT,
            ST_PERIPH_WRITE_WAIT,
            ST_PERIPH_READ_WAIT,
            ST_RAM_P1_WRITE_WAIT,
            ST_RAM_P2_READ_WAIT,
            ST_RAM_P2_WRITE_WAIT,
            ST_RAM_P3_READ_WAIT,
            ST_RAM_P3_WRITE_WAIT,
            ST_RAM_P4_READ_WAIT:
                wb_wait_state = 1'b1;
            default:
                wb_wait_state = 1'b0;
        endcase
    end

    assign timeout_expired = (timeout_cycles == 32'd0) ||
                             (timeout_counter >= (timeout_cycles - 32'd1));
    assign wb_timeout_event = wb_wait_state && mgr_busy_o && timeout_expired;
    assign wb_mgr_nRST = nRST && !wb_timeout_latched;

    // Count only consecutive cycles for which the manager remains busy.
    // Once a timeout occurs, the manager is held in reset until a new test
    // is started, ensuring that a missing ACK cannot leave the bus asserted.
    always_ff @(posedge CLK or negedge nRST) begin
        if (!nRST) begin
            timeout_counter   <= 32'd0;
            wb_timeout_latched <= 1'b0;
        end else begin
            if ((curr_state == ST_IDLE) && start_test_i) begin
                timeout_counter    <= 32'd0;
                wb_timeout_latched <= 1'b0;
            end else begin
                if (wb_wait_state && mgr_busy_o && !wb_timeout_event)
                    timeout_counter <= timeout_counter + 1'b1;
                else
                    timeout_counter <= 32'd0;

                if (wb_timeout_event)
                    wb_timeout_latched <= 1'b1;
            end
        end
    end

    // FSM / Datapath Registers
    logic [31:0] readback_reg;
    logic [31:0] next_readback_reg;
    logic [31:0] ram_word_cnt;
    logic [31:0] next_ram_word_cnt;
    logic [7:0] peripheral_cnt;
    logic [7:0] next_peripheral_cnt;

    // Independent Failure Flags
    logic reg_fail_flag;
    logic next_reg_fail_flag;
    logic peripheral_fail_flag;
    logic next_peripheral_fail_flag;
    logic ram_fail_flag;
    logic next_ram_fail_flag;

    // Peripheral Results
    logic [255:0] peripheral_tested;
    logic [255:0] next_peripheral_tested;
    logic [255:0] peripheral_fail_bitmap;
    logic [255:0] next_peripheral_fail_bitmap;
    logic [8:0] peripheral_test_count;
    logic [8:0] next_peripheral_test_count;
    logic [7:0] first_peripheral_fail;
    logic [7:0] next_first_peripheral_fail;

    // First Error Information
    logic        first_error_valid;
    logic        next_first_error_valid;
    logic [31:0] first_fail_addr;
    logic [31:0] next_first_fail_addr;
    logic [31:0] first_fail_expected;
    logic [31:0] next_first_fail_expected;
    logic [31:0] first_fail_actual;
    logic [31:0] next_first_fail_actual;

    // Individual Test Result Registers
    logic reg_test_done;
    logic reg_test_pass;
    logic reg_test_fail;
    logic next_reg_test_done;
    logic next_reg_test_pass;
    logic next_reg_test_fail;
    logic peripheral_test_done;
    logic peripheral_test_pass;
    logic peripheral_test_fail;
    logic next_peripheral_test_done;
    logic next_peripheral_test_pass;
    logic next_peripheral_test_fail;
    logic ram_test_done;
    logic ram_test_pass;
    logic ram_test_fail;
    logic next_ram_test_done;
    logic next_ram_test_pass;
    logic next_ram_test_fail;

    // RAM Pass Result Registers
    logic ram_p1_done;
    logic ram_p1_pass;
    logic ram_p1_fail;
    logic next_ram_p1_done;
    logic next_ram_p1_pass;
    logic next_ram_p1_fail;
    logic ram_p2_done;
    logic ram_p2_pass;
    logic ram_p2_fail;
    logic next_ram_p2_done;
    logic next_ram_p2_pass;
    logic next_ram_p2_fail;
    logic ram_p3_done;
    logic ram_p3_pass;
    logic ram_p3_fail;
    logic next_ram_p3_done;
    logic next_ram_p3_pass;
    logic next_ram_p3_fail;
    logic ram_p4_done;
    logic ram_p4_pass;
    logic ram_p4_fail;
    logic next_ram_p4_done;
    logic next_ram_p4_pass;
    logic next_ram_p4_fail;

    // Address Generation
    logic [31:0] current_peripheral_base;
    logic [31:0] current_ram_byte_addr;

    assign current_peripheral_base = 32'h3000_0000 + ({24'd0, peripheral_cnt} << 16);

    assign current_ram_byte_addr = RAM_BASE_ADDR + (ram_word_cnt << 2);

    // External Outputs
    assign reg_test_done_o = reg_test_done;
    assign reg_test_pass_o = reg_test_pass;
    assign reg_test_fail_o = reg_test_fail;
    assign peripheral_test_done_o = peripheral_test_done;
    assign peripheral_test_pass_o = peripheral_test_pass;
    assign peripheral_test_fail_o = peripheral_test_fail;
    assign peripheral_tested_o = peripheral_tested;
    assign peripheral_fail_bitmap_o = peripheral_fail_bitmap;
    assign peripheral_count_o = peripheral_test_count;
    assign first_peripheral_fail_o = first_peripheral_fail;
    assign ram_test_done_o = ram_test_done;
    assign ram_test_pass_o = ram_test_pass;
    assign ram_test_fail_o = ram_test_fail;
    assign ram_p1_done_o = ram_p1_done;
    assign ram_p1_pass_o = ram_p1_pass;
    assign ram_p1_fail_o = ram_p1_fail;
    assign ram_p2_done_o = ram_p2_done;
    assign ram_p2_pass_o = ram_p2_pass;
    assign ram_p2_fail_o = ram_p2_fail;
    assign ram_p3_done_o = ram_p3_done;
    assign ram_p3_pass_o = ram_p3_pass;
    assign ram_p3_fail_o = ram_p3_fail;
    assign ram_p4_done_o = ram_p4_done;
    assign ram_p4_pass_o = ram_p4_pass;
    assign ram_p4_fail_o = ram_p4_fail;
    assign first_error_valid_o = first_error_valid;
    assign first_fail_addr_o = first_fail_addr;
    assign first_fail_expected_o = first_fail_expected;
    assign first_fail_actual_o = first_fail_actual;
    assign current_peripheral_o = peripheral_cnt;
    assign current_ram_word_o = ram_word_cnt;

    // Current Test Decoder
    always_comb begin
        case (curr_state)
            ST_IDLE:
                current_test_o = TEST_IDLE;
            ST_REG_WRITE_TRIG,
            ST_REG_WRITE_WAIT,
            ST_REG_READ_TRIG,
            ST_REG_READ_WAIT,
            ST_REG_VERIFY:
                current_test_o = TEST_REG;
            ST_PERIPH_CHECK,
            ST_PERIPH_WRITE_TRIG,
            ST_PERIPH_WRITE_WAIT,
            ST_PERIPH_READ_TRIG,
            ST_PERIPH_READ_WAIT,
            ST_PERIPH_VERIFY,
            ST_PERIPH_NEXT:
                current_test_o = TEST_PERIPHERAL;
            ST_RAM_P1_WRITE_TRIG,
            ST_RAM_P1_WRITE_WAIT,
            ST_RAM_P2_READ_TRIG,
            ST_RAM_P2_READ_WAIT,
            ST_RAM_P2_WRITE_TRIG,
            ST_RAM_P2_WRITE_WAIT,
            ST_RAM_P3_READ_TRIG,
            ST_RAM_P3_READ_WAIT,
            ST_RAM_P3_WRITE_TRIG,
            ST_RAM_P3_WRITE_WAIT,
            ST_RAM_P4_READ_TRIG,
            ST_RAM_P4_READ_WAIT:
                current_test_o = TEST_RAM;
            ST_DONE:
                current_test_o = TEST_DONE;
            default:
                current_test_o = TEST_IDLE;
        endcase
    end

    // Sequential Registers
    always_ff @(posedge CLK or negedge nRST) begin
        if (!nRST) begin
            curr_state <= ST_IDLE;
            readback_reg <= '0;
            ram_word_cnt <= '0;
            peripheral_cnt <= '0;
            reg_fail_flag <= 1'b0;
            peripheral_fail_flag <= 1'b0;
            ram_fail_flag <= 1'b0;
            peripheral_tested <= '0;
            peripheral_fail_bitmap <= '0;
            peripheral_test_count <= '0;
            first_peripheral_fail <= '0;
            first_error_valid <= 1'b0;
            first_fail_addr <= '0;
            first_fail_expected <= '0;
            first_fail_actual <= '0;
            reg_test_done <= 1'b0;
            reg_test_pass <= 1'b0;
            reg_test_fail <= 1'b0;
            peripheral_test_done <= 1'b0;
            peripheral_test_pass <= 1'b0;
            peripheral_test_fail <= 1'b0;
            ram_test_done <= 1'b0;
            ram_test_pass <= 1'b0;
            ram_test_fail <= 1'b0;
            ram_p1_done <= 1'b0;
            ram_p1_pass <= 1'b0;
            ram_p1_fail <= 1'b0;
            ram_p2_done <= 1'b0;
            ram_p2_pass <= 1'b0;
            ram_p2_fail <= 1'b0;
            ram_p3_done <= 1'b0;
            ram_p3_pass <= 1'b0;
            ram_p3_fail <= 1'b0;
            ram_p4_done <= 1'b0;
            ram_p4_pass <= 1'b0;
            ram_p4_fail <= 1'b0;

        end else begin
            curr_state <= next_state;
            readback_reg <= next_readback_reg;
            ram_word_cnt <= next_ram_word_cnt;
            peripheral_cnt <= next_peripheral_cnt;
            reg_fail_flag <= next_reg_fail_flag;
            peripheral_fail_flag <= next_peripheral_fail_flag;
            ram_fail_flag <= next_ram_fail_flag;
            peripheral_tested <= next_peripheral_tested;
            peripheral_fail_bitmap <= next_peripheral_fail_bitmap;
            peripheral_test_count <= next_peripheral_test_count;
            first_peripheral_fail <= next_first_peripheral_fail;
            first_error_valid <= next_first_error_valid;
            first_fail_addr <= next_first_fail_addr;
            first_fail_expected <= next_first_fail_expected;
            first_fail_actual <= next_first_fail_actual;
            reg_test_done <= next_reg_test_done;
            reg_test_pass <= next_reg_test_pass;
            reg_test_fail <= next_reg_test_fail;
            peripheral_test_done <= next_peripheral_test_done;
            peripheral_test_pass <= next_peripheral_test_pass;
            peripheral_test_fail <= next_peripheral_test_fail;
            ram_test_done <= next_ram_test_done;
            ram_test_pass <= next_ram_test_pass;
            ram_test_fail <= next_ram_test_fail;
            ram_p1_done <= next_ram_p1_done;
            ram_p1_pass <= next_ram_p1_pass;
            ram_p1_fail <= next_ram_p1_fail;
            ram_p2_done <= next_ram_p2_done;
            ram_p2_pass <= next_ram_p2_pass;
            ram_p2_fail <= next_ram_p2_fail;
            ram_p3_done <= next_ram_p3_done;
            ram_p3_pass <= next_ram_p3_pass;
            ram_p3_fail <= next_ram_p3_fail;
            ram_p4_done <= next_ram_p4_done;
            ram_p4_pass <= next_ram_p4_pass;
            ram_p4_fail <= next_ram_p4_fail;

        end

    end

    // FSM Combinational Logic
    always_comb begin
        // defaults
        next_state = curr_state;
        next_readback_reg = readback_reg;
        next_ram_word_cnt = ram_word_cnt;
        next_peripheral_cnt = peripheral_cnt;
        next_reg_fail_flag = reg_fail_flag;
        next_peripheral_fail_flag = peripheral_fail_flag;
        next_ram_fail_flag = ram_fail_flag;
        next_peripheral_tested = peripheral_tested;
        next_peripheral_fail_bitmap = peripheral_fail_bitmap;
        next_peripheral_test_count = peripheral_test_count;
        next_first_peripheral_fail = first_peripheral_fail;
        next_first_error_valid = first_error_valid;
        next_first_fail_addr = first_fail_addr;
        next_first_fail_expected = first_fail_expected;
        next_first_fail_actual =first_fail_actual;
        next_reg_test_done = reg_test_done;
        next_reg_test_pass = reg_test_pass;
        next_reg_test_fail = reg_test_fail;
        next_peripheral_test_done = peripheral_test_done;
        next_peripheral_test_pass = peripheral_test_pass;
        next_peripheral_test_fail = peripheral_test_fail;
        next_ram_test_done = ram_test_done;
        next_ram_test_pass = ram_test_pass;
        next_ram_test_fail = ram_test_fail;
        next_ram_p1_done = ram_p1_done;
        next_ram_p1_pass = ram_p1_pass;
        next_ram_p1_fail = ram_p1_fail;
        next_ram_p2_done = ram_p2_done;
        next_ram_p2_pass = ram_p2_pass;
        next_ram_p2_fail = ram_p2_fail;
        next_ram_p3_done = ram_p3_done;
        next_ram_p3_pass = ram_p3_pass;
        next_ram_p3_fail = ram_p3_fail;
        next_ram_p4_done = ram_p4_done;
        next_ram_p4_pass = ram_p4_pass;
        next_ram_p4_fail = ram_p4_fail;
        mgr_data_i = '0;
        mgr_addr_i = '0;
        mgr_mask_i = 4'hF;
        mgr_wren_i = 1'b0;
        mgr_ren_i = 1'b0;

        case (curr_state)
            ST_IDLE: begin
                if (start_test_i) begin
                    // Clear failure state
                    next_reg_fail_flag = 1'b0;
                    next_peripheral_fail_flag = 1'b0;
                    next_ram_fail_flag = 1'b0;
                    // Clear peripheral information
                    next_peripheral_cnt = 8'd0;
                    next_peripheral_test_count = 9'd0;
                    next_peripheral_tested = '0;
                    next_peripheral_fail_bitmap = '0;
                    next_first_peripheral_fail = '0;
                    // Clear first error
                    next_first_error_valid = 1'b0;
                    next_first_fail_addr = '0;
                    next_first_fail_expected = '0;
                    next_first_fail_actual = '0;
                    // Clear all result states
                    next_reg_test_done = 1'b0;
                    next_reg_test_pass = 1'b0;
                    next_reg_test_fail = 1'b0;
                    next_peripheral_test_done = 1'b0;
                    next_peripheral_test_pass = 1'b0;
                    next_peripheral_test_fail = 1'b0;
                    next_ram_test_done = 1'b0;
                    next_ram_test_pass = 1'b0;
                    next_ram_test_fail = 1'b0;
                    next_ram_p1_done = 1'b0;
                    next_ram_p1_pass = 1'b0;
                    next_ram_p1_fail = 1'b0;
                    next_ram_p2_done = 1'b0;
                    next_ram_p2_pass = 1'b0;
                    next_ram_p2_fail = 1'b0;
                    next_ram_p3_done = 1'b0;
                    next_ram_p3_pass = 1'b0;
                    next_ram_p3_fail = 1'b0;
                    next_ram_p4_done = 1'b0;
                    next_ram_p4_pass = 1'b0;
                    next_ram_p4_fail = 1'b0;
                    next_ram_word_cnt = '0;
                    next_state = ST_REG_WRITE_TRIG;
                end
            end
            // TARGET REGISTER TEST
            ST_REG_WRITE_TRIG: begin
                mgr_addr_i = TARGET_BASE_ADDR + DFT_REG_OFFSET;
                mgr_data_i = PATTERN_A;
                mgr_wren_i = 1'b1;
                next_state = ST_REG_WRITE_WAIT;
            end
            ST_REG_WRITE_WAIT: begin
                if (!mgr_busy_o) begin
                    next_state = ST_REG_READ_TRIG;
                end
            end
            ST_REG_READ_TRIG: begin
                mgr_addr_i = TARGET_BASE_ADDR + DFT_REG_OFFSET;
                mgr_ren_i = 1'b1;
                next_state = ST_REG_READ_WAIT;
            end
            ST_REG_READ_WAIT: begin
                if (!mgr_busy_o) begin
                    next_readback_reg = mgr_data_o;
                    next_state = ST_REG_VERIFY;
                end
            end
            ST_REG_VERIFY: begin
                next_reg_test_done = 1'b1;
                if (readback_reg === PATTERN_A) begin
                    next_reg_test_pass = 1'b1;
                    next_reg_test_fail = 1'b0;
                end else begin
                    next_reg_test_pass = 1'b0;
                    next_reg_test_fail = 1'b1;
                    next_reg_fail_flag = 1'b1;
                    if (!first_error_valid) begin
                        next_first_error_valid = 1'b1;
                        next_first_fail_addr = TARGET_BASE_ADDR + DFT_REG_OFFSET;
                        next_first_fail_expected = PATTERN_A;
                        next_first_fail_actual = readback_reg;
                    end
                end
                next_peripheral_cnt = 8'd0;
                next_state = ST_PERIPH_CHECK;
            end
            // PERIPHERAL ENUMERATION
            ST_PERIPH_CHECK: begin
                // Finished all requested peripherals.
                if (peripheral_cnt >= NUM_PERIPHERALS) begin
                    next_peripheral_test_done = 1'b1;
                    if (peripheral_fail_flag) begin
                        next_peripheral_test_pass = 1'b0;
                        next_peripheral_test_fail = 1'b1;
                    end else begin
                        next_peripheral_test_pass = 1'b1;
                        next_peripheral_test_fail = 1'b0;
                    end
                    next_ram_word_cnt = '0;
                    next_state = ST_RAM_P1_WRITE_TRIG;
                end
                // Skip peripherals disabled by the parameter mask, and
                // optionally skip TARGET_BASE_ADDR to avoid testing it twice.
                else if (PERIPHERAL_DISABLE_MASK[peripheral_cnt] ||
                         (SKIP_TARGET_PERIPHERAL && (current_peripheral_base == TARGET_BASE_ADDR))) begin
                    next_peripheral_cnt = peripheral_cnt + 1'b1;
                    next_state = ST_PERIPH_CHECK;
                end
                else begin
                    next_peripheral_tested[peripheral_cnt] = 1'b1;
                    next_peripheral_test_count = peripheral_test_count + 1'b1;
                    next_state = ST_PERIPH_WRITE_TRIG;
                end
            end
            // PERIPHERAL WRITE
            ST_PERIPH_WRITE_TRIG: begin
                mgr_addr_i = current_peripheral_base + DFT_REG_OFFSET;
                // Give each peripheral a unique value.
                mgr_data_i = PATTERN_A ^ {24'd0, peripheral_cnt};
                mgr_wren_i = 1'b1;
                next_state = ST_PERIPH_WRITE_WAIT;
            end
            ST_PERIPH_WRITE_WAIT: begin
                if (!mgr_busy_o) begin
                    next_state = ST_PERIPH_READ_TRIG;
                end
            end
            // PERIPHERAL READ
            ST_PERIPH_READ_TRIG: begin
                mgr_addr_i = current_peripheral_base + DFT_REG_OFFSET;
                mgr_ren_i = 1'b1;
                next_state = ST_PERIPH_READ_WAIT;
            end
            ST_PERIPH_READ_WAIT: begin
                if (!mgr_busy_o) begin
                    next_readback_reg = mgr_data_o;
                    next_state = ST_PERIPH_VERIFY;
                end
            end
            // PERIPHERAL VERIFY
            ST_PERIPH_VERIFY: begin
                if (readback_reg !== (PATTERN_A ^ {24'd0, peripheral_cnt})) begin
                    next_peripheral_fail_flag = 1'b1;
                    next_peripheral_fail_bitmap[peripheral_cnt] = 1'b1;
                    next_peripheral_test_fail = 1'b1;
                    next_peripheral_test_pass = 1'b0;
                    if (!first_error_valid) begin
                        next_first_error_valid = 1'b1;
                        next_first_peripheral_fail = peripheral_cnt;
                        next_first_fail_addr = current_peripheral_base + DFT_REG_OFFSET;
                        next_first_fail_expected = PATTERN_A ^ {24'd0, peripheral_cnt};
                        next_first_fail_actual = readback_reg;
                    end
                end
                next_state = ST_PERIPH_NEXT;
            end
            // NEXT PERIPHERAL
            ST_PERIPH_NEXT: begin
                if (peripheral_cnt >= (NUM_PERIPHERALS - 1)) begin
                    next_peripheral_test_done = 1'b1;
                    if (peripheral_fail_flag) begin
                        next_peripheral_test_pass = 1'b0;
                        next_peripheral_test_fail = 1'b1;
                    end else begin
                        next_peripheral_test_pass = 1'b1;
                        next_peripheral_test_fail = 1'b0;
                    end
                    next_ram_word_cnt = '0;
                    next_state = ST_RAM_P1_WRITE_TRIG;
                end else begin
                    next_peripheral_cnt = peripheral_cnt + 1'b1;
                    next_state = ST_PERIPH_CHECK;
                end
            end
            // RAM PASS 1
            // Write A upwards
            ST_RAM_P1_WRITE_TRIG: begin
                mgr_addr_i = current_ram_byte_addr;
                mgr_data_i = PATTERN_A ^ ram_word_cnt;
                mgr_wren_i = 1'b1;
                next_state = ST_RAM_P1_WRITE_WAIT;
            end
            ST_RAM_P1_WRITE_WAIT: begin
                if (!mgr_busy_o) begin
                    if (ram_word_cnt == (WORD_NUM - 1)) begin
                        // Pass 1 completed successfully.
                        next_ram_p1_done = 1'b1;
                        next_ram_p1_pass = 1'b1;
                        next_ram_p1_fail = 1'b0;
                        next_ram_word_cnt = '0;
                        next_state = ST_RAM_P2_READ_TRIG;
                    end else begin
                        next_ram_word_cnt = ram_word_cnt + 1'b1;
                        next_state = ST_RAM_P1_WRITE_TRIG;
                    end
                end
            end
            // RAM PASS 2 READ
            // Read A upwards
            ST_RAM_P2_READ_TRIG: begin
                mgr_addr_i = current_ram_byte_addr;
                mgr_ren_i = 1'b1;
                next_state = ST_RAM_P2_READ_WAIT;
            end
            ST_RAM_P2_READ_WAIT: begin
                if (!mgr_busy_o) begin
                    if (mgr_data_o !== (PATTERN_A ^ ram_word_cnt)) begin
                        next_ram_p2_fail = 1'b1;
                        next_ram_fail_flag = 1'b1;
                        if (!first_error_valid) begin
                            next_first_error_valid = 1'b1;
                            next_first_fail_addr = current_ram_byte_addr;
                            next_first_fail_expected = PATTERN_A ^ ram_word_cnt;
                            next_first_fail_actual = mgr_data_o;
                        end
                    end
                    next_state = ST_RAM_P2_WRITE_TRIG;
                end
            end
            // RAM PASS 2 WRITE
            // Write B upwards
            ST_RAM_P2_WRITE_TRIG: begin
                mgr_addr_i = current_ram_byte_addr;
                mgr_data_i = PATTERN_B ^ ram_word_cnt;
                mgr_wren_i = 1'b1;
                next_state = ST_RAM_P2_WRITE_WAIT;
            end
            ST_RAM_P2_WRITE_WAIT: begin
                if (!mgr_busy_o) begin
                    if (ram_word_cnt === (WORD_NUM - 1)) begin
                        next_ram_p2_done = 1'b1;
                        if (next_ram_p2_fail) begin
                            next_ram_p2_pass = 1'b0;
                        end else begin
                            next_ram_p2_pass = 1'b1;
                        end
                        next_ram_word_cnt = WORD_NUM - 1;
                        next_state = ST_RAM_P3_READ_TRIG;
                    end else begin
                        next_ram_word_cnt = ram_word_cnt + 1'b1;
                        next_state = ST_RAM_P2_READ_TRIG;
                    end
                end
            end
            // RAM PASS 3 READ
            // Read B downwards
            ST_RAM_P3_READ_TRIG: begin
                mgr_addr_i = current_ram_byte_addr;
                mgr_ren_i = 1'b1;
                next_state = ST_RAM_P3_READ_WAIT;
            end
            ST_RAM_P3_READ_WAIT: begin
                if (!mgr_busy_o) begin
                    if (mgr_data_o !== (PATTERN_B ^ ram_word_cnt)) begin
                        next_ram_p3_fail = 1'b1;
                        next_ram_fail_flag = 1'b1;
                        if (!first_error_valid) begin
                            next_first_error_valid = 1'b1;
                            next_first_fail_addr = current_ram_byte_addr;
                            next_first_fail_expected = PATTERN_B ^ ram_word_cnt;
                            next_first_fail_actual = mgr_data_o;
                        end
                    end
                    next_state = ST_RAM_P3_WRITE_TRIG;
                end
            end
            // RAM PASS 3 WRITE
            // Write A downwards
            ST_RAM_P3_WRITE_TRIG: begin
                mgr_addr_i = current_ram_byte_addr;
                mgr_data_i = PATTERN_A ^ ram_word_cnt;
                mgr_wren_i = 1'b1;
                next_state = ST_RAM_P3_WRITE_WAIT;
            end
            ST_RAM_P3_WRITE_WAIT: begin
                if (!mgr_busy_o) begin
                    if (ram_word_cnt == 0) begin
                        next_ram_p3_done = 1'b1;
                        if (next_ram_p3_fail) begin
                            next_ram_p3_pass = 1'b0;
                        end else begin
                            next_ram_p3_pass = 1'b1;
                        end
                        next_ram_word_cnt = WORD_NUM - 1;
                        next_state = ST_RAM_P4_READ_TRIG;
                    end else begin
                        next_ram_word_cnt =
                            ram_word_cnt - 1'b1;
                        next_state =
                            ST_RAM_P3_READ_TRIG;
                    end
                end
            end
            // RAM PASS 4 READ
            // Read A downwards
            ST_RAM_P4_READ_TRIG: begin
                mgr_addr_i = current_ram_byte_addr;
                mgr_ren_i = 1'b1;
                next_state = ST_RAM_P4_READ_WAIT;
            end
            ST_RAM_P4_READ_WAIT: begin
                if (!mgr_busy_o) begin
                    // Record final comparison.
                    if (mgr_data_o !== (PATTERN_A ^ ram_word_cnt)) begin
                        next_ram_p4_fail = 1'b1;
                        next_ram_fail_flag = 1'b1;
                        if (!first_error_valid) begin
                            next_first_error_valid = 1'b1;
                            next_first_fail_addr = current_ram_byte_addr;
                            next_first_fail_expected = PATTERN_A ^ ram_word_cnt;
                            next_first_fail_actual = mgr_data_o;
                        end
                    end
                    if (ram_word_cnt == 0) begin
                        // Pass 4 complete
                        next_ram_p4_done = 1'b1;
                        if (next_ram_p4_fail) begin
                            next_ram_p4_pass = 1'b0;
                        end else begin
                            next_ram_p4_pass = 1'b1;
                        end
                        // Overall RAM result
                        // Include the comparison occurring right now.
                        next_ram_test_done = 1'b1;
                        if (next_ram_fail_flag || (mgr_data_o !== (PATTERN_A ^ ram_word_cnt))) begin
                            next_ram_test_pass = 1'b0;
                            next_ram_test_fail = 1'b1;
                        end else begin
                            next_ram_test_pass = 1'b1;
                            next_ram_test_fail = 1'b0;
                        end
                        next_state = ST_DONE;
                    end else begin
                        next_ram_word_cnt = ram_word_cnt - 1'b1;
                        next_state = ST_RAM_P4_READ_TRIG;
                    end
                end
            end
            // DONE
            ST_DONE: begin
                if (!start_test_i) begin
                    next_state = ST_IDLE;
                end
            end
            default: begin
                next_state =
                    ST_IDLE;
            end
        endcase

        // A timed-out Wishbone transaction aborts the sequence. Continuing
        // would be unsafe because the manager did not receive an ACK. The
        // manager is locally reset by wb_timeout_latched to release the bus.
        if (wb_timeout_event) begin
            next_state = ST_DONE;
            case (curr_state)
                // Target DFT register timeout.
                ST_REG_WRITE_WAIT,
                ST_REG_READ_WAIT: begin
                    next_reg_fail_flag = 1'b1;
                    next_reg_test_done = 1'b1;
                    next_reg_test_pass = 1'b0;
                    next_reg_test_fail = 1'b1;
                    if (!first_error_valid) begin
                        next_first_error_valid = 1'b1;
                        next_first_fail_addr = TARGET_BASE_ADDR + DFT_REG_OFFSET;
                        next_first_fail_expected = PATTERN_A;
                        next_first_fail_actual = 32'hFFFF_FFFF;
                    end
                end

                // Generic peripheral DFT register timeout.
                ST_PERIPH_WRITE_WAIT,
                ST_PERIPH_READ_WAIT: begin
                    next_peripheral_fail_flag = 1'b1;
                    next_peripheral_test_done = 1'b1;
                    next_peripheral_test_pass = 1'b0;
                    next_peripheral_test_fail = 1'b1;
                    next_peripheral_fail_bitmap[peripheral_cnt] = 1'b1;
                    if (!first_error_valid) begin
                        next_first_error_valid = 1'b1;
                        next_first_peripheral_fail = peripheral_cnt;
                        next_first_fail_addr = current_peripheral_base + DFT_REG_OFFSET;
                        next_first_fail_expected = PATTERN_A ^ {24'd0, peripheral_cnt};
                        next_first_fail_actual = 32'hFFFF_FFFF;
                    end
                end

                // RAM March-X timeout. 0xFFFF_FFFF in first_fail_actual_o
                // denotes that no acknowledged response was received.
                ST_RAM_P1_WRITE_WAIT: begin
                    next_ram_fail_flag = 1'b1;
                    next_ram_test_done = 1'b1;
                    next_ram_test_pass = 1'b0;
                    next_ram_test_fail = 1'b1;
                    next_ram_p1_done = 1'b1;
                    next_ram_p1_pass = 1'b0;
                    next_ram_p1_fail = 1'b1;
                    if (!first_error_valid) begin
                        next_first_error_valid = 1'b1;
                        next_first_fail_addr = current_ram_byte_addr;
                        next_first_fail_expected = PATTERN_A ^ ram_word_cnt;
                        next_first_fail_actual = 32'hFFFF_FFFF;
                    end
                end

                ST_RAM_P2_READ_WAIT: begin
                    next_ram_fail_flag = 1'b1;
                    next_ram_test_done = 1'b1;
                    next_ram_test_pass = 1'b0;
                    next_ram_test_fail = 1'b1;
                    next_ram_p2_done = 1'b1;
                    next_ram_p2_pass = 1'b0;
                    next_ram_p2_fail = 1'b1;
                    if (!first_error_valid) begin
                        next_first_error_valid = 1'b1;
                        next_first_fail_addr = current_ram_byte_addr;
                        next_first_fail_expected = PATTERN_A ^ ram_word_cnt;
                        next_first_fail_actual = 32'hFFFF_FFFF;
                    end
                end

                ST_RAM_P2_WRITE_WAIT: begin
                    next_ram_fail_flag = 1'b1;
                    next_ram_test_done = 1'b1;
                    next_ram_test_pass = 1'b0;
                    next_ram_test_fail = 1'b1;
                    next_ram_p2_done = 1'b1;
                    next_ram_p2_pass = 1'b0;
                    next_ram_p2_fail = 1'b1;
                    if (!first_error_valid) begin
                        next_first_error_valid = 1'b1;
                        next_first_fail_addr = current_ram_byte_addr;
                        next_first_fail_expected = PATTERN_B ^ ram_word_cnt;
                        next_first_fail_actual = 32'hFFFF_FFFF;
                    end
                end

                ST_RAM_P3_READ_WAIT: begin
                    next_ram_fail_flag = 1'b1;
                    next_ram_test_done = 1'b1;
                    next_ram_test_pass = 1'b0;
                    next_ram_test_fail = 1'b1;
                    next_ram_p3_done = 1'b1;
                    next_ram_p3_pass = 1'b0;
                    next_ram_p3_fail = 1'b1;
                    if (!first_error_valid) begin
                        next_first_error_valid = 1'b1;
                        next_first_fail_addr = current_ram_byte_addr;
                        next_first_fail_expected = PATTERN_B ^ ram_word_cnt;
                        next_first_fail_actual = 32'hFFFF_FFFF;
                    end
                end

                ST_RAM_P3_WRITE_WAIT: begin
                    next_ram_fail_flag = 1'b1;
                    next_ram_test_done = 1'b1;
                    next_ram_test_pass = 1'b0;
                    next_ram_test_fail = 1'b1;
                    next_ram_p3_done = 1'b1;
                    next_ram_p3_pass = 1'b0;
                    next_ram_p3_fail = 1'b1;
                    if (!first_error_valid) begin
                        next_first_error_valid = 1'b1;
                        next_first_fail_addr = current_ram_byte_addr;
                        next_first_fail_expected = PATTERN_A ^ ram_word_cnt;
                        next_first_fail_actual = 32'hFFFF_FFFF;
                    end
                end

                ST_RAM_P4_READ_WAIT: begin
                    next_ram_fail_flag = 1'b1;
                    next_ram_test_done = 1'b1;
                    next_ram_test_pass = 1'b0;
                    next_ram_test_fail = 1'b1;
                    next_ram_p4_done = 1'b1;
                    next_ram_p4_pass = 1'b0;
                    next_ram_p4_fail = 1'b1;
                    if (!first_error_valid) begin
                        next_first_error_valid = 1'b1;
                        next_first_fail_addr = current_ram_byte_addr;
                        next_first_fail_expected = PATTERN_A ^ ram_word_cnt;
                        next_first_fail_actual = 32'hFFFF_FFFF;
                    end
                end

                default: begin
                    // Defensive fallback; wb_timeout_event only occurs in
                    // one of the wait states listed above.
                end
            endcase
        end
    end
    // Overall Test Outputs
    // These are intentionally independent of one another.
    // A peripheral failure does NOT affect ram_test_pass_o.
    always_comb begin
        test_done_o = 1'b0;
        test_pass_o = 1'b0;
        test_fail_o = 1'b0;
        if (curr_state == ST_DONE) begin
            test_done_o = 1'b1;
            test_fail_o = reg_test_fail | peripheral_test_fail | ram_test_fail;
            test_pass_o = reg_test_pass & peripheral_test_pass & ram_test_pass;
        end
    end
endmodule

`default_nettype wire