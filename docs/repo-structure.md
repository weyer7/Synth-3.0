# Nebula Repository Structure Documentation
Work In Progress

## Repository Hierarchy
```
├ └ ─ │

nebula-#/
├──     README.md
├── (1) Makefile
├──     Makefile_explain.txt
├── (2) post_integration_gitignore
├── (2) pre_integration_gitignore
├── (3) .gitignore
├──     LICENSE
├──     NOTICE.txt
│
├── (4) sdc/
├── (4) def/
├── (4) lef/
├── (4) lib/
├── (4) lvs/
├── (4) mag/
├── (4) signoff/
├── (4) spef/
├── (4) spi/
├── (5) caravel/
├── (5) mgmt_core_wrapper/
├── (6) venv/
├── (7) dependencies/
│       ├── BusWrap/
│       └── pdks/
│
├── (8) docs/
│       ├── NEBULA.md
│       ├── NEBULA-team.md
│       ├── README.md
│       ├── repo-structure.md
│       ├── students.md
│       ├── TAs.md
│       ├── team_00/
│       │   └── README.md
│       ...
│       └── team_99/
│           └── README.md
│
├── (9) fpga_support/
│       ├── ice40hx8k.sv
│       ├── pinmap.pcf
│       ├── README.md
│       └── uart/
│           ├── uart_rx.v
│           ├── uart_tx.v
│           └── uart.v
│
├── (10) gds/
│        ├── ffram.gds
│        ├── README.md
│        ├── sky130_sram_4kbyte_1r1w_32x1024_8.gds
│        ├── sky130_sram_8kbyte_1r1w_32x2048_8.gds
│        ├── team_00.gds
│        ...
│        ├── team_99.gds
│        ├── user_project_wrapper_backup.gds
│        └── user_project_wrapper.gds
│
├── (11) openlane/
│        ├── Makefile
│        ├── README.md
│        ├── team_00/
│        │   └── config.json
│        ...
│        ├── team_99/
│        │   └── config.json
│        ├── tmp.json
│        └── user_project_wrapper/
│            ├── base_user_project_wrapper.sdc
│            ├── config.json
│            ├── fixed_dont_change/
│            ├── floorplan.png
│            ├── gds.png
│            ├── macro.cfg
│            ├── pin_order.cfg
│            └── README.md
│
├── (12) scripts
│        ├── config_generation.py
│        ├── includes_generation.py
│        ├── nebula_generation.py
│        ├── place_macros.py
│        ├── README.txt
│        ├── team_config_json_generation.py
│        ├── team_configuration.py
│        ├── team_includes_generation.py
│        ├── team_rename.py
│        └── update_docs.py
│
├── (13) template_files/
│        ├── config.json
│        ├── fpga_top.sv
│        ├── includes
│        ├── Makefile_dv
│        ├── Makefile_dv_module
│        ├── Makefile_rtl
│        ├── README.txt
│        ├── team.c
│        ├── team_docs.md
│        ├── team.sv
│        ├── team_tb.v
│        ├── team_Wrapper.sv
│        └── team.yml
│
└── (14) verilog/
│        ├── dv/
│        │   ├── cocotb/
│        │   ├── local-install.md
│        │   ├── make/
│        │   ├── Makefile
│        │   ├── README.md
│        │   ├── setup-cocotb.py
│        │   ├── tb_macros.vh
│        │   ├── team_00/
│        │   ...
│        │   ├── team_99/
│        │   └── wb_tasks.vh
│        ├── gl/
│        │   ├── ffram.v
│        │   ├── team_00.v
│        │   ...
│        │   ├── team_99.v
│        │   └── user_project_wrapper.v
│        ├── includes
│        │   ├── includes.gl.caravel_user_project
│        │   ├── includes.gl.global
│        │   ├── includes.gl+sdf.caravel_user_project
│        │   ├── includes.rtl.caravel_user_project
│        │   └── includes.rtl.global
│        ├── README.txt
│        └── rtl
│            ├── ffram/
│            ├── gpio_control/
│            ├── la_control/
│            ├── sram/
│            ├── team_projects/
│            ├── wishbone_interconnect/
│            ├── wishbone_manager/
│            ├── Makefile
│            ├── nebula.v
│            ├── uprj_netlists.v
│            ├── user_defines.v
│            ├── user_project_wrapper.v
│            ├── wb_interconnect.sv
│            ├── wb_wrapper.vh
│            └── defines.v
├── (15) caravel_bringup/
└── (16) PCB/
```
!!! Note: Most directories listed below also contain their own README with some more info.
1. This is the main Makefile for NEBULA. All targets that teams will use will be accessible within this Makefile. Read makefile_explain.txt for targets that teams should use.
2. As their names suggest, these are gitignore templates for pre and post integration. Read [TAs.md](TAs.md) for more info about when to use these gitignores.
3. This is the gitignore from NEBULA. Use the gitignore templates listed above.
4. All of these directories are outputs of the Librelane chip design flow. Each of these directories contains a small readme about what they contain. No files in these directories should be manually modified.
5. Both of these directories are created by `make purdue-setup` and are a part of ChipFoundry's Caravel IP. There are some useful files in here especially if you want to learn more about the management core and how to configure it, but similar to above, no files should be modified here. These are both cloned from an external repo.
6. This directory will appear after running the `make venv` target. This is useful if running locally to avoid the "externally managed environment" issues that happen when installing pip packages. Activate the venv shell with `source venv/bin/activate`.
7. The dependencies directory is created by `make purdue-setup`, where both the PDK and BusWrap are installed. The PDK is what defines a foundry's tapeout technology, and in our case we use Sky130A. The BusWrap repo is used to automatically wrap team designs with a wishbone wrapper from a .yml configuration file.
8. All central NEBULA documents are located here including the documentation for each team's project.
9. This is where all files relating to FPGA implementation are located. These are needed to make sure team's designs can be synthesized and mapped to an actual FPGA package. In this case, we're using Lattice's ice40hx8k FPGA.
10. The GDS directory is where the fabrication files for all macros and the user_project_wrapper will be stored. If your design passes all the necessary steps in the flow with `make team_##`, your GDS will end up here.
11. This directory is where all configuration for the hardening process is. Each team has a config.json where they'll need to define their area and placement density. The user_project_wrapper has more file, and info on those is [located here](../openlane/user_project_wrapper/README.md).
12. This is where all the NEBULA-related scripts are. Many of these are called during `make NEBULA` while some are utility scripts. Here's the [script documentation](../scripts/README.md).
13. These are the template files used by several Makefile targets and NEBULA scripts. These are copied over automatically upon initializing team projects. Only integrators should modify these templates, and only when necessary.
14. This is where most of the team's work will take place. More detail about how to develop a project can be found in [students.md](students.md).
15. All scripts and files necessary to flash team projects and management core firmware are located here. Docs TODO
16. Kicad PCB files for the custom NEBULA PCB for Purdue STARS CDP.
### Credit to Alex Weyer, Summer 2026