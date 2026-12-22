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

from pathlib import Path
import re


def natural_sort_key(path: Path):
    """Sorts paths numerically (e.g., team_2 before team_10)."""
    return [
        int(text) if text.isdigit() else text.lower()
        for text in re.split(r"(\d+)", str(path))
    ]


def extract_team_info(file_path: Path) -> str | None:
    """Extracts the team heading and contributors, linking the heading to the file path."""
    content = file_path.read_text(encoding="utf-8")

    # Match from '## Team ...' up to the next H2 section (##) or end of file
    match = re.search(r"(##\s+Team\s+[^\n]+(?:\n(?!\n?##\s).*)*)", content)
    if not match:
        return None

    block = match.group(1).strip()

    # Ensure forward slashes for Markdown path cross-platform compatibility
    rel_path = file_path.as_posix()

    # Demote '## <Header>' to '### [<Header>](path/to/file)'
    block = re.sub(
        r"^##\s+(.+)$",
        lambda m: f"### [{m.group(1).strip()}]({rel_path})",
        block,
        count=1,
        flags=re.MULTILINE,
    )

    return block


def update_main_readme(
    main_readme_path: Path, teams_content: str, section_header: str = "## Project Info (auto generated)"
):
    """Inserts or replaces content under '## Project Info' in ./README.md."""
    if not main_readme_path.exists():
        print(f"Error: {main_readme_path} does not exist.")
        return

    content = main_readme_path.read_text(encoding="utf-8")

    # Pattern matches existing '## Project Info' section up to the next '## ' heading or EOF
    pattern = re.compile(
        rf"({re.escape(section_header)}\n)(.*?)(?=\n##\s+|\Z)", re.DOTALL
    )

    if pattern.search(content):
        updated_content = pattern.sub(rf"\1\n{teams_content}\n", content)
    else:
        updated_content = content.rstrip() + f"\n\n{section_header}\n\n{teams_content}\n"

    main_readme_path.write_text(updated_content, encoding="utf-8")
    print(f"Successfully updated {main_readme_path}")


def main():
    docs_dir = Path("docs")
    main_readme = Path("README.md")

    # Find all team README files matching docs/team_*/README.md
    team_files = sorted(docs_dir.glob("team_*/README.md"), key=natural_sort_key)

    if not team_files:
        print("No matching docs/team_*/README.md files found.")
        return

    team_blocks = []
    for file_path in team_files:
        info = extract_team_info(file_path)
        if info:
            team_blocks.append(info)
            print(f"Extracted info from: {file_path}")
        else:
            print(f"Warning: Could not find team section in {file_path}")

    if not team_blocks:
        print("No team info was successfully extracted.")
        return

    combined_info = "\n\n".join(team_blocks)
    update_main_readme(main_readme, combined_info)


if __name__ == "__main__":
    main()