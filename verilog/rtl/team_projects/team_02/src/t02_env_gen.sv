module t02_env_gen (
    input logic clk, nrst,

    //to/from voice control
    input logic [8:0] vol_i,
    output logic [8:0] vol_o,

    //from midi decoder
    input logic [6:0] velocity_i, //per-note (need some signal indicating valid velocity as well as if attack or release)
    input logic velocity_start_val_i, //velocity value relates to this note's start
    input logic velocity_end_val_i, //velocity value relates to this note's release
    input logic [6:0] aftertouch, //per-note (need some signal indicating valid aftertouch)
    input logic [6:0] aftertouch_val_i, //aftertouch relates to this note
    input logic [6:0] sustain, //global; easier to implement
    input logic [6:0] sostenuto, //this could be difficult. Voice reg needs an extra bit to indicate voices occupied before/after application
    input logic [6:0] una_corda, //global; easier to implement. Maybe this should bypass env gen and go straight to volume multiplier

    input logic sound_off, //immediately set volume to 0
    input logic notes_off //Does this ev+en do anything? If notes decay naturally anyways, what does this do?
);

endmodule