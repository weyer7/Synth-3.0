!!! WARNING DO NOT MODIFY ANY FILES IN THIS DIRECTORY !!!

This directory contains all custom scripts relating to NEBULA.
Many of these are called when running 'make nebula'.

* config_generation.py: Generates openlane/user_project_wrapper/config.json

* includes_generation.py: Generates the global includes file
    for NEBULA.

* nebula_generation.py: Generates verilog/rtl/nebula.v

* place_macros.py: Places all macros within the user_project_wrapper area, generates a floorplan image in openlane/user_project_wrapper, and generates openlane/user_project_wrapper/macro.cfg

* team_config_json_generation.py: auto-updates each team'schematics config.json from their includes

* team_configuration.py: reads each team's team_##.yml and enables or disables the wishbone manager and logic analyzer ports based on the relevent config settings

* team_includes_generation.py: Checks each team's src directory and adds them (commented out) to their includes to save
    time

* team_rename.py: A utility to enforce naming standards if team source files don't follow proper naming

* update_docs.py: Updates the main readme with team info from `docs/team_##/README.md`