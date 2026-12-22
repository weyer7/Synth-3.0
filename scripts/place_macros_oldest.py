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

import argparse
import glob
import json
import os
import re
import matplotlib.patches as patches
import matplotlib.pyplot as plt

# Static fallback or manually specified IP blackboxes with known dimensions (in µm)
DEFAULT_IP_BLACKBOXES = {
    "sram_ip": {
        "team": "N/A",
        "width": 720.0,
        "height": 920.0,
        "instance_path": "mprj.sram",  # Custom hierarchy if needed
    }
}


def parse_die_area(die_area_str: str) -> tuple[float, float]:
    """Extract width and height from a 'llx lly urx ury' DIE_AREA string."""
    tokens = [float(val) for val in die_area_str.strip().split()]
    if len(tokens) != 4:
        raise ValueError(f"Invalid DIE_AREA format: '{die_area_str}'")
    x1, y1, x2, y2 = tokens
    return abs(x2 - x1), abs(y2 - y1)


def find_and_parse_macros(
    base_path: str = "openlane",
    blackboxes: dict[str, dict] = None,
) -> dict[str, dict]:
    """Find all team config.json files and merge them with static IP blackboxes."""
    config_paths = glob.glob(os.path.join(base_path, "team_*", "config.json"))
    macros = {}

    # 1. Parse JSON configs
    for path in sorted(config_paths):
        team_dir = os.path.basename(os.path.dirname(path))

        with open(path, "r") as f:
            try:
                data = json.load(f)
            except json.JSONDecodeError as e:
                print(f"Warning: Skipping {path} due to JSON decode error: {e}")
                continue

        if "DIE_AREA" not in data:
            print(f"Warning: 'DIE_AREA' missing in {path}. Skipping.")
            continue

        width, height = parse_die_area(str(data["DIE_AREA"]))
        macros[team_dir] = {
            "team": team_dir,
            "width": width,
            "height": height,
            "config_path": path,
            "instance_path": f"mprj.{team_dir}_Wrapper.{team_dir}_WB.instance_to_wrap",
        }

    # 2. Inject hardcoded/external IP blackboxes
    if blackboxes:
        for name, bbox in blackboxes.items():
            macros[name] = {
                "team": name,
                "width": bbox["width"],
                "height": bbox["height"],
                "config_path": None,
                "instance_path": bbox.get(
                    "instance_path", f"mprj.{name}_inst"
                ),
            }

    return macros


def pack_macros_top_left(
    macros_map: dict[str, dict],
    chip_w: float,
    chip_h: float,
    margin: float,
    spacing: float,
) -> list[dict]:
    """Place macros starting from top-left moving downwards using shelf packing."""
    sorted_macros = sorted(macros_map.values(), key=lambda m: m["height"], reverse=True)

    placed_macros = []
    curr_x = margin
    shelf_top_y = chip_h - margin
    row_height = 0.0

    for m in sorted_macros:
        w, h = m["width"], m["height"]

        if w > (chip_w - 2 * margin) or h > (chip_h - 2 * margin):
            raise ValueError(
                f"Macro {m['team']} ({w}x{h}) exceeds chip boundary with margin."
            )

        if curr_x + w + margin > chip_w:
            curr_x = margin
            shelf_top_y -= row_height + spacing
            row_height = 0.0

        macro_y = shelf_top_y - h

        if macro_y < margin:
            raise RuntimeError(
                f"Failed to fit all macros on chip. Vertical limit reached at {m['team']}."
            )

        placed_macro = m.copy()
        placed_macro["x"] = curr_x
        placed_macro["y"] = macro_y
        placed_macros.append(placed_macro)

        curr_x += w + spacing
        row_height = max(row_height, h)

    return placed_macros


def parse_macro_cfg(cfg_path: str, macros_map: dict[str, dict]) -> list[dict]:
    """Parse an existing macro.cfg and match instance positions with macro dimensions."""
    if not os.path.exists(cfg_path):
        raise FileNotFoundError(f"macro.cfg file not found at: {cfg_path}")

    placed_macros = []
    with open(cfg_path, "r") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#"):
                continue

            tokens = line.split()
            if len(tokens) < 3:
                continue

            instance_name, x_str, y_str = tokens[0], tokens[1], tokens[2]

            # First check direct key match, otherwise extract team pattern
            team_key = None
            if instance_name in macros_map:
                team_key = instance_name
            else:
                team_match = re.search(r"team_[a-zA-Z0-9]+", instance_name)
                if team_match and team_match.group(0) in macros_map:
                    team_key = team_match.group(0)

            if not team_key or team_key not in macros_map:
                print(
                    f"Warning: Dimensions for '{instance_name}' not found in macro maps. Skipping."
                )
                continue

            w = macros_map[team_key]["width"]
            h = macros_map[team_key]["height"]

            placed_macros.append(
                {
                    "team": team_key,
                    "x": float(x_str),
                    "y": float(y_str),
                    "width": w,
                    "height": h,
                    "instance_path": macros_map[team_key].get(
                        "instance_path", instance_name
                    ),
                }
            )

    return placed_macros


