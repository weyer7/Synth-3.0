# -*- coding: utf-8 -*-
"""
Created on Sat Dec  7 15:43:51 2024

@author: Aidan Jacobsen, Chat GPT
"""

import os
import glob
import re
import sys

print("If you would like to test this step locally, run .github/scripts/module_naming_test.py")

error_count = 0
error_list = []

def report_error(msg):
    global error_count, error_list
    error_count += 1
    error_list.append(msg)
    print(msg)  # Keeps live output during execution

def validate_modules(module_list):
    # Regex to match "t##_module_name"
    team_pattern = re.compile(r't([0-9][0-9])_')

    # Track modules and their occurrences across all files
    module_names = {}

    # --- Condition 1: File-Level Check ---
    files_to_modules = {}
    for file, line_number, module in module_list:
        files_to_modules.setdefault(file, []).append(module)

    for file, modules in files_to_modules.items():
        filename_without_extension = os.path.splitext(os.path.basename(file))[0]
        
        # Special case: team_##_fpga_top files are allowed to contain module 'top'
        if re.match(r"team_[0-9][0-9]_fpga_top", filename_without_extension):
            if "top" not in modules and filename_without_extension not in modules:
                report_error(f"Error in {os.path.basename(file)}: Expected module 'top' in file '{os.path.basename(file)}', but it was not found.")
            continue

        # Condition 1: At least one module declared in the file must match the root filename
        if filename_without_extension not in modules:
            report_error(f"Error in {os.path.basename(file)}: No module matching the root file name '{filename_without_extension}' was declared in this file.")

    # --- Conditions 2 & 3: Module-Level Checks ---
    for file, line_number, module in module_list:
        # Ignore default/framework modules for duplicate and naming checks
        if re.match(r"team_[0-9][0-9]_WB", module):
            continue
        if re.match(r"team_[0-9][0-9]", module):
            continue
        if re.match(r"team_[0-9][0-9]_Wrapper", module):
            continue
        if re.match(r"top", module) and re.match(r"team_[0-9][0-9]_fpga_top", os.path.basename(file)):
            continue

        # Condition 2: Check if the module name has already been declared globally
        if module in module_names:
            prev_file, prev_line = module_names[module]
            report_error(f"Error in {os.path.basename(file)} (line {line_number}): Module '{module}' is declared more than once (first declared in {os.path.basename(prev_file)} on line {prev_line}).")
        else:
            module_names[module] = (file, line_number)

        # Condition 3: Check if the module matches the "t##_module_name" format
        match = team_pattern.match(module)
        if match:
            team_number = match.group(1)
            if not module.startswith(f"t{int(team_number):02d}_"):
                report_error(f"Error in {os.path.basename(file)}: Module '{module}' does not follow the required 't##_module_name' format.")
        else:
            report_error(f"Error in {os.path.basename(file)}: Module '{module}' does not match 't##_module_name' format.")

def find_root_directory(start_path):
    # Check if running in GitHub Actions
    github_workspace = os.getenv("GITHUB_WORKSPACE")
    if github_workspace:
        return github_workspace

    # Fallback to local method
    current_path = os.path.abspath(os.path.dirname(__file__))
    while current_path != os.path.dirname(current_path):
        if os.path.isdir(os.path.join(current_path, '.git')):
            return current_path
        current_path = os.path.dirname(current_path)
    print("Project directory not found")
    return None  # Return None if project directory is not found

verilog_directory = find_root_directory(os.getcwd()) + "/verilog"

team_project_directory = verilog_directory + "/rtl/team_projects"

# Get all folders in the directory
team_folders = [f for f in glob.glob(os.path.join(team_project_directory, '*')) if os.path.isdir(f)]

teams = [os.path.basename(folder) for folder in team_folders]

print("Found verilog for Teams: ", teams)

for team, team_folder in zip(teams, team_folders):
    print(f"Checking files for: {team}")
    
    includes_file = f"{team_folder}/includes"

    team_files = []

    with open(includes_file) as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#"):
                continue  # skip comments/empty lines
            if line.startswith("-v "):
                # keep only the portion starting at "team_projects"
                m = re.search(r"team_projects/.*", line)
                if m:
                    relative_path = m.group(0)
                    # replace "team_projects" with placeholder
                    relative_path = relative_path.replace("team_projects", f"{team_project_directory}", 1)

                    # Ignore files in any 'converted_modules' directory
                    path_parts = relative_path.replace("\\", "/").split("/")
                    if "converted_modules" in path_parts:
                        continue

                    team_files.append(relative_path)

    print("Found Module files. These files are derived from verilog/rtl/team_projects/team_##/includes.")
    for file_name in team_files:
        print(file_name)
    
    # Find the names of each module.
    module_pattern = re.compile(r'\bmodule\s+(\w+)\s*#?\(')
    module_info = []
    # Iterate through the files and search for module names
    for file in team_files:
        with open(file, 'r') as f:
            lines = f.readlines()
            # Check each line for module pattern
            for line_number, line in enumerate(lines, start=1):
                matches = module_pattern.findall(line)  # Find all matches in the current line
                for match in matches:
                    module_info.append((file, line_number, match))

    # Print the list of modules with filenames and line numbers
    print("Found the following modules")
    for file, line_number, module in module_info:
        print(f"File: {os.path.basename(file)}, Line: {line_number}, Module: {module}")
    
    validate_modules(module_info)
    
    
print("\n" + "="*50)
print(f"Total Number of Naming Issues: {error_count}")
print("="*50)

if error_count > 0:
    print("\nSummary of all naming issues found:")
    for idx, issue in enumerate(error_list, start=1):
        print(f"  {idx}. {issue}")
    print("\nExiting with nonzero number of naming issues.")
    sys.exit(1)
else:
    print("All module naming checks passed!")
