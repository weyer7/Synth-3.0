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
team_rename.py

1. Reads each team's 'includes' file to get active source files, expanding Makefile variables.
2. Extracts module declarations ('module <name>') from uncommented source code.
3. Renames unprefixed module declarations and instantiations strictly outside of comment blocks.
4. Updates file names on disk and references inside the team's 'includes' file.
"""

import argparse
import glob
import os
import re
import sys

FRAMEWORK_PATTERN = re.compile(r"^team_\d+(_WB|_Wrapper|_fpga_top)?$")


def find_root_dir() -> str:
    github_workspace = os.getenv("GITHUB_WORKSPACE")
    if github_workspace:
        return github_workspace
    current = os.path.abspath(os.path.dirname(__file__))
    while current != os.path.dirname(current):
        if os.path.isdir(os.path.join(current, ".git")):
            return current
        current = os.path.dirname(current)
    sys.exit("Error: Could not find repo root with .git directory.")


def strip_comments(text: str) -> str:
    """Remove single-line and multi-line comments from SV/Verilog code."""
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.DOTALL)
    text = re.sub(r"//.*$", "", text, flags=re.MULTILINE)
    return text


def replace_outside_comments(content: str, replacements: dict[str, str]) -> tuple[str, bool]:
    """Replace target module/filenames strictly in non-comment code."""
    changed = False

    # Split into comment tokens (/*...*/ or //...) and non-comment code blocks
    pattern = re.compile(r"(/\*.*?\*/|//[^\r\n]*)", re.DOTALL)
    tokens = pattern.split(content)

    # Sort replacements by length descending to prevent substring collisions
    sorted_keys = sorted(replacements.keys(), key=len, reverse=True)

    for i in range(len(tokens)):
        # Even indices correspond to code outside comments
        if i % 2 == 0:
            for old_word in sorted_keys:
                new_word = replacements[old_word]
                word_regex = re.compile(rf"\b{re.escape(old_word)}\b")
                new_code = word_regex.sub(new_word, tokens[i])
                if new_code != tokens[i]:
                    tokens[i] = new_code
                    changed = True

    return "".join(tokens), changed


def parse_includes_file(team_dir: str, root_dir: str) -> list[str]:
    """Parse team's 'includes' file to return active, uncommented source file paths."""
    includes_path = os.path.join(team_dir, "includes")
    if not os.path.isfile(includes_path):
        includes_path = os.path.join(team_dir, "src", "includes")
        if not os.path.isfile(includes_path):
            return []

    source_files = []
    with open(includes_path, "r", encoding="utf-8", errors="ignore") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#") or line.startswith("//"):
                continue

            # Strip flag options (-v, -y, +incdir+)
            clean_line = re.sub(r"^-[v|y]\s+", "", line).strip()

            # Expand Makefile environment variables
            clean_line = clean_line.replace("$(USER_PROJECT_VERILOG)", "verilog")
            clean_line = clean_line.replace("$USER_PROJECT_VERILOG", "verilog")

            # Resolve paths against repository root
            abs_path = os.path.abspath(os.path.join(root_dir, clean_line))

            if not os.path.isfile(abs_path):
                # Try matching relative team_projects path directly
                match = re.search(r"team_projects/.*", clean_line)
                if match:
                    abs_path = os.path.abspath(
                        os.path.join(root_dir, "verilog", "rtl", match.group(0))
                    )

            if not os.path.isfile(abs_path):
                abs_path = os.path.abspath(os.path.join(team_dir, clean_line))

            if os.path.isfile(abs_path) and abs_path.endswith((".v", ".sv")):
                source_files.append(abs_path)

    return source_files


