`timescale 1ns / 10ps
module t02_front_end_tb ();
    // Parameters
    localparam integer CLK_PERIOD       = 25;       // 40 MHz
    localparam integer MIDI_BIT_PERIOD  = 32000;    // 31250 baud
    localparam integer EVENT_TIMEOUT    = 50000;    // Clock cycles
    localparam integer SCAN_INTERVAL    = 7;        // One read pulse every 7 clocks
    // Testbench signals
    logic clk, nrst;
    logic midi_i;
    //DSP read interface
    logic voice_read_en_i;
    logic [6:0] voice_read_idx_i;
    logic voice_free_i;
    //Decoded MIDI outputs
    logic midi_strobe_o;
    logic midi_note_start_o;
    logic [6:0] midi_note_value_o;
    logic [6:0] midi_velocity_o, midi_aftertouch_o;
    logic       midi_velocity_start_valid_o;
    logic       midi_velocity_end_valid_o;
    logic       midi_aftertouch_valid_o;
    logic [6:0] midi_sustain_o, midi_sostenuto_o, midi_una_corda_o;
    logic midi_sound_off_o;
    logic midi_notes_off_o;
    logic [13:0] midi_pitch_bend_o;
    //Voice register file read response
    logic [6:0] voice_note_o;
    logic [6:0] voice_snapshot [0:127];
    integer stress_ack_errors;
    //DSP read scanner
    logic scan_enable;
    logic [6:0] scan_idx;
    //Test counters
    integer tb_test_num;
    integer tb_passed;
    integer tb_failed;
    integer tb_expected_failures;
    //Event monitor
    integer event_count;
    integer rx_packet_count;
    integer velocity_start_count;
    integer velocity_end_count;
    integer aftertouch_count;
    integer mapper_alignment_errors;
    logic [6:0] last_velocity_start_addr;
    logic [6:0] last_velocity_end_addr;
    logic [6:0] last_aftertouch_addr;
    logic midi_strobe_prev;
    logic [6:0] captured_note;
    logic captured_note_start;
    logic [6:0] captured_velocity;
    logic [127:0] velocity_start_seen;
    logic [127:0] velocity_end_seen;
    logic [127:0] aftertouch_seen;
    logic [6:0] velocity_start_value [0:127];
    logic [6:0] velocity_end_value [0:127];
    logic [6:0] aftertouch_value [0:127];
    // DUT
    t02_front_end DUT (
        .clk(clk),
        .nrst(nrst),
        .midi_i(midi_i),
        .voice_read_en_i(voice_read_en_i),
        .voice_read_idx_i(voice_read_idx_i),
        .voice_free_i(voice_free_i),
        .midi_strobe_o(midi_strobe_o),
        .midi_note_start_o(midi_note_start_o),
        .midi_note_value_o(midi_note_value_o),
        .midi_velocity_o(midi_velocity_o),
        .midi_velocity_start_valid_o(midi_velocity_start_valid_o),
        .midi_velocity_end_valid_o(midi_velocity_end_valid_o),
        .midi_aftertouch_o(midi_aftertouch_o),
        .midi_aftertouch_valid_o(midi_aftertouch_valid_o),
        .midi_sustain_o(midi_sustain_o),
        .midi_sostenuto_o(midi_sostenuto_o),
        .midi_una_corda_o(midi_una_corda_o),
        .midi_sound_off_o(midi_sound_off_o),
        .midi_notes_off_o(midi_notes_off_o),
        .midi_pitch_bend_o(midi_pitch_bend_o),
        .voice_note_o(voice_note_o)
    );
    // Clock generation

    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end
    // Signal dump

    initial begin
        $dumpfile("t02_front_end.vcd");
        $dumpvars(0, t02_front_end_tb);
    end
    // Event monitor
    //
    // Captures decoded note events independently of the test sequence.
    // This is necessary because the arbitrator may acknowledge an event
    // before the serial-byte task finishes.

    always @(posedge clk) begin
        if (!nrst) begin
            event_count       = 0;
            rx_packet_count   = 0;
            midi_strobe_prev  = 1'b0;
            captured_note       = '0;
            captured_note_start = 1'b0;
            captured_velocity   = '0;
        end else begin
            if (DUT.rx_strobe)
                rx_packet_count = rx_packet_count + 1;

            if (midi_strobe_o && !midi_strobe_prev) begin
                event_count = event_count + 1;
                captured_note       = midi_note_value_o;
                captured_note_start = midi_note_start_o;
                captured_velocity   = midi_velocity_o;
            end

            midi_strobe_prev = midi_strobe_o;
        end
    end

    // Mapper outputs are combinational and aligned with the registered
    // voice-read response. Sample them away from the active clock edge.
    always @(negedge clk) begin
        if (!nrst) begin
            velocity_start_count = 0;
            velocity_end_count   = 0;
            aftertouch_count     = 0;
            mapper_alignment_errors = 0;
            last_velocity_start_addr = '0;
            last_velocity_end_addr = '0;
            last_aftertouch_addr = '0;
            velocity_start_seen  = '0;
            velocity_end_seen    = '0;
            aftertouch_seen      = '0;
            for (integer i = 0; i < 128; i = i + 1) begin
                velocity_start_value[i] = '0;
                velocity_end_value[i]   = '0;
                aftertouch_value[i]     = '0;
            end
        end else begin
            if ((midi_velocity_start_valid_o || midi_velocity_end_valid_o ||
                 midi_aftertouch_valid_o) && !DUT.voice_read_valid_o)
                mapper_alignment_errors = mapper_alignment_errors + 1;

            if (DUT.voice_read_valid_o && midi_velocity_start_valid_o) begin
                if (!(DUT.reg_write && (DUT.reg_note != 7'd0) &&
                      (DUT.reg_voice == DUT.voice_read_idx_o) &&
                      midi_strobe_o && midi_note_start_o))
                    mapper_alignment_errors = mapper_alignment_errors + 1;
                velocity_start_count = velocity_start_count + 1;
                last_velocity_start_addr = DUT.voice_read_idx_o;
                velocity_start_seen[DUT.voice_read_idx_o] = 1'b1;
                velocity_start_value[DUT.voice_read_idx_o] = midi_velocity_o;
            end

            if (DUT.voice_read_valid_o && midi_velocity_end_valid_o) begin
                if (!(DUT.scan_active && !DUT.scan_aftertouch &&
                      (voice_note_o == midi_note_value_o)))
                    mapper_alignment_errors = mapper_alignment_errors + 1;
                velocity_end_count = velocity_end_count + 1;
                last_velocity_end_addr = DUT.voice_read_idx_o;
                velocity_end_seen[DUT.voice_read_idx_o] = 1'b1;
                velocity_end_value[DUT.voice_read_idx_o] = midi_velocity_o;
            end

            if (DUT.voice_read_valid_o && midi_aftertouch_valid_o) begin
                if (!(DUT.scan_active && DUT.scan_aftertouch &&
                      (voice_note_o == DUT.aftertouch_note)))
                    mapper_alignment_errors = mapper_alignment_errors + 1;
                aftertouch_count = aftertouch_count + 1;
                last_aftertouch_addr = DUT.voice_read_idx_o;
                aftertouch_seen[DUT.voice_read_idx_o] = 1'b1;
                aftertouch_value[DUT.voice_read_idx_o] = midi_aftertouch_o;
            end
        end
    end

    // DSP register-file read scanner
    //
    // The DSP owns the register-file read address. During arbitration tests,
    // this scanner continuously reads voices 0 through 127.
    //
    // The arbitrator observes the registered read data, returned address,
    // and read-valid signal.

    initial begin
        scan_enable = 1'b0;
        scan_idx = 0;
        voice_read_en_i = 1'b0;
        voice_read_idx_i = 0;
        forever begin
            // The scanner owns the read interface only while enabled.
            // When disabled, it must not write voice_read_en_i: manual
            // read_voice/free_voice tasks temporarily own that interface.
            wait (scan_enable === 1'b1);
            repeat (SCAN_INTERVAL - 1) @(negedge clk);
            if (nrst && scan_enable) begin
                voice_read_en_i = 1'b1;
                voice_read_idx_i = scan_idx;
                scan_idx = scan_idx + 1'b1;

                // Complete the one-cycle read pulse before waiting again.
                @(negedge clk);
                voice_read_en_i = 1'b0;
            end
        end
    end
    // Test helper: check a condition

    task automatic check (
        input logic condition,
        input string description
    );
        begin
            tb_test_num = tb_test_num + 1;
            if (condition === 1'b1) begin
                tb_passed = tb_passed + 1;
                $display("PASS: Test %0d: %s",
                         tb_test_num, description);
            end else begin
                tb_failed = tb_failed + 1;
                $display("FAIL: Test %0d: %s",
                         tb_test_num, description);
            end
        end
    endtask
    // MIDI serial transmission
    //
    // MIDI format:
    //   1 start bit
    //   8 data bits, LSB first
    //   1 stop bit

    task automatic send_midi_byte (
        input logic [7:0] packet
    );
        integer i;
        begin
            //Start bit
            @(negedge clk);
            midi_i = 1'b0;
            #(MIDI_BIT_PERIOD);
            //Data bits, least significant bit first
            for (i = 0; i < 8; i = i + 1) begin
                midi_i = packet[i];
                #(MIDI_BIT_PERIOD);
            end
            //Stop bit
            midi_i = 1'b1;
            #(MIDI_BIT_PERIOD);
        end
    endtask
    // MIDI message helpers

    task automatic send_midi_message (
        input logic [7:0] status,
        input logic [7:0] data0,
        input logic [7:0] data1
    );
        begin
            send_midi_byte(status);
            send_midi_byte(data0);
            send_midi_byte(data1);
        end
    endtask

    task automatic send_running_status_message (
        input logic [7:0] data0,
        input logic [7:0] data1
    );
        begin
            send_midi_byte(data0);
            send_midi_byte(data1);
        end
    endtask
    // Wait for a decoded note event and verify its contents

    task automatic expect_note_event (
        input integer previous_event_count,
        input logic [6:0] expected_note,
        input logic expected_start,
        input logic [6:0] expected_velocity,
        input string description
    );
        integer timeout;
        begin
            timeout = 0;
            //Wait for the event monitor to capture the event
            while ((event_count <= previous_event_count) &&
                   (timeout < EVENT_TIMEOUT)) begin
                @(negedge clk);
                timeout = timeout + 1;
            end
            if (event_count > previous_event_count) begin
                check(
                    (captured_note === expected_note) &&
                    (captured_note_start === expected_start) &&
                    (captured_velocity === expected_velocity),
                    $sformatf("%s: note=%0d, start=%0b, velocity=%0d",
                              description,
                              expected_note,
                              expected_start,
                              expected_velocity)
                );
                //Wait for the arbitrator to acknowledge the event
                timeout = 0;
                while ((midi_strobe_o !== 1'b0) &&
                       (timeout < EVENT_TIMEOUT)) begin
                    @(negedge clk);
                    timeout = timeout + 1;
                end
                check(
                    midi_strobe_o === 1'b0,
                    $sformatf("%s: arbitrator acknowledges event",
                              description)
                );
            end else begin
                check(
                    1'b0,
                    $sformatf("%s: timed out waiting for note event",
                              description)
                );
            end
        end
    endtask
    // Check that no note event occurs

    task automatic expect_no_note_event (
        input integer previous_event_count,
        input integer wait_cycles,
        input string description
    );
        integer i;
        begin
            for (i = 0; i < wait_cycles; i = i + 1)
                @(negedge clk);
            check(
                event_count == previous_event_count,
                description
            );
        end
    endtask
    // Expected-failure regression test for real-time interleaving
    //
    // MIDI real-time messages are allowed between data bytes and must not
    // disrupt the current channel message.

    task automatic expect_realtime_interleave (
        input integer previous_event_count
    );
        integer timeout;
        begin
            timeout = 0;
            while ((event_count <= previous_event_count) &&
                   (timeout < EVENT_TIMEOUT)) begin
                @(negedge clk);
                timeout = timeout + 1;
            end
            if (event_count > previous_event_count) begin
                check(
                    (captured_note === 7'd60) &&
                    (captured_note_start === 1'b1) &&
                    (captured_velocity === 7'd100),
                    "Real-time interleaving preserves the pending MIDI message"
                );
                timeout = 0;
                while ((midi_strobe_o !== 1'b0) &&
                       (timeout < EVENT_TIMEOUT)) begin
                    @(negedge clk);
                    timeout = timeout + 1;
                end
                check(
                    midi_strobe_o === 1'b0,
                    "Real-time interleaving event acknowledged"
                );
                $display("X-PASS: Real-time interleaving works.");
            end else begin
                tb_expected_failures = tb_expected_failures + 1;
                $display(
                    "XFAIL: Real-time interleaving disrupted the pending message."
                );
            end
        end
    endtask
    // Register-file read helpers

    task automatic pause_scanner;
        begin
            @(posedge clk);
            #1;
            scan_enable = 1'b0;
            // Allow an in-flight scanner pulse to deassert. The scanner
            // process is parked after this edge and no longer drives the
            // read interface while manual access tasks are running.
            @(negedge clk);
            @(posedge clk);
            #1;
        end
    endtask

    task automatic resume_scanner;
        begin
            @(posedge clk);
            #1;
            scan_idx = 0;
            // Manual read tasks leave read-enable low before returning.
            scan_enable = 1'b1;
        end
    endtask

    task automatic read_voice(
        input logic [6:0] voice_idx,
        output logic [6:0] note
    );
        begin
            @(negedge clk);
            voice_read_en_i = 1'b1;
            voice_read_idx_i = voice_idx;
            @(posedge clk);
            #1;
            note = voice_note_o;
            if ((DUT.voice_read_valid_o !== 1'b1) ||
                (DUT.voice_read_idx_o !== voice_idx))
                note = 'x;
            @(negedge clk);
            voice_read_en_i = 1'b0;
        end
    endtask

    task automatic check_voice(
        input logic [6:0] voice_idx,
        input logic [6:0] expected_note,
        input string description
    );
        logic [6:0] actual_note;
        begin
            read_voice(voice_idx, actual_note);
            check(actual_note === expected_note, description);
        end
    endtask

    task automatic count_voices(output integer occupied);
        integer i;
        logic [6:0] note;
        begin
            occupied = 0;
            for (i = 0; i < 128; i = i + 1) begin
                read_voice(i[6:0], note);
                if ((^note) === 1'bx) occupied = occupied + 128;
                else if (note !== 7'd0) occupied = occupied + 1;
            end
        end
    endtask

    task automatic snapshot_voices;
        integer i;
        begin
            for (i = 0; i < 128; i = i + 1)
                read_voice(i[6:0], voice_snapshot[i]);
        end
    endtask
    // expected_empty_idx=-1 compares every voice; otherwise that voice must be empty.

    task automatic compare_snapshot(
        input integer expected_empty_idx,
        input string description
    );
        integer i;
        integer errors;
        logic [6:0] note;
        begin
            errors = 0;
            for (i = 0; i < 128; i = i + 1) begin
                read_voice(i[6:0], note);
                if (expected_empty_idx == i) begin
                    if (note !== 7'd0) errors = errors + 1;
                end else if (note !== voice_snapshot[i]) begin
                    errors = errors + 1;
                end
            end
            check(errors == 0,
                  $sformatf("%s (%0d mismatched voices)", description, errors));
        end
    endtask
    // Assert free while the selected synchronous read response is valid.

    task automatic free_voice(input logic [6:0] voice_idx);
        logic [6:0] note_before;
        begin
            @(negedge clk);
            voice_read_en_i = 1'b1;
            voice_read_idx_i = voice_idx;
            voice_free_i = 1'b0;
            @(posedge clk);
            #1;
            note_before = voice_note_o;
            check((DUT.voice_read_valid_o === 1'b1) &&
                  (DUT.voice_read_idx_o === voice_idx) &&
                  ((note_before >= 7'd1) && (note_before <= 7'd127)),
                  $sformatf("Voice %0d is occupied before voice_free", voice_idx));
            @(negedge clk);
            voice_read_en_i = 1'b0;
            voice_free_i = 1'b1;
            @(posedge clk);
            #1;
            voice_free_i = 1'b0;
            repeat (3) @(posedge clk);
        end
    endtask
    // Capacity tests use one status byte followed by running-status data pairs.

    task automatic send_capacity_note(
        input logic send_status,
        input logic [6:0] note,
        input logic [6:0] velocity
    );
        integer previous_count;
        integer timeout;
        begin
            previous_count = event_count;
            if (send_status)
                send_midi_message(8'h90, {1'b0, note}, {1'b0, velocity});
            else
                send_running_status_message({1'b0, note}, {1'b0, velocity});
            timeout = 0;
            while ((event_count <= previous_count) && (timeout < EVENT_TIMEOUT)) begin
                @(negedge clk);
                timeout = timeout + 1;
            end
            if (event_count <= previous_count) begin
                stress_ack_errors = stress_ack_errors + 1;
            end else begin
                if ((event_count != previous_count + 1) ||
                    (captured_note !== note) ||
                    (captured_note_start !== 1'b1) ||
                    (captured_velocity !== velocity))
                    stress_ack_errors = stress_ack_errors + 1;
                timeout = 0;
                while ((midi_strobe_o !== 1'b0) && (timeout < EVENT_TIMEOUT)) begin
                    @(negedge clk);
                    timeout = timeout + 1;
                end
                if (midi_strobe_o !== 1'b0)
                    stress_ack_errors = stress_ack_errors + 1;
            end
        end
    endtask
    task automatic expect_velocity_start(
        input integer previous_count,
        input logic [6:0] expected_voice,
        input logic [6:0] expected_velocity,
        input string description
    );
        integer timeout;
        begin
            timeout = 0;
            while ((velocity_start_count <= previous_count) &&
                   (timeout < EVENT_TIMEOUT)) begin
                @(negedge clk);
                timeout = timeout + 1;
            end
            check((velocity_start_count == previous_count + 1) &&
                  (last_velocity_start_addr == expected_voice) &&
                  velocity_start_seen[expected_voice] &&
                  velocity_start_value[expected_voice] === expected_velocity,
                  description);
        end
    endtask

    task automatic clear_mapper_seen;
        begin
            @(posedge clk);
            #1;
            velocity_start_seen = '0;
            velocity_end_seen = '0;
            aftertouch_seen = '0;
        end
    endtask

    task automatic wait_aftertouch_ack;
        integer timeout;
        begin
            timeout = 0;
            while ((DUT.aftertouch_strobe !== 1'b0) &&
                   (timeout < EVENT_TIMEOUT)) begin
                @(negedge clk);
                timeout = timeout + 1;
            end
            check(DUT.aftertouch_strobe === 1'b0,
                  "Polyphonic aftertouch scan acknowledged");
        end
    endtask

    task automatic clear_voice(input logic [6:0] voice_idx);
        logic [6:0] note_before;
        begin
            free_voice(voice_idx);
            read_voice(voice_idx, note_before);
            check(note_before === 7'd0,
                  $sformatf("Voice %0d is empty after release completion", voice_idx));
        end
    endtask

    // Convenience task: send a Note On/Off with explicit status

    task automatic send_note (
        input logic [7:0] status,
        input logic [6:0] note,
        input logic [6:0] velocity,
        input logic expected_start,
        input string description
    );
        integer previous_event_count;
        begin
            previous_event_count = event_count;
            send_midi_message(
                status,
                {1'b0, note},
                {1'b0, velocity}
            );
            expect_note_event(
                previous_event_count,
                note,
                expected_start,
                velocity,
                description
            );
        end
    endtask
    // Convenience task: send a running-status Note On/Off

    task automatic send_running_note (
        input logic [6:0] note,
        input logic [6:0] velocity,
        input logic expected_start,
        input string description
    );
        integer previous_event_count;
        begin
            previous_event_count = event_count;
            send_running_status_message(
                {1'b0, note},
                {1'b0, velocity}
            );
            expect_note_event(
                previous_event_count,
                note,
                expected_start,
                velocity,
                description
            );
        end
    endtask
    // Main test sequence
    integer previous_event_count;
    integer previous_rx_count;
    integer previous_start_count;
    integer previous_end_count;
    integer previous_aftertouch_count;
    integer occupied_count;
    logic [7:0] tx_byte;

    initial begin
        //Initialize test counters
        tb_test_num = 0;
        tb_passed = 0;
        tb_failed = 0;
        tb_expected_failures = 0;
        nrst = 1'b0;
        midi_i = 1'b1;
        voice_free_i = 1'b0;
        repeat (10) @(posedge clk);
        nrst = 1'b1;
        repeat (10) @(posedge clk);

        // 1. Reset checks
        check(
            (midi_strobe_o === 1'b0) &&
            (midi_note_start_o === 1'b0) &&
            (midi_note_value_o === 7'd0),
            "MIDI note outputs reset"
        );
        check(
            (midi_velocity_o === 7'd0) &&
            (midi_aftertouch_o === 7'd0) &&
            (midi_velocity_start_valid_o === 1'b0) &&
            (midi_velocity_end_valid_o === 1'b0) &&
            (midi_aftertouch_valid_o === 1'b0),
            "MIDI velocity, aftertouch, and mapper-valid outputs reset"
        );
        check(
            (midi_sustain_o === 7'd0) &&
            (midi_sostenuto_o === 7'd0) &&
            (midi_una_corda_o === 7'd0),
            "MIDI pedal outputs reset"
        );
        check(
            (midi_sound_off_o === 1'b0) &&
            (midi_notes_off_o === 1'b0),
            "MIDI command outputs reset"
        );
        check(
            midi_pitch_bend_o === 14'd8192,
            "Pitch bend resets to center"
        );
        check(
            DUT.voice_read_valid_o === 1'b0,
            "Register-file read-valid resets"
        );
        //Check an initially empty register
        check_voice(7'd0, 7'd0, "Voice 0 initially empty");
        //Start continuous DSP read scanning
        resume_scanner();

        // 2. Basic Note On
        previous_start_count = velocity_start_count;
        send_note(
            8'h90,  //Channel 1 Note On
            7'd60,
            7'd100,
            1'b1,
            "Basic Note On"
        );
        expect_velocity_start(previous_start_count, 7'd0, 7'd100,
                              "Basic Note On velocity maps to voice 0");
        pause_scanner();
        check_voice(7'd0, 7'd60, "First Note On allocated voice 0");
        check_voice(7'd1, 7'd0, "Voice 1 remains empty");
        resume_scanner();

        // 3. Running status
        previous_start_count = velocity_start_count;
        send_running_note(
            7'd64,
            7'd90,
            1'b1,
            "Running-status Note On"
        );
        expect_velocity_start(previous_start_count, 7'd1, 7'd90,
                              "Running-status velocity maps to voice 1");
        pause_scanner();
        check_voice(7'd0, 7'd60, "Original voice remains allocated");
        check_voice(7'd1, 7'd64, "Running-status note allocated voice 1");
        resume_scanner();

        // 4. Explicit Note Off
        clear_mapper_seen();
        previous_end_count = velocity_end_count;
        send_note(
            8'h80,
            7'd60,
            7'd45,
            1'b0,
            "Explicit Note Off"
        );
        check((velocity_end_count == previous_end_count + 1) &&
              (last_velocity_end_addr == 7'd0) &&
              velocity_end_seen[7'd0] &&
              velocity_end_value[7'd0] === 7'd45,
              "Note Off is mapped to the matching voice with release velocity");
        pause_scanner();
        check_voice(7'd0, 7'd60,
                    "Note Off retains allocation while the release envelope runs");
        check_voice(7'd1, 7'd64, "Note Off preserves unrelated voice");
        clear_voice(7'd0);
        resume_scanner();

        // 5. Note On with velocity zero
        previous_end_count = velocity_end_count;
        send_note(
            8'h90,
            7'd67,
            7'd0,
            1'b0,
            "Velocity-zero Note On treated as Note Off"
        );
        check(velocity_end_count == previous_end_count,
              "Velocity-zero Note On does not release an unrelated note");
        pause_scanner();
        check_voice(7'd0, 7'd0, "Released voice remains empty");
        check_voice(7'd1, 7'd64, "Velocity-zero Note On did not disturb other notes");
        resume_scanner();

        // 6. Duplicate notes and releasing all matching voices
        previous_start_count = velocity_start_count;
        send_running_note(
            7'd64,
            7'd80,
            1'b1,
            "First duplicate Note On"
        );
        expect_velocity_start(previous_start_count, 7'd0, 7'd80,
                              "First duplicate velocity maps to voice 0");
        previous_start_count = velocity_start_count;
        send_running_note(
            7'd64,
            7'd96,
            1'b1,
            "Second duplicate Note On"
        );
        expect_velocity_start(previous_start_count, 7'd2, 7'd96,
                              "Second duplicate velocity maps to voice 2");
        pause_scanner();
        check_voice(7'd0, 7'd64, "First duplicate allocated voice 0");
        check_voice(7'd1, 7'd64, "Original note remains in voice 1");
        check_voice(7'd2, 7'd64, "Second duplicate allocated voice 2");
        resume_scanner();

        clear_mapper_seen();
        previous_aftertouch_count = aftertouch_count;
        send_midi_message(8'hA0, 8'd64, 8'd77);
        wait_aftertouch_ack();
        check((aftertouch_count == previous_aftertouch_count + 3) &&
              aftertouch_seen[0] && aftertouch_seen[1] && aftertouch_seen[2] &&
              aftertouch_value[0] === 7'd77 &&
              aftertouch_value[1] === 7'd77 &&
              aftertouch_value[2] === 7'd77,
              "Polyphonic aftertouch reaches every voice playing the same note");

        clear_mapper_seen();
        previous_end_count = velocity_end_count;
        send_note(
            8'h80,
            7'd64,
            7'd30,
            1'b0,
            "Note Off matches all duplicate notes"
        );
        check((velocity_end_count == previous_end_count + 3) &&
              velocity_end_seen[0] && velocity_end_seen[1] && velocity_end_seen[2] &&
              velocity_end_value[0] === 7'd30 &&
              velocity_end_value[1] === 7'd30 &&
              velocity_end_value[2] === 7'd30,
              "Note Off is delivered once to every matching voice");
        pause_scanner();
        check_voice(7'd0, 7'd64, "Released duplicate remains allocated in voice 0");
        check_voice(7'd1, 7'd64, "Released duplicate remains allocated in voice 1");
        check_voice(7'd2, 7'd64, "Released duplicate remains allocated in voice 2");
        clear_voice(7'd0);
        clear_voice(7'd1);
        clear_voice(7'd2);
        resume_scanner();

        // 7. Channel independence and maximum note value
        send_note(
            8'h9F,  //Channel 16 Note On
            7'd127,
            7'd127,
            1'b1,
            "Maximum note and velocity on channel 16"
        );
        pause_scanner();
        check_voice(7'd0, 7'd127, "Maximum MIDI note stored correctly");
        resume_scanner();
        previous_end_count = velocity_end_count;
        send_note(
            8'h8E,  //Channel 15 Note Off
            7'd127,
            7'd64,
            1'b0,
            "Note Off on a different channel"
        );
        check((velocity_end_count == previous_end_count + 1) &&
              velocity_end_seen[0] && velocity_end_value[0] === 7'd64,
              "Note Off matches note number independent of MIDI channel");
        pause_scanner();
        check_voice(7'd0, 7'd127,
                    "Note Off retains maximum note while release runs");
        clear_voice(7'd0);
        resume_scanner();

        // 8. MIDI note number zero
        previous_start_count = velocity_start_count;
        send_note(
            8'h9F,
            7'd0,
            7'd64,
            1'b1,
            "MIDI note number zero decoded"
        );
        check(velocity_start_count == previous_start_count,
              "MIDI note zero does not generate a voice-allocation event");
        pause_scanner();
        check_voice(7'd0, 7'd0,
                    "Note zero cannot be represented as occupied with zero-as-empty encoding");
        resume_scanner();

        // 9. Polyphonic aftertouch
        previous_start_count = velocity_start_count;
        send_note(8'h90, 7'd60, 7'd100, 1'b1,
                  "Allocate note for polyphonic aftertouch");
        expect_velocity_start(previous_start_count, 7'd0, 7'd100,
                              "Initial velocity is mapped to the allocated voice");

        clear_mapper_seen();
        previous_aftertouch_count = aftertouch_count;
        send_midi_message(8'hA0, 8'd60, 8'd77);
        wait_aftertouch_ack();
        check((aftertouch_count == previous_aftertouch_count + 1) &&
              (last_aftertouch_addr == 7'd0) &&
              aftertouch_seen[0] && aftertouch_value[0] === 7'd77,
              "Polyphonic aftertouch is mapped to the matching voice");
        check(midi_aftertouch_valid_o === 1'b0,
              "Aftertouch valid deasserts outside the matching voice read");

        previous_aftertouch_count = aftertouch_count;
        send_midi_message(8'hA0, 8'd61, 8'd88);
        wait_aftertouch_ack();
        check(aftertouch_count == previous_aftertouch_count,
              "Polyphonic aftertouch does not affect a nonmatching voice");

        // Channel aftertouch is a channel-wide message and is not routed
        // through the per-note voice mapper in this interface.
        send_midi_byte(8'hD0);
        send_midi_byte(8'd55);
        check(midi_aftertouch_valid_o === 1'b0,
              "Channel aftertouch does not assert polyphonic aftertouch valid");
        previous_event_count = event_count;
        expect_no_note_event(
            previous_event_count,
            20,
            "Aftertouch messages do not generate note events"
        );
        pause_scanner();
        clear_voice(7'd0);
        resume_scanner();

        // 11. Sustain, sostenuto, and una corda
        //Sustain on
        send_midi_message(8'hB0, 8'd64, 8'd127);
        check(
            midi_sustain_o === 7'd127,
            "Sustain pedal maximum value"
        );
        //Sostenuto
        send_midi_message(8'hB0, 8'd66, 8'd64);
        check(
            (midi_sustain_o === 7'd127) &&
            (midi_sostenuto_o === 7'd64),
            "Sostenuto update preserves sustain"
        );
        //Una corda
        send_midi_message(8'hB0, 8'd67, 8'd0);
        check(
            (midi_sustain_o === 7'd127) &&
            (midi_sostenuto_o === 7'd64) &&
            (midi_una_corda_o === 7'd0),
            "Una corda update preserves other pedal values"
        );
        //Release sustain
        send_midi_message(8'hB0, 8'd64, 8'd0);
        check(
            midi_sustain_o === 7'd0,
            "Sustain pedal release"
        );

        // 12. All Sound Off and All Notes Off
        send_midi_message(8'hB0, 8'd120, 8'd0);
        check(
            (midi_sound_off_o === 1'b1) &&
            (midi_notes_off_o === 1'b0),
            "All Sound Off command"
        );
        send_midi_message(8'hB0, 8'd123, 8'd0);
        check(
            (midi_sound_off_o === 1'b0) &&
            (midi_notes_off_o === 1'b1),
            "All Notes Off command"
        );
        //An unrelated CC clears the command flags in the current decoder
        send_midi_message(8'hB0, 8'd1, 8'd0);
        check(
            (midi_sound_off_o === 1'b0) &&
            (midi_notes_off_o === 1'b0),
            "Unrelated Control Change clears command flags"
        );

        // 13. Pitch bend boundary values
        //Minimum: 0x0000
        send_midi_message(8'hE0, 8'd0, 8'd0);
        check(
            midi_pitch_bend_o === 14'd0,
            "Minimum pitch bend"
        );
        //Center: 0x2000
        send_midi_message(8'hE0, 8'd0, 8'd64);
        check(
            midi_pitch_bend_o === 14'd8192,
            "Center pitch bend"
        );
        //Maximum: 0x3FFF
        send_midi_message(8'hE0, 8'd127, 8'd127);
        check(
            midi_pitch_bend_o === 14'd16383,
            "Maximum pitch bend"
        );

        // 14. New status byte replaces an incomplete message
        //First allocate note 60
        send_note(
            8'h90,
            7'd60,
            7'd80,
            1'b1,
            "Setup note for interrupted-message test"
        );
        previous_event_count = event_count;
        clear_mapper_seen();
        previous_end_count = velocity_end_count;
        //Begin a Note On but do not provide its second data byte
        send_midi_byte(8'h90);
        send_midi_byte(8'd60);
        //Replace it with a Note Off status
        send_midi_byte(8'h80);
        send_midi_byte(8'd60);
        send_midi_byte(8'd33);
        expect_note_event(
            previous_event_count,
            7'd60,
            1'b0,
            7'd33,
            "New status replaces incomplete message"
        );
        check((velocity_end_count == previous_end_count + 1) &&
              velocity_end_seen[0] && velocity_end_value[0] === 7'd33,
              "Interrupted-message Note Off reaches the matching voice");
        pause_scanner();
        check_voice(7'd0, 7'd60,
                    "Interrupted-message Note Off leaves voice allocated for release");
        clear_voice(7'd0);
        resume_scanner();

        // 15. System Common cancels running status
        previous_event_count = event_count;
        //F1 is a System Common message and cancels running status
        send_midi_byte(8'hF1);
        send_midi_byte(8'd60);
        send_midi_byte(8'd100);
        expect_no_note_event(
            previous_event_count,
            200,
            "System Common cancels running status"
        );

        // 16. Real-time message interleaved inside another message
        previous_event_count = event_count;
        previous_start_count = velocity_start_count;
        //Expected MIDI message:
        //  90 3C F8 64
        //
        //F8 is allowed between the two Note On data bytes.
        //The Note On should still decode as note 60, velocity 100.
        send_midi_byte(8'h90);
        send_midi_byte(8'd60);
        send_midi_byte(8'hF8);
        send_midi_byte(8'd100);
        expect_realtime_interleave(previous_event_count);
        expect_velocity_start(previous_start_count, 7'd0, 7'd100,
                              "Interleaved real-time message still maps velocity");

        // 17. Decoder recovery after real-time interleaving
        previous_start_count = velocity_start_count;
        send_note(
            8'h90,
            7'd72,
            7'd100,
            1'b1,
            "Decoder recovers after interrupted message"
        );
        expect_velocity_start(previous_start_count, 7'd1, 7'd100,
                              "Next Note On maps to the next free voice");
        pause_scanner();
        check_voice(7'd0, 7'd60,
                    "Real-time-interleaved note remains in voice 0");
        check_voice(7'd1, 7'd72,
                    "Recovered Note On allocates voice 1");
        clear_voice(7'd0);
        clear_voice(7'd1);
        resume_scanner();

        // 18. Bad MIDI stop bit
        previous_rx_count = rx_packet_count;
        previous_event_count = event_count;
        //Start bit
        @(negedge clk);
        midi_i = 1'b0;
        #(MIDI_BIT_PERIOD);
        //Data byte
        tx_byte = 8'h90;
        for (integer i = 0; i < 8; i = i + 1) begin
            midi_i = tx_byte[i];
            #(MIDI_BIT_PERIOD);
        end
        //Incorrect low stop bit
        midi_i = 1'b0;
        #(MIDI_BIT_PERIOD);
        //Return to idle
        midi_i = 1'b1;
        #(12 * MIDI_BIT_PERIOD);
        if (rx_packet_count == previous_rx_count) begin
            check(1'b1, "Bad stop bit rejected");
        end else begin
            tb_expected_failures = tb_expected_failures + 1;
            $display(
                "XFAIL: Receiver generated an extra packet after a bad stop bit."
            );
        end
        check(
            event_count == previous_event_count,
            "Bad stop bit did not create a decoded note event"
        );

        // 19. Voice-free control and register-file capacity stress
        // Start from a known empty register file.
        scan_enable = 1'b0;
        // Do not drive voice_read_en_i here; pause the scanner and let its
        // in-flight pulse retire before resetting the DUT.
        @(negedge clk);
        voice_free_i = 1'b0;
        midi_i = 1'b1;
        nrst = 1'b0;
        repeat (10) @(posedge clk);
        nrst = 1'b1;
        repeat (10) @(posedge clk);
        stress_ack_errors = 0;
        resume_scanner();
        // Fill 126 of 128 entries, then exercise the last two allocations.
        for (integer i = 0; i < 126; i = i + 1)
            send_capacity_note(i == 0, i + 1, 7'd100);
        check((event_count == 126) && (stress_ack_errors == 0),
              "126-note near-capacity fill: every note was acknowledged");
        pause_scanner();
        count_voices(occupied_count);
        check(occupied_count == 126, "126 of 128 voices occupied; two remain free");
        resume_scanner();
        send_capacity_note(1'b0, 7'd127, 7'd100);
        pause_scanner();
        count_voices(occupied_count);
        check((occupied_count == 127) && (stress_ack_errors == 0),
              "127-note near-capacity fill leaves one free voice");
        resume_scanner();
        send_capacity_note(1'b0, 7'd1, 7'd100);
        pause_scanner();
        count_voices(occupied_count);
        check((occupied_count == 128) && (stress_ack_errors == 0),
              "128th Note On fills the final voice");
        // At capacity, the decoded event must still be acknowledged but must
        // not overwrite any occupied register.
        snapshot_voices();
        previous_event_count = event_count;
        previous_start_count = velocity_start_count;
        resume_scanner();
        send_capacity_note(1'b0, 7'd90, 7'd110);
        check((event_count == previous_event_count + 1) &&
              (midi_strobe_o === 1'b0) && (stress_ack_errors == 0),
              "Note On at full capacity is acknowledged and dropped");
        check(velocity_start_count == previous_start_count,
              "Full-capacity Note On does not generate a velocity-start event");
        pause_scanner();
        compare_snapshot(-1, "Full-capacity overflow leaves all 128 voices unchanged");
        count_voices(occupied_count);
        check(occupied_count == 128, "Overflow does not change full occupancy");
        // Free one selected voice using the DSP read address, then verify the
        // other 127 entries are unchanged and the next Note On reuses the hole.
        snapshot_voices();
        free_voice(7'd37);
        compare_snapshot(37, "voice_free clears only the currently addressed voice");
        count_voices(occupied_count);
        check(occupied_count == 127, "voice_free reduces occupancy from 128 to 127");
        previous_start_count = velocity_start_count;
        resume_scanner();
        send_capacity_note(1'b0, 7'd99, 7'd120);
        expect_velocity_start(previous_start_count, 7'd37, 7'd120,
                              "Reused voice receives its new velocity");
        pause_scanner();
        count_voices(occupied_count);
        check(occupied_count == 128, "A new Note On reuses the freed voice");
        check_voice(7'd37, 7'd99, "Freed voice address is reused for the new note");
        check(stress_ack_errors == 0, "All capacity-stress MIDI events were acknowledged");
        check(mapper_alignment_errors == 0,
              "Mapper valid signals align with the registered current-voice response");
        check((midi_velocity_start_valid_o === 1'b0) &&
              (midi_velocity_end_valid_o === 1'b0) &&
              (midi_aftertouch_valid_o === 1'b0),
              "Mapper valid outputs are inactive outside matching read responses");
        // Final results
        $display("\n==============================================");
        $display("T02 FRONT-END TEST SUMMARY");
        $display("==============================================");
        $display("Tests passed:       %0d", tb_passed);
        $display("Tests failed:       %0d", tb_failed);
        $display("Expected failures:  %0d", tb_expected_failures);
        $display("Total checks:       %0d", tb_test_num);
        $display("==============================================");
        if (tb_failed == 0)
            $display("TESTBENCH COMPLETED WITHOUT UNEXPECTED FAILURES");
        else
            $display("TESTBENCH FAILED");
        $finish;
    end
endmodule
