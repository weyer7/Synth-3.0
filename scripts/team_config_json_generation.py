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
import re


def update_team_includes(rtl_base: str):
    """Find all .v and .sv files in src/ and append missing ones to 'includes' commented out."""
    team_dirs = sorted(glob.glob(os.path.join(rtl_base, "team_*")))

    for team_dir in team_dirs:
        if not os.path.isdir(team_dir):
            continue

        team_name = os.path.basename(team_dir)
        src_dir = os.path.join(team_dir, "src")
        includes_file = os.path.join(team_dir, "includes")

        if not os.path.exists(src_dir):
            continue

        # Find all .v and .sv files inside src/
        source_files = []
        for root, _, files in os.walk(src_dir):
            for file in files:
                if file.endswith((".v", ".sv")):
                    full_path = os.path.join(root, file)
                    rel_path = os.path.relpath(full_path, src_dir).replace("\\", "/")
                    source_files.append(rel_path)

        source_files.sort()

        # Build set of normalized existing entries to prevent duplication
        existing_lines = []
        existing_set = set()
        if os.path.exists(includes_file):
            with open(includes_file, "r") as f:
                existing_lines = f.readlines()
                for line in existing_lines:
                    # Strip leading comments (#, //, ;) and surrounding whitespace
                    normalized = re.sub(r"^\s*(#|//|;)\s*", "", line.strip())
                    if normalized:
                        existing_set.add(normalized)

        # Append unincluded files as commented entries
        new_entries = []
        for rel_path in source_files:
            formatted_line = (
                f"-v $(USER_PROJECT_VERILOG)/rtl/team_projects/{team_name}/src/{rel_path}"
            )
            if formatted_line not in existing_set:
                new_entries.append(f"# {formatted_line}")

        if new_entries:
            os.makedirs(os.path.dirname(includes_file), exist_ok=True)
            with open(includes_file, "a") as f:
                if existing_lines and not existing_lines[-1].endswith("\n"):
                    f.write("\n")
                for entry in new_entries:
                    f.write(f"{entry}\n")
            print(f"[{team_name}] Appended {len(new_entries)} new file(s) (commented) to includes.")


def parse_uncommented_includes(includes_path: str) -> list[str]:
    """Parse an includes file and convert uncommented verilog paths for config.json format."""
    if not os.path.exists(includes_path):
        return []

    config_paths = []
    with open(includes_path, "r") as f:
        for line in f:
            stripped = line.strip()

            # Skip empty lines and comments (#, //, ;)
            if not stripped or re.match(r"^\s*(#|//|;)", stripped):
                continue

            # Strip leading -v flag
            path_str = re.sub(r"^\s*-v\s*", "", stripped)

            # Convert $(USER_PROJECT_VERILOG) path prefix to OpenLane dir:: relative path
            if "$(USER_PROJECT_VERILOG)" in path_str:
                formatted_path = path_str.replace(
                    "$(USER_PROJECT_VERILOG)", "dir::../../verilog"
                )
                config_paths.append(formatted_path)
            elif path_str.startswith("dir::"):
                config_paths.append(path_str)

    return config_paths


def sync_includes_to_config(rtl_base: str, openlane_base: str):
    """Sync active (uncommented) lines from includes files into openlane config.json."""
    team_dirs = sorted(glob.glob(os.path.join(rtl_base, "team_*")))

    for team_dir in team_dirs:
        team_name = os.path.basename(team_dir)
        includes_file = os.path.join(team_dir, "includes")
        config_file = os.path.join(openlane_base, team_name, "config.json")

        if not os.path.exists(config_file):
            continue

        active_paths = parse_uncommented_includes(includes_file)
        if not active_paths:
            continue

        try:
            with open(config_file, "r") as f:
                data = json.load(f)
        except (json.JSONDecodeError, OSError) as e:
            print(f"[{team_name}] Error reading {config_file}: {e}")
            continue

        if "VERILOG_FILES" not in data or not isinstance(data["VERILOG_FILES"], list):
            data["VERILOG_FILES"] = []

        existing_files = set(data["VERILOG_FILES"])
        added_count = 0

        for path in active_paths:
            if path not in existing_files:
                data["VERILOG_FILES"].append(path)
                existing_files.add(path)
                added_count += 1

        if added_count > 0:
            with open(config_file, "w") as f:
                json.dump(data, f, indent=4)
                f.write("\n")
            print(f"[{team_name}] Added {added_count} new active file(s) to {config_file}.")


def main():
    parser = argparse.ArgumentParser(
        description="Sync Verilog source files to includes and openlane config.json."
    )
    parser.add_argument(
        "--rtl-dir",
        type=str,
        default="verilog/rtl/team_projects",
        help="Path to team_projects directory",
    )
    parser.add_argument(
        "--openlane-dir",
        type=str,
        default="openlane",
        help="Path to openlane directory",
    )

    args = parser.parse_args()

    print("Step 1: Updating team includes files...")
    update_team_includes(args.rtl_dir)

    print("\nStep 2: Syncing uncommented includes to openlane config.json...")
    sync_includes_to_config(args.rtl_dir, args.openlane_dir)

    print("\nDone.")


if __name__ == "__main__":
    main()