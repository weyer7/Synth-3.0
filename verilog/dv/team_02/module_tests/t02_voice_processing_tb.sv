`timescale 1ns / 10ps
module t02_voice_processing_tb ();
    //request-to-ACK delay; 2 gives the 3-cycle access time (minimum 2)
    parameter integer ACK_LATENCY = 2;
    localparam integer BIT_NS = 32000;

    logic clk = 0, nrst = 0, midi_i = 1;
    logic [31:0] DAT_I, ADR_O, DAT_O;
    logic ACK_I, WE_O, STB_O, CYC_O;
    logic [3:0] SEL_O;
    logic voice_valid_o, at_valid;
    logic [6:0] voice_idx_o, at_value, una_corda;
    logic [18:0] max_cnt, curr_cnt;
    logic [8:0] curr_vol;

    always #12.5 clk = ~clk;

    //------------------------------------------------ front end (stimulus only)
    //turns serial MIDI into the signals voice_processing consumes
    logic [6:0] voice_note, voice_read_idx, note_value, velocity;
    logic voice_read_en, voice_free, start_valid, end_valid;
    logic [6:0] fe_at_value, sustain, sostenuto, fe_una_corda;
    logic fe_at_valid, sound_off, notes_off;
    logic [13:0] pitch_bend;

    t02_front_end u_front_end (
        .clk(clk), .nrst(nrst), .midi_i(midi_i),
        .voice_read_en_i(voice_read_en),
        .voice_read_idx_i(voice_read_idx),
        .voice_free_i(voice_free),
        .midi_strobe_o(), .midi_note_start_o(),
        .midi_note_value_o(note_value),
        .midi_velocity_o(velocity),
        .midi_velocity_start_valid_o(start_valid),
        .midi_velocity_end_valid_o(end_valid),
        .midi_aftertouch_o(fe_at_value),
        .midi_aftertouch_valid_o(fe_at_valid),
        .midi_sustain_o(sustain),
        .midi_sostenuto_o(sostenuto),
        .midi_una_corda_o(fe_una_corda),
        .midi_sound_off_o(sound_off),
        .midi_notes_off_o(notes_off),
        .midi_pitch_bend_o(pitch_bend),
        .voice_note_o(voice_note)
    );

    //------------------------------------------------ device under test
    t02_voice_processing DUT (
        .clk(clk), .nrst(nrst),
        .voice_note_i(voice_note),
        .voice_read_en_o(voice_read_en),
        .voice_read_idx_o(voice_read_idx),
        .voice_free_o(voice_free),
        .midi_note_value_i(note_value),
        .midi_velocity_i(velocity),
        .midi_velocity_start_valid_i(start_valid),
        .midi_velocity_end_valid_i(end_valid),
        .midi_aftertouch_i(fe_at_value),
        .midi_aftertouch_valid_i(fe_at_valid),
        .midi_sustain_i(sustain),
        .midi_sostenuto_i(sostenuto),
        .midi_una_corda_i(fe_una_corda),
        .midi_sound_off_i(sound_off),
        .midi_notes_off_i(notes_off),
        .midi_pitch_bend_i(pitch_bend),
        .DAT_I(DAT_I), .ACK_I(ACK_I), .ADR_O(ADR_O), .DAT_O(DAT_O),
        .SEL_O(SEL_O), .WE_O(WE_O), .STB_O(STB_O), .CYC_O(CYC_O),
        .voice_valid_o(voice_valid_o), .voice_idx_o(voice_idx_o),
        .voice_max_cnt_o(max_cnt), .voice_curr_cnt_o(curr_cnt),
        .voice_curr_vol(curr_vol),
        .midi_aftertouch_o(at_value), .midi_aftertouch_valid_o(at_valid),
        .midi_una_corda_o(una_corda)
    );
    //speed up the envelope: one tick every 4 samples
    defparam DUT.u_tick_gen.ENVELOPE_ROLLOVER_VAL = 16'd4;

    //------------------------------------------------ wishbone SRAM model
    logic [31:0] mem [0:127];
    integer wait_cnt = 0;
    initial for (int i = 0; i < 128; i++) mem[i] = $random; //garbage at power-up

    always @(posedge clk or negedge nrst) begin
        if (!nrst) begin
            ACK_I <= 0; DAT_I <= 0; wait_cnt <= 0;
        end else if (ACK_I) begin
            ACK_I <= 0;
        end else if (STB_O && CYC_O) begin
            if (wait_cnt == ACK_LATENCY - 2) begin
                ACK_I <= 1; wait_cnt <= 0;
                if (WE_O) mem[ADR_O[8:2]] <= DAT_O;
                else DAT_I <= mem[ADR_O[8:2]];
            end else wait_cnt <= wait_cnt + 1;
        end
    end

    //------------------------------------------------ monitor / scoreboard
    integer fails = 0, samples = 0, expect_idx = 0;
    integer cyc = 0, tick_cyc = 0, worst = 0;
    integer at_hits = 0, at_voice = -1;
    integer read_idx = 0, free_count = 0, frees_before;
    integer inc_lo = 62, inc_hi = 63;
    logic phase_check = 1;
    integer vol [0:127], cnt [0:127], per [0:127];

    task automatic fail(input string why);
        fails++;
        if (fails < 30) $display("FAIL @%0t: %s", $time, why);
    endtask

    initial for (int i = 0; i < 128; i++) begin vol[i] = 0; cnt[i] = 0; per[i] = 0; end

    always @(negedge clk) if (nrst) begin
        cyc++;
        if (DUT.samp_tick) begin
            if (DUT.u_voice_control.op_q != 0) fail("sweep overran the sample period");
            tick_cyc = cyc;
        end
        if (voice_read_en) begin
            if (voice_read_idx != read_idx) fail("register file read order");
            read_idx = (read_idx + 1) % 128;
        end
        if (voice_free) free_count++;
        if (voice_valid_o) begin
            int i, delta;
            i = voice_idx_o;
            if (i != expect_idx) fail($sformatf("voice order: got %0d want %0d", i, expect_idx));
            expect_idx = (i + 1) % 128;
            if (phase_check && max_cnt != 0 && per[i] == max_cnt && curr_cnt != 0) begin
                delta = (int'(curr_cnt) - cnt[i] + int'(max_cnt)) % int'(max_cnt);
                if (delta < inc_lo || delta > inc_hi)
                    fail($sformatf("voice %0d phase step %0d", i, delta));
            end
            if (max_cnt != 0 && curr_cnt >= max_cnt) fail("count past period");
            vol[i] = curr_vol; cnt[i] = curr_cnt; per[i] = max_cnt;
            if (at_valid) begin at_hits++; at_voice = i; end
            if (i == 127) begin
                samples++;
                if (cyc - tick_cyc > worst) worst = cyc - tick_cyc;
            end
        end
    end

    //------------------------------------------------ stimulus helpers
    task automatic send_byte(input logic [7:0] b);
        midi_i = 0; #(BIT_NS);
        for (int i = 0; i < 8; i++) begin midi_i = b[i]; #(BIT_NS); end
        midi_i = 1; #(BIT_NS);
    endtask

    task automatic wait_samples(input integer n);
        integer target;
        target = samples + n;
        wait (samples >= target);
    endtask

    task automatic msg(input logic [7:0] s, input logic [6:0] a, input logic [6:0] b);
        send_byte(s); send_byte({1'b0, a}); send_byte({1'b0, b});
        wait_samples(3);
    endtask

    task automatic check(input logic ok, input string name);
        if (ok) $display("pass: %s", name);
        else fail(name);
    endtask

    function automatic integer active_voices();
        active_voices = 0;
        for (int i = 0; i < 128; i++) if (per[i] != 0) active_voices++;
    endfunction

    initial begin
        #(2_000_000_000);
        $display("FAIL: timeout"); $finish;
    end

    initial begin
        $dumpfile("t02_voice_processing.vcd");
        $dumpvars(0, t02_voice_processing_tb);
    end

    initial begin
        integer v0;
        repeat (4) @(negedge clk);
        nrst = 1;
        wait_samples(3);
        check(active_voices() == 0, "idle after reset with random SRAM");

        msg(8'h90, 69, 100);
        check(per[0] == 5682 && vol[0] > 380 && vol[0] <= 400, "note on: period and volume");
        msg(8'h90, 127, 127);
        check(per[1] == 199 && vol[1] > 0, "highest note wraps correctly");
        v0 = vol[0];
        wait_samples(40);
        check(vol[0] < v0, "held note decays");

        msg(8'hA0, 69, 55);
        check(at_hits == 1 && at_voice == 0 && at_value == 55, "aftertouch aligned to voice");

        frees_before = free_count;
        msg(8'h80, 69, 0);
        msg(8'h80, 127, 0);
        wait_samples(300);
        check(active_voices() == 0, "released voices reach zero and free");
        check(free_count - frees_before == 2, "each finished voice is freed exactly once");

        msg(8'hB0, 64, 127);               //sustain down
        msg(8'hB0, 67, 90);
        check(una_corda == 90, "una corda passes through");
        msg(8'h90, 60, 127);
        msg(8'h80, 60, 0);
        wait_samples(100);
        check(vol[0] > 300, "sustain holds after note off");
        msg(8'hB0, 64, 0);
        wait_samples(300);
        check(active_voices() == 0, "sustain release");

        msg(8'h90, 60, 127);
        msg(8'hB0, 66, 127);               //sostenuto catches note 60 only
        msg(8'h90, 64, 127);
        msg(8'h80, 60, 0);
        msg(8'h80, 64, 0);
        wait_samples(300);
        check(active_voices() == 1 && vol[0] > 0, "sostenuto holds only the caught note");
        msg(8'hB0, 66, 0);
        wait_samples(300);
        check(active_voices() == 0, "sostenuto release");

        msg(8'h90, 60, 127);
        msg(8'hB0, 123, 0);
        wait_samples(300);
        check(active_voices() == 0, "all notes off");
        msg(8'h90, 62, 127);
        check(active_voices() == 1, "new note while notes_off level is still high");
        msg(8'hB0, 120, 0);
        wait_samples(3);
        check(active_voices() == 0, "all sound off");
        msg(8'h90, 65, 127);
        check(active_voices() == 1, "new note while sound_off level is still high");

        phase_check = 0;
        msg(8'hE0, 7'h7F, 7'h7F);          //full bend up: 62.5 * 1.125 = 70.3
        inc_lo = 70; inc_hi = 71; phase_check = 1;
        wait_samples(40);
        phase_check = 0;
        msg(8'hE0, 0, 0);                  //full bend down: 62.5 * 0.875 = 54.7
        inc_lo = 54; inc_hi = 55; phase_check = 1;
        wait_samples(40);

        $display("worst sweep: %0d of 1000 cycles", worst);
        $display("voice_processing: %0d failures", fails);
        $finish;
    end
endmodule