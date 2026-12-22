# SPDX-FileCopyrightText: 2026 Purdue University
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
# SPDX-License-Identifier: Apache-2.0

"""
Created on Tue Aug  11 23:14:43 2026

@author: Alex Weyer
"""

import argparse
import glob
import json
import os


def parse_args():
    parser = argparse.ArgumentParser(
        description="Generate OpenLane config for user_project_wrapper."
    )
    parser.add_argument(
        "--clk_per_ns",
        type=float,
        default=100,
        help="Clock period in nanoseconds (default: 100)",
    )
    return parser.parse_args()


def find_root_directory(start_path):
    # Check if running in GitHub Actions
    github_workspace = os.getenv("GITHUB_WORKSPACE")
    if github_workspace:
        return github_workspace

    # Fallback to local method
    current_path = os.path.abspath(os.path.dirname(__file__))
    while current_path != os.path.dirname(current_path):
        if os.path.isdir(os.path.join(current_path, ".git")):
            return current_path
        current_path = os.path.dirname(current_path)
    print("Project directory not found")
    return None


def get_teams(root_directory):
    team_folders = glob.glob(
        os.path.join(root_directory, "verilog/rtl/team_projects/*")
    )
    return sorted([os.path.basename(f) for f in team_folders if os.path.isdir(f)])


