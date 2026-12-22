!!! DO NOT MODIFY ANY FILES IN THIS DIRECTORY !!!

This directory is where all GitHub actions workflows are contained.
There are two directories - scripts and workflows. The scripts
directory contains four python scripts that perform certain checks
to make sure commits follow certain rules. The workflows directory
contains 2 .yml scripts which define GitHub actions workflows.

Below is a description of each script:

check_new_files.py: this script uses a commit hash as a baseline
    to compare against the current commit, and compares these two
    to check which files were changed, and if any of these changes
    include changes to disallowed files

get_designs.py: 

module_naming_test.py: this script checks all source files to
    enforce global naming conventions required by NEBULA. Becase
    all team's modules are added to the global includes, this
    script currently enforces uniqueness by requiring each team's
    modules to contain their team number as a prefix.

test_environment.py: ???