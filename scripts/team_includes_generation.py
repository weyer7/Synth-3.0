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
import os
import re


def update_team_includes(base_dir: str = "verilog/rtl/team_projects"):
    """Scan team project src directories and update their includes files."""
    team_dirs = sorted(glob.glob(os.path.join(base_dir, "team_*")))

    if not team_dirs:
        print(f"No team directories found under '{base_dir}'.")
        return

    for team_dir in team_dirs:
        if not os.path.isdir(team_dir):
            continue

        team_name = os.path.basename(team_dir)
        src_dir = os.path.join(team_dir, "src")
        includes_file = os.path.join(team_dir, "includes")

        if not os.path.exists(src_dir):
            print(f"[{team_name}] Skipping: '{src_dir}' does not exist.")
            continue

        # Find all .v and .sv files inside src/
        source_files = []
        for root, _, files in os.walk(src_dir):
            for file in files:
                if file.endswith((".v", ".sv")):
                    full_path = os.path.join(root, file)
                    # Compute relative path from src/ with unified forward slashes
                    rel_path = os.path.relpath(full_path, src_dir).replace("\\", "/")
                    source_files.append(rel_path)

        source_files.sort()

        # Read existing contents and check for trailing newline
        existing_set = set()
        needs_newline = False

        if os.path.exists(includes_file):
            with open(includes_file, "r") as f:
                content = f.read()

            if content:
                # Flag if non-empty file is missing a trailing newline
                if not content.endswith("\n"):
                    needs_newline = True

                for line in content.splitlines():
                    normalized_line = re.sub(r"^\s*(#|//|;)\s*", "", line.strip())
                    if normalized_line:
                        existing_set.add(normalized_line)

        # Build new entries
        new_entries = []
        for rel_path in source_files:
            formatted_line = (
                f"-v $(USER_PROJECT_VERILOG)/rtl/team_projects/{team_name}/src/{rel_path}"
            )

            # Check against normalized set (detects active & commented lines)
            if formatted_line not in existing_set:
                new_entries.append(f"# {formatted_line}")

        # Append new entries to the includes file
        if new_entries:
            os.makedirs(os.path.dirname(includes_file), exist_ok=True)
            with open(includes_file, "a") as f:
                # Prepend a newline if the existing file ended abruptly
                if needs_newline:
                    f.write("\n")
                for entry in new_entries:
                    f.write(f"{entry}\n")
            print(f"[{team_name}] Added {len(new_entries)} new file(s) to includes.")
        else:
            print(f"[{team_name}] Up to date (no new files to add).")


def main():
    parser = argparse.ArgumentParser(
        description="Update OpenLane team project 'includes' files with verilog sources."
    )
    parser.add_argument(
        "--base-dir",
        type=str,
        default="verilog/rtl/team_projects",
        help="Path to team_projects directory",
    )
    args = parser.parse_args()

    update_team_includes(args.base_dir)


if __name__ == "__main__":
    main()