def find_unprefixed_modules(files: list[str], prefix: str) -> dict[str, str]:
    """Scan uncommented code in source files to find module declarations missing prefix."""
    module_pattern = re.compile(r"\bmodule\s+([a-zA-Z_][a-zA-Z0-9_$]*)")
    rename_map = {}

    for path in files:
        with open(path, "r", encoding="utf-8", errors="ignore") as f:
            code = strip_comments(f.read())

        for mod_name in module_pattern.findall(code):
            if FRAMEWORK_PATTERN.match(mod_name):
                continue
            if not mod_name.startswith(prefix) and mod_name not in rename_map:
                rename_map[mod_name] = f"{prefix}{mod_name}"

    return rename_map


def process_team(team_dir: str, root_dir: str, dry_run: bool = False):
    team_name = os.path.basename(team_dir)
    match = re.search(r"team_(\d+)", team_name)
    if not match:
        return

    prefix = f"t{match.group(1)}_"
    source_files = parse_includes_file(team_dir, root_dir)
    if not source_files:
        return

    # 1. Find unprefixed module declarations in active files
    module_rename_map = find_unprefixed_modules(source_files, prefix)

    # 2. Find files needing prefix (excluding framework wrappers)
    file_rename_map = {}
    file_path_map = {}

    for path in source_files:
        fname = os.path.basename(path)
        file_path_map[fname] = path
        base_name = os.path.splitext(fname)[0]

        if FRAMEWORK_PATTERN.match(base_name):
            continue

        if not fname.startswith(prefix):
            file_rename_map[fname] = f"{prefix}{fname}"

    if not module_rename_map and not file_rename_map:
        return

    print(f"\nChecking {team_name} (Prefix: {prefix})...")
    if module_rename_map:
        print("  Modules to rename:")
        for old_m, new_m in module_rename_map.items():
            print(f"    - {old_m} => {new_m}")

    # 3. Refactor content strictly outside comments
    all_replacements = {**module_rename_map, **file_rename_map}
    for path in source_files:
        with open(path, "r", encoding="utf-8", errors="ignore") as f:
            content = f.read()

        updated, changed = replace_outside_comments(content, all_replacements)

        if changed:
            print(f"  [UPDATE CONTENT] {os.path.basename(path)}")
            if not dry_run:
                with open(path, "w", encoding="utf-8") as f:
                    f.write(updated)

    # 4. Update team includes file references
    includes_path = os.path.join(team_dir, "includes")
    if not os.path.isfile(includes_path):
        includes_path = os.path.join(team_dir, "src", "includes")

    if os.path.isfile(includes_path) and file_rename_map:
        with open(includes_path, "r", encoding="utf-8", errors="ignore") as f:
            inc_content = f.read()

        updated_inc = inc_content
        for old_fname, new_fname in file_rename_map.items():
            updated_inc = re.sub(rf"\b{re.escape(old_fname)}\b", new_fname, updated_inc)

        if updated_inc != inc_content:
            print(f"  [UPDATE INCLUDES] {os.path.basename(includes_path)}")
            if not dry_run:
                with open(includes_path, "w", encoding="utf-8") as f:
                    f.write(updated_inc)

    # 5. Rename files on disk
    for old_fname, new_fname in file_rename_map.items():
        old_path = file_path_map[old_fname]
        new_path = os.path.join(os.path.dirname(old_path), new_fname)

        print(f"  [RENAME FILE] {old_fname} -> {new_fname}")
        if not dry_run:
            os.rename(old_path, new_path)


def main():
    parser = argparse.ArgumentParser(description="Fix Verilog module & file names based on team includes files.")
    parser.add_argument("--dry-run", action="store_true", help="Preview changes without modifying files.")
    args = parser.parse_args()

    root_dir = find_root_dir()
    team_project_dir = os.path.join(root_dir, "verilog", "rtl", "team_projects")
    team_folders = sorted(glob.glob(os.path.join(team_project_dir, "team_*")))

    if args.dry_run:
        print("=== RUNNING IN DRY-RUN MODE (No files will be modified) ===")

    for team_folder in team_folders:
        if os.path.isdir(team_folder):
            process_team(team_folder, root_dir, dry_run=args.dry_run)

    print("\nProcessing complete.")


if __name__ == "__main__":
    main()