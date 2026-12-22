import subprocess
import sys
import re

# Integration mode flag — set to True to allow multiple teams' files (only do this during post-program integration phase)
INTEGRATION_MODE = True

# Define allowed (non-team) directories
ALLOWED_DIRECTORIES = {".github", "def", "gds", "lef", "lib", "mag", "sdc", "signoff", "spef", "spi", "verilog/rtl/team_projects", "verilog/gl", "renders"}

# Define specific allowed files (exact paths relative to repository root)
ALLOWED_FILES = {
    "README.md",
    "openlane/user_project_wrapper/floorplan.png",
    "openlane/user_project_wrapper/macro.cfg"
    }

# Only change commit hash if you are a member of the post-program integration team.  All others will be banished off the face of the Earth
STABLE_COMMIT_HASH = "4b6791e483f7f076442bac0c0e15e8c5dcbb0a43"  # 12/19/2026


# Patterns for per-team project areas
TEAM_PATTERNS = [
    re.compile(r"^verilog/rtl/team_projects/(team_[0-9][0-9])/"),
    re.compile(r"^verilog/dv/(team_[0-9][0-9])/"),
    re.compile(r"^openlane/(team_[0-9][0-9])/"),
    re.compile(r"^docs/(team_[0-9][0-9])/")
]

# Get added files compared to stable commit
result = subprocess.run(
    ["git", "diff", "--name-only", "--cached", f"{STABLE_COMMIT_HASH}"],
    capture_output=True,
    text=True,
    check=True
)

added_files = result.stdout.strip().splitlines()

# Filter out any paths matched by .gitignore (including already-staged files via --no-index)
ignored_files = set()
if added_files:
    ignore_proc = subprocess.run(
        ["git", "check-ignore", "--no-index", "--stdin"],
        input="\n".join(added_files) + "\n",
        capture_output=True,
        text=True,
    )
    # git check-ignore exits with 0 if matches were found, 1 if none matched, 128 on error
    if ignore_proc.returncode not in (0, 1):
        raise subprocess.CalledProcessError(
            ignore_proc.returncode,
            ignore_proc.args,
            output=ignore_proc.stdout,
            stderr=ignore_proc.stderr,
        )
    ignored_files = set(ignore_proc.stdout.strip().splitlines())

invalid_files = []
touched_teams = set()

for f in added_files:
    if f in ignored_files:
        continue

    # Check if in allowed files or allowed general directories
    is_allowed = (f in ALLOWED_FILES) or any(f.startswith(dir + "/") for dir in ALLOWED_DIRECTORIES)

    # Check if it's in a team folder and extract the team name
    matched_team = None
    for pattern in TEAM_PATTERNS:
        match = pattern.match(f)
        if match:
            matched_team = match.group(1)
            touched_teams.add(matched_team)
            break

    # If not allowed and not in any known team folder, it's invalid
    if not is_allowed and not matched_team:
        invalid_files.append(f)

# Report invalid location
if invalid_files:
    print("❌ These files are not in allowed files or directories:")
    for file in invalid_files:
        print(f"  - {file}")
    sys.exit(1)

# Check if more than one team was touched
if not INTEGRATION_MODE and len(touched_teams) > 1:
    print("❌ You are modifying files for multiple teams. THIS IS NOT ALLOWED")
    print("Teams affected:")
    for team in sorted(touched_teams):
        print(f"  - {team}")
    sys.exit(1)

print("✅ All added files are in allowed directories and team scope.")