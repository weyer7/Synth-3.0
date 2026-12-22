# Purdue nebula-vi
## Caravel User Project

[![License](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](https://opensource.org/licenses/Apache-2.0) [![Run STARS Submission Checks](../../actions/workflows/stars_submission_checks.yml/badge.svg)](../../actions/workflows/stars_submission_checks.yml) [![UPRJ_CI](https://github.com/efabless/caravel_project_example/actions/workflows/user_project_ci.yml/badge.svg)](https://github.com/efabless/caravel_project_example/actions/workflows/user_project_ci.yml) [![Caravel Build](https://github.com/efabless/caravel_project_example/actions/workflows/caravel_build.yml/badge.svg)](https://github.com/efabless/caravel_project_example/actions/workflows/caravel_build.yml) 

| :exclamation: PLEASE READ               |
|-----------------------------------------|

[Getting Started (For Mentors)](docs/TAs.md)

[Getting Started (For Students)](docs/students.md)

[Nebula Architectural Documentation](docs/NEBULA.md)

[Repository Structure Documentation](docs/repo-structure.md)

## NEBULA floorplan
<p align="left">
  <img src="openlane/user_project_wrapper/floorplan.png" alt="User Project Wrapper Macro Floorplan" width="600"/>
</p>
^ This image is re-generated after every `make nebula` call
<p align="left">
  <img src="renders/user_project_wrapper.png" alt="User Project Wrapper Macro Floorplan" width="600"/>
</p>
^ This is generated whenever user_project_wrapper is hardened

## Project Info (auto generated)

### [Team 00 - SAMPLE PROJECT](docs/team_00/README.md)
* **Miguel Isrrael**

### [Team 01 - DFT](docs/team_01/README.md)
* **Alex Weyer**

### [Team 02 - [Team Name]](docs/team_02/README.md)
* **Peer Mentor:** [Name]
* [Name]
* [Name]
* [Name]
* [Name]
* [Add more names, if needed]

## TODO
* Add TODO items here; 
* For future semesters, allow all 38 GPIOs (changes have been implemented in template files, so initializing new teams will correctly wire all 38)
   - this is now allowed with new PCBs
* Create Makefile target to update makefiles within each team's directory
* Allow bring-up targets to work with WSL
* MAKE MAKEFILE MAC COMPATIBLE
* Add standalone STA target to check timing before final hardening
   - Similar to syn- target
   - use OpenSTA and Sky130A PDK
* Automate DFT parameters with NEBULA scripts (this must be done manually for now)
* Allow selective inclusion of teams into NEBULA instead of automatically adding all that are present. This will be especially useful in future semesters, where it will be useful to play around with taping out different amounts of team macros
##
### Documentation Credit to Alex Weyer, Summer 2026