def main():
    args = parse_args()
    clk_per_ns = (
        int(args.clk_per_ns) if args.clk_per_ns.is_integer() else args.clk_per_ns
    )

    root_directory = find_root_directory(os.getcwd())
    if not root_directory:
        return

    teams = get_teams(root_directory)
    print(
        f"Generating Config with {len(teams)} teams and CLOCK_PERIOD = {clk_per_ns} ns"
    )

    # Base Verilog source files
    verilog_files = [
        "dir::../../verilog/rtl/wb_wrapper.vh",

        # "dir::../../verilog/rtl/commercial_sram/CF_SRAM_1024x32_wb_wrapper.v",
        # "dir::../../verilog/rtl/commercial_sram/ram_controller_wb.v",
        # "dir::../../verilog/rtl/commercial_sram/CF_SRAM_1024x32.tt_180V_25C.v",

        # "dir::../../verilog/rtl/ffram/ffram_WB_Wrapper.sv",
        # "dir::../../verilog/rtl/ffram/ffram.sv",

        "dir::../../verilog/rtl/gpio_control/gpio_control_WB.sv",
        "dir::../../verilog/rtl/gpio_control/gpio_control_Wrapper.v",
        "dir::../../verilog/rtl/gpio_control/gpio_control.sv",
        "dir::../../verilog/rtl/la_control/la_control_WB.v",
        "dir::../../verilog/rtl/la_control/la_control_Wrapper.v",
        "dir::../../verilog/rtl/la_control/la_control.sv",
        "dir::../../verilog/rtl/wishbone_manager/wishbone_manager.sv",
        "dir::../../verilog/rtl/wishbone_interconnect/wishbone_arbitrator.sv",
        "dir::../../verilog/rtl/wishbone_interconnect/wishbone_decoder.sv",
        "dir::../../verilog/rtl/defines.v",
        "dir::../../verilog/rtl/nebula.v",
        "dir::../../verilog/rtl/wb_interconnect.sv",
    ]

    for team in teams:
        # Custom source handling for team_16 / dft
        if team in ("team_16", "dft"):
            team_dir = os.path.join(root_directory, "verilog/rtl/team_projects", team)
            
            # Auto-discover all verilog sources, excluding the hardened wishbone wrapper
            extra_sources = glob.glob(os.path.join(team_dir, "*.v")) + glob.glob(os.path.join(team_dir, "*.sv"))
            
            for src_path in sorted(extra_sources):
                fname = os.path.basename(src_path)
                
                # Omit the standard WB wrapper since it is already hardened in the macro
                # if fname in (f"{team}_WB.v", "dft_WB.v", "team_16_WB.v"):
                #     continue
                
                verilog_files.append(f"dir::../../verilog/rtl/team_projects/{team}/{fname}")
        
        # Standard team inclusion
        # else:
            # verilog_files.extend(
            #     [
            #         # f"dir::../../verilog/rtl/team_projects/{team}/{team}_WB.v",
            #         f"dir::../../verilog/rtl/team_projects/{team}/{team}_Wrapper.sv",
            #     ]
            # )

    verilog_files.append("dir::../../verilog/rtl/user_project_wrapper.v")

    # Build per-team attribute lists
    macro_hooks = [
        f"mprj.{team}_Wrapper vccd1 vssd1 vccd1 vssd1"
        for team in teams
    ] + [
        "mprj.sram vccd1 vssd1 VPWR VGND"
    ]
    verilog_files_blackbox = [f"dir::../../verilog/gl/{team}.v" for team in teams] + [
        # "dir::../../verilog/gl/CF_SRAM_1024x32_wb_wrapper.v"
        "dir::../../verilog/gl/CF_SRAM_4096x32.v"
    ]
    extra_lefs = [f"dir::../../lef/{team}.lef" for team in teams] + [
        # "dir::../../lef/CF_SRAM_1024x32_wb_wrapper.lef"
        "dir::../../lef/CF_SRAM_4096x32.lef"
    ]
    extra_gds = [f"dir::../../gds/{team}.gds" for team in teams] + [
        # "dir::../../gds/CF_SRAM_1024x32_wb_wrapper.gds"
        "dir::../../gds/CF_SRAM_4096x32.gds"
    ]
    extra_libs = [f"dir::../../lib/{team}.lib" for team in teams] + [
        # "dir::../../lib/CF_SRAM_1024x32_wb_wrapper.lib"
        "dir::../../lib/CF_SRAM_4096x32.lib"
    ]

    extra_spefs = []
    for team in teams:
        extra_spefs.extend(
            [
                team,
                f"dir::../../spef/multicorner/{team}.min.spef",
                f"dir::../../spef/multicorner/{team}.nom.spef",
                f"dir::../../spef/multicorner/{team}.max.spef",
            ]
        )
    extra_spefs.extend(
        [
            # "CF_SRAM_1024x32_wb_wrapper",
            # "dir::../../spef/multicorner/CF_SRAM_1024x32_wb_wrapper.min.spef",
            # "dir::../../spef/multicorner/CF_SRAM_1024x32_wb_wrapper.nom.spef",
            # "dir::../../spef/multicorner/CF_SRAM_1024x32_wb_wrapper.max.spef"
            "CF_SRAM_4096x32",
            "dir::../../spef/multicorner/CF_SRAM_4096x32.min.spef",
            "dir::../../spef/multicorner/CF_SRAM_4096x32.nom.spef",
            "dir::../../spef/multicorner/CF_SRAM_4096x32.max.spef"
        ]
    )

    config_data = {
        "DESIGN_NAME": "user_project_wrapper",
        "VERILOG_FILES": verilog_files,
        "CLOCK_PERIOD": clk_per_ns,
        "CLOCK_PORT": "wb_clk_i",
        "CLOCK_NET": "wb_clk_i",
        "ERROR_ON_KLAYOUT_DRC": False,
        "FP_PDN_MACRO_HOOKS": macro_hooks,
        "MACRO_PLACEMENT_CFG": "dir::macro.cfg",
        "MAGIC_DEF_LABELS": False,
        "VERILOG_FILES_BLACKBOX": verilog_files_blackbox,
        "EXTRA_LEFS": extra_lefs,
        "EXTRA_GDS_FILES": extra_gds,
        "EXTRA_LIBS": extra_libs,
        "EXTRA_SPEFS": extra_spefs,
        "BASE_SDC_FILE": "dir::base_user_project_wrapper.sdc",
        "IO_SYNC": 0,
        "RUN_LINTER": False,
        "QUIT_ON_SYNTH_CHECKS": 0,
        "FP_PDN_CHECK_NODES": 1,
        "PL_TARGET_DENSITY": 0.10,
        "DESIGN_REPAIR_MAX_SLEW_PCT": 40,
        "DESIGN_REPAIR_MAX_CAP_PCT": 40,
        "MAX_TRANSITION_CONSTRAINT": 1.5,
        "DEFAULT_CORNER": "max_ss_100C_1v60",
        "GRT_ALLOW_CONGESTION": True,
        # setting this to True may cause issues
        "RUN_POST_GRT_DESIGN_REPAIR": False,
        "//": "Skip magic DRC (needed for SRAM)",
        "RUN_MAGIC_DRC": False,
        "MAGIC_DRC_USE_GDS": 0,
        "QUIT_ON_MAGIC_DRC": 0,
        "RUN_KLAYOUT_DRC": True,
        "SYNTH_ELABORATE_ONLY": 0,
        "SYNTH_CLOCK_UNCERTAINTY": 0.2,
        "PL_RESIZER_HOLD_SLACK_MARGIN": 0.1,
        "GLB_RESIZER_HOLD_SLACK_MARGIN": 1.0,
        "PL_RANDOM_GLB_PLACEMENT": 0,
        "PL_RESIZER_DESIGN_OPTIMIZATIONS": 1,
        "PL_RESIZER_TIMING_OPTIMIZATIONS": 1,
        "PL_OPENPHYSYN_OPTIMIZATIONS": 1,
        "GLB_RESIZER_DESIGN_OPTIMIZATIONS": 1,
        "GLB_RESIZER_TIMING_OPTIMIZATIONS": 1,
        "PL_RESIZER_BUFFER_INPUT_PORTS": 1,
        "CTS_TOLERANCE": 50,
        "GPL_CELL_PADDING": 80,
        "DPL_CELL_PADDING": 20,
        "FP_PDN_ENABLE_RAILS": 1,
        "GRT_REPAIR_ANTENNAS": 1,
        "GRT_ANT_ITERS": 150,
        "PL_RESIZER_ALLOW_SETUP_VIOS": True,
        "GRT_RESIZER_ALLOW_SETUP_VIOS": True,
        "RUN_FILL_INSERTION": True,
        "RUN_TAP_DECAP_INSERTION": True,
        "RUN_HEURISTIC_DIODE_INSERTION": True,
        "FP_PDN_VPITCH": 180,
        "FP_PDN_HPITCH": 180,
        "RUN_CTS": True,
        "FP_PDN_VOFFSET": 5,
        "FP_PDN_HOFFSET": 5,
        "MAGIC_ZEROIZE_ORIGIN": False,
        "FP_SIZING": "absolute",
        "RUN_CVC": False,
        "UNIT": 2.4,
        "FP_IO_VEXTEND": "expr::2 * $UNIT",
        "FP_IO_HEXTEND": "expr::2 * $UNIT",
        "FP_IO_VLENGTH": "expr::$UNIT",
        "FP_IO_HLENGTH": "expr::$UNIT",
        "FP_IO_VTHICKNESS_MULT": 4,
        "FP_IO_HTHICKNESS_MULT": 4,
        "FP_PDN_CORE_RING": 1,
        "FP_PDN_CORE_RING_VWIDTH": 3.1,
        "FP_PDN_CORE_RING_HWIDTH": 3.1,
        "FP_PDN_CORE_RING_VOFFSET": 12.45,
        "FP_PDN_CORE_RING_HOFFSET": 12.45,
        "FP_PDN_CORE_RING_VSPACING": 1.7,
        "FP_PDN_CORE_RING_HSPACING": 1.7,
        "FP_PDN_VWIDTH": 3.1,
        "FP_PDN_HWIDTH": 3.1,
        "FP_PDN_VSPACING": "expr::(5 * $FP_PDN_CORE_RING_VWIDTH)",
        "FP_PDN_HSPACING": "expr::(5 * $FP_PDN_CORE_RING_HWIDTH)",
        "ERROR_ON_MAGIC_DRC": 0,
        "VDD_NETS": ["vccd1", "vccd2", "vdda1", "vdda2"],
        "GND_NETS": ["vssd1", "vssd2", "vssa1", "vssa2"],
        "SYNTH_USE_PG_PINS_DEFINES": "USE_POWER_PINS",
        "pdk::sky130*": {
            "PL_TARGET_DENSITY": 0.25,
            "RT_MAX_LAYER": "met4",
            "DIE_AREA": "0 0 2920 3520",
            "FP_DEF_TEMPLATE": "dir::fixed_dont_change/user_project_wrapper.def",
        },
    }

    output_file = os.path.join(
        root_directory, "openlane", "user_project_wrapper", "config.json"
    )
    os.makedirs(os.path.dirname(output_file), exist_ok=True)

    with open(output_file, "w") as f:
        json.dump(config_data, f, indent=4)
        f.write("\n")

    print("Done writing openlane config for user_project_wrapper")


if __name__ == "__main__":
    main()