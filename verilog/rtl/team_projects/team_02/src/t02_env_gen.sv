module t02_env_gen (
    // input logic clk, nrst, //this may be able to be fully comb

    //from voice control
    input logic [8:0] vol_i,
    input logic [1:0] state_i, //current ADSR state
    input logic gate_i, //the note is currently held
    input logic sostenuto_i, //the note is currently held by sostenuto

    //to voice control (not sure if all of these are necessary or should be controlled by this module)
    output logic [8:0] vol_o,
    output logic [1:0] state_o, //next ADSR state
    output logic gate_o, //force note off in the case of "note off" MIDI command
    output logic sostenuto_o,

    //from tick generation
    input logic env_tick,

    //SR decrement rate
    input logic [3:0] sustain_rate,
    input logic [3:0] release_rate,

    //from midi decoder
    input logic [6:0] velocity_i, //per-note (need some signal indicating valid velocity as well as if attack or release)
    input logic vel_start_valid_i, //velocity value relates to this note's start
    input logic vel_end_valid_i, //velocity value relates to this note's release
    // input logic [6:0] aftertouch_i, //per-note (need some signal indicating valid aftertouch)
    // input logic [6:0] aftertouch_valid_i, //aftertouch relates to this note
    input logic [6:0] sustain, //global; easier to implement
    input logic [6:0] sostenuto, //this could be difficult. Voice reg needs an extra bit to indicate voices occupied before/after application
    // input logic [6:0] una_corda, //global; easier to implement. Maybe this should bypass env gen and go straight to volume multiplier

    input logic sound_off, //immediately set volume to 0
    input logic notes_off //Does this even do anything? If notes decay naturally anyways, what does this do?
);
    //I think the only functionality that can currently be implemented is sustain and release
    //There's no way to determine which attack value to climb up to if it isn't stored aywhere
    //I don't want to add any extra registers to store the initial velocity separately from volume
    // ADSR state encoding
    // localparam logic [1:0] ENV_ATTACK  = 2'b00;
    // localparam logic [1:0] ENV_DECAY   = 2'b01;
    localparam logic [1:0] ENV_SUSTAIN = 2'b10;
    localparam logic [1:0] ENV_RELEASE = 2'b11;

    logic sustain_pedal_down;
    logic sostenuto_pedal_down;

    always_comb begin
        // Default: preserve current voice state
        vol_o      = vol_i;
        state_o    = state_i;
        gate_o     = gate_i;
        sostenuto_o = sostenuto_i;

        // MIDI pedal threshold
        sustain_pedal_down   = (sustain   >= 7'd64);
        sostenuto_pedal_down = (sostenuto >= 7'd64);

        // Clear the sostenuto latch when its pedal is released
        sostenuto_o = sostenuto_i && sostenuto_pedal_down;

        // All Sound Off has highest priority
        if (sound_off) begin
            vol_o       = '0;
            state_o     = ENV_RELEASE;
            gate_o      = 1'b0;
            sostenuto_o = 1'b0;
        end

        // New note: initialize volume from velocity.
        // Attack and Decay are not implemented, so begin in Sustain.
        else if (vel_start_valid_i && !vel_end_valid_i) begin
            vol_o   = {velocity_i, 2'b00};
            gate_o  = 1'b1;
            state_o = ENV_SUSTAIN;
            sostenuto_o = 1'b0; //stored bit is stale for a new note
        end

        else begin
            // Note Off and All Notes Off both clear the gate
            if (vel_end_valid_i || notes_off)
                gate_o = 1'b0;

            case (state_i)

                // Sustain: decrement while the voice is held.
                // If no gate or pedal is holding the voice, enter Release.
                ENV_SUSTAIN: begin
                    if (gate_o || sustain_pedal_down || sostenuto_o) begin
                        if (env_tick) begin
                            if (vol_i > {5'd0, sustain_rate})
                                vol_o = vol_i - {5'd0, sustain_rate};
                            else
                                vol_o = '0;
                        end
                    end
                    else begin
                        state_o = ENV_RELEASE;

                        if (env_tick) begin
                            if (vol_i > {5'd0, release_rate})
                                vol_o = vol_i - {5'd0, release_rate};
                            else
                                vol_o = '0;
                        end
                    end
                end

                // Release: linearly decrement until volume reaches zero.
                ENV_RELEASE: begin
                    if (env_tick) begin
                        if (vol_i > {5'd0, release_rate})
                            vol_o = vol_i - {5'd0, release_rate};
                        else
                            vol_o = '0;
                    end
                end

                // Attack and Decay are not implemented.
                // A Note Off during either state still needs to be handled.
                default: begin
                    if ((vel_end_valid_i || notes_off) && gate_i) begin
                        if (sustain_pedal_down || sostenuto_o) begin
                            state_o = ENV_SUSTAIN;
                        end
                        else begin
                            state_o = ENV_RELEASE;

                            if (env_tick) begin
                                if (vol_i > {5'd0, release_rate})
                                    vol_o = vol_i - {5'd0, release_rate};
                                else
                                    vol_o = '0;
                            end
                        end
                    end
                end
            endcase
        end
    end

endmodule