def write_macro_cfg(
    placed_macros: list[dict], output_path: str = "openlane/user_project_wrapper/macro.cfg"
):
    """Write placed macro coordinates using stored instance paths."""
    os.makedirs(os.path.dirname(output_path), exist_ok=True)

    with open(output_path, "w") as f:
        for m in placed_macros:
            inst_path = m.get(
                "instance_path",
                f"mprj.{m['team']}_Wrapper.{m['team']}_WB.instance_to_wrap",
            )
            x_pos = round(m["x"], 2)
            y_pos = round(m["y"], 2)
            f.write(f"{inst_path} {x_pos} {y_pos} N\n")

    print(f"Successfully wrote macro configuration to: {output_path}")


def plot_floorplan(
    placed_macros: list[dict],
    chip_w: float,
    chip_h: float,
    margin: float,
    save_path: str = "openlane/user_project_wrapper/floorplan.png",
):
    """Generate and display visual representation of chip macro layout."""
    fig, ax = plt.subplots(figsize=(10, 8))

    ax.add_patch(
        patches.Rectangle(
            (0, 0),
            chip_w,
            chip_h,
            linewidth=2,
            edgecolor="black",
            facecolor="#f0f0f0",
            label="Chip Boundary",
        )
    )

    ax.add_patch(
        patches.Rectangle(
            (margin, margin),
            chip_w - 2 * margin,
            chip_h - 2 * margin,
            linewidth=1,
            edgecolor="red",
            facecolor="none",
            linestyle="--",
            label="Placement Margin",
        )
    )

    colors = plt.cm.tab20.colors
    for i, m in enumerate(placed_macros):
        color = colors[i % len(colors)]
        rect = patches.Rectangle(
            (m["x"], m["y"]),
            m["width"],
            m["height"],
            linewidth=1.5,
            edgecolor="darkblue",
            facecolor=color,
            alpha=0.7,
        )
        ax.add_patch(rect)

        cx = m["x"] + m["width"] / 2
        cy = m["y"] + m["height"] / 2
        
        # Fallback labeling for non-team names
        team_num = re.sub(r"\D+", "", m["team"])
        label_text = team_num if team_num else m["team"]

        ax.text(
            cx,
            cy,
            label_text,
            color="black",
            weight="bold",
            fontsize=6,
            ha="center",
            va="center",
        )

    ax.set_xlim(-0.05 * chip_w, 1.05 * chip_w)
    ax.set_ylim(-0.05 * chip_h, 1.05 * chip_h)
    ax.set_aspect("equal")
    plt.xlabel("X Position (µm)")
    plt.ylabel("Y Position (µm)")
    plt.title("User Project Wrapper Macro Floorplan")
    plt.grid(True, linestyle=":", alpha=0.6)
    plt.legend(loc="upper right")

    os.makedirs(os.path.dirname(save_path), exist_ok=True)
    plt.savefig(save_path, dpi=300, bbox_inches="tight")
    print(f"Floorplan plot saved to: {save_path}")
    plt.show()


def main():
    parser = argparse.ArgumentParser(
        description="Automated OpenLane macro placement and macro.cfg generator/visualizer."
    )
    parser.add_argument(
        "--chip-width", type=float, default=2920.0, help="Total wrapper width (µm)"
    )
    parser.add_argument(
        "--chip-height", type=float, default=3520.0, help="Total wrapper height (µm)"
    )
    parser.add_argument(
        "--margin", type=float, default=200.0, help="Perimeter distance to chip edge (µm)"
    )
    parser.add_argument(
        "--spacing", type=float, default=150.0, help="Inter-macro distance (µm)"
    )
    parser.add_argument(
        "--base-dir", type=str, default="openlane", help="Path to openlane directory"
    )
    parser.add_argument(
        "--blackbox-json",
        type=str,
        default=None,
        help="Path to optional JSON file defining external IP blackboxes.",
    )
    parser.add_argument(
        "--from-cfg",
        nargs="?",
        const="openlane/user_project_wrapper/macro.cfg",
        default=None,
        help="Graph directly from an existing macro.cfg file without running auto-placement.",
    )

    args = parser.parse_args()

    # Load custom blackboxes from JSON CLI arg or fall back to internal defaults
    ip_blackboxes = DEFAULT_IP_BLACKBOXES
    # if args.blackbox-json and os.path.exists(args.blackbox-json):
    #     with open(args.blackbox-json, "r") as f:
    #         ip_blackboxes = json.load(f)

    macros_map = find_and_parse_macros(args.base_dir, blackboxes=ip_blackboxes)
    if not macros_map:
        print("No macros or IP blackboxes found.")
        return

    plot_file = os.path.join(args.base_dir, "user_project_wrapper", "floorplan.png")

    if args.from_cfg:
        print(f"Manual mode: Graphing floorplan from '{args.from_cfg}'...")
        placed = parse_macro_cfg(args.from_cfg, macros_map)
    else:
        print(f"Auto-placement mode: Placing {len(macros_map)} macros from top-left...")
        placed = pack_macros_top_left(
            macros_map,
            chip_w=args.chip_width,
            chip_h=args.chip_height,
            margin=args.margin,
            spacing=args.spacing,
        )

        cfg_file = os.path.join(args.base_dir, "user_project_wrapper", "macro.cfg")
        write_macro_cfg(placed, output_path=cfg_file)

    plot_floorplan(
        placed,
        chip_w=args.chip_width,
        chip_h=args.chip_height,
        margin=args.margin,
        save_path=plot_file,
    )


if __name__ == "__main__":
    main()