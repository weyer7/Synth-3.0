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

#!/usr/bin/env python3

import argparse
import glob
import json
import math
import os
import re
from dataclasses import dataclass
from typing import Optional

import matplotlib.patches as patches
import matplotlib.pyplot as plt


# ============================================================================
# Macro data model
# ============================================================================

@dataclass
class Macro:
    name: str
    width: float
    height: float
    instance_path: str
    config_path: Optional[str] = None
    source: str = "config"

    x: float = 0.0
    y: float = 0.0
    orientation: str = "N"

    halo_x: float = 0.0
    halo_y: float = 0.0

    def placed_width(self) -> float:
        if self.orientation in ("E", "W", "FE", "FW"):
            return self.height
        return self.width

    def placed_height(self) -> float:
        if self.orientation in ("E", "W", "FE", "FW"):
            return self.width
        return self.height

    def total_width(self) -> float:
        return self.placed_width() + 2.0 * self.halo_x

    def total_height(self) -> float:
        return self.placed_height() + 2.0 * self.halo_y

    def copy(self):
        return Macro(
            name=self.name,
            width=self.width,
            height=self.height,
            instance_path=self.instance_path,
            config_path=self.config_path,
            source=self.source,
            x=self.x,
            y=self.y,
            orientation=self.orientation,
            halo_x=self.halo_x,
            halo_y=self.halo_y,
        )


# ============================================================================
# Default external IP
# ============================================================================

DEFAULT_IP_BLACKBOXES = {
    "sram_ip": {
        "team": "N/A",
        "width": 720.0,
        "height": 920.0,
        "instance_path": "mprj.sram",
    }
}


# ============================================================================
# Geometry helpers
# ============================================================================

def parse_die_area(die_area_str: str) -> tuple[float, float]:

    tokens = [
        float(v)
        for v in str(die_area_str).strip().split()
    ]

    if len(tokens) != 4:
        raise ValueError(
            f"Invalid DIE_AREA '{die_area_str}'"
        )

    x1, y1, x2, y2 = tokens

    width = abs(x2 - x1)
    height = abs(y2 - y1)

    if width <= 0 or height <= 0:
        raise ValueError(
            f"Invalid DIE_AREA dimensions: "
            f"{width} x {height}"
        )

    return width, height


def snap(value: float, grid: float) -> float:

    if grid <= 0:
        return value

    return round(value / grid) * grid


def rectangles_overlap(a: Macro, b: Macro) -> bool:

    return not (
        a.x + a.total_width() <= b.x
        or b.x + b.total_width() <= a.x
        or a.y + a.total_height() <= b.y
        or b.y + b.total_height() <= a.y
    )


# ============================================================================
# Macro discovery
# ============================================================================

def find_and_parse_macros(
    base_path: str = "openlane",
    blackboxes: Optional[dict] = None,
) -> dict[str, Macro]:

    config_paths = glob.glob(
        os.path.join(
            base_path,
            "team_*",
            "config.json",
        )
    )

    macros = {}

    for path in sorted(config_paths):

        team_dir = os.path.basename(
            os.path.dirname(path)
        )

        try:
            with open(path, "r") as f:
                data = json.load(f)
        except (OSError, json.JSONDecodeError) as e:
            print(
                f"WARNING: Cannot parse {path}: {e}"
            )
            continue

        if "DIE_AREA" not in data:
            print(
                f"WARNING: DIE_AREA missing in {path}"
            )
            continue

        try:
            width, height = parse_die_area(
                data["DIE_AREA"]
            )
        except ValueError as e:
            print(f"WARNING: {e}")
            continue

        instance_path = (
            f"mprj.{team_dir}_Wrapper"
        )

        macros[team_dir] = Macro(
            name=team_dir,
            width=width,
            height=height,
            instance_path=instance_path,
            config_path=path,
            source="config",
        )

    if blackboxes:

        for name, bbox in blackboxes.items():

            if (
                "width" not in bbox
                or "height" not in bbox
            ):
                print(
                    f"WARNING: blackbox '{name}' "
                    "missing dimensions"
                )
                continue

            macros[name] = Macro(
                name=name,
                width=float(bbox["width"]),
                height=float(bbox["height"]),
                instance_path=bbox.get(
                    "instance_path",
                    f"mprj.{name}_inst",
                ),
                source="blackbox",
            )

    return macros


# ============================================================================
# LEF dimensions
# ============================================================================

def parse_lef_macros(
    lef_path: str,
) -> dict[str, tuple[float, float]]:

    results = {}

    with open(
        lef_path,
        "r",
        errors="ignore",
    ) as f:
        text = f.read()

    pattern = re.compile(
        r"\bMACRO\s+(\S+)"
        r".*?"
        r"\bSIZE\s+([0-9.+-]+)\s+BY\s+"
        r"([0-9.+-]+)\s*;",
        re.IGNORECASE | re.DOTALL,
    )

    for match in pattern.finditer(text):

        name = match.group(1)
        width = float(match.group(2))
        height = float(match.group(3))

        results[name] = (width, height)

    return results


def apply_lef_dimensions(
    macros: dict[str, Macro],
    lef_files: list[str],
):

    dimensions = {}

    for lef in lef_files:

        try:
            dimensions.update(
                parse_lef_macros(lef)
            )
        except Exception as e:
            print(
                f"WARNING: Could not parse LEF "
                f"{lef}: {e}"
            )

    for macro in macros.values():

        for candidate in (
            macro.name,
            macro.name.upper(),
            macro.name.lower(),
        ):

            if candidate in dimensions:

                old_w = macro.width
                old_h = macro.height

                macro.width, macro.height = (
                    dimensions[candidate]
                )

                print(
                    f"LEF dimensions: {macro.name}: "
                    f"{old_w:.2f}x{old_h:.2f} -> "
                    f"{macro.width:.2f}x"
                    f"{macro.height:.2f}"
                )

                break


# ============================================================================
# Sorting strategies
# ============================================================================

def candidate_sort_orders(
    macros: list[Macro],
) -> list[list[Macro]]:

    return [
        sorted(
            macros,
            key=lambda m: m.height,
            reverse=True,
        ),

        sorted(
            macros,
            key=lambda m: m.width,
            reverse=True,
        ),

        sorted(
            macros,
            key=lambda m: m.width * m.height,
            reverse=True,
        ),

        sorted(
            macros,
            key=lambda m: max(
                m.width,
                m.height,
            ),
            reverse=True,
        ),

        sorted(
            macros,
            key=lambda m:
                max(m.width, m.height)
                / min(m.width, m.height),
            reverse=True,
        ),
    ]


# ============================================================================
# Compact placement
# ============================================================================

def shelf_pack(
    ordered_macros: list[Macro],
    chip_w: float,
    chip_h: float,
    margin_west: float,
    margin_east: float,
    margin_south: float,
    margin_north: float,
    spacing: float,
    grid: float,
) -> list[Macro]:

    placed = []

    curr_x = margin_west
    curr_y = margin_south
    row_height = 0.0

    max_x = chip_w - margin_east
    max_y = chip_h - margin_north

    for source in ordered_macros:

        m = source.copy()

        w = m.total_width()
        h = m.total_height()

        if (
            w > chip_w
            - margin_west
            - margin_east
        ):
            raise RuntimeError(
                f"{m.name} is too wide for "
                "the legal placement area"
            )

        if (
            h > chip_h
            - margin_south
            - margin_north
        ):
            raise RuntimeError(
                f"{m.name} is too tall for "
                "the legal placement area"
            )

        if curr_x + w > max_x:

            curr_x = margin_west

            curr_y += (
                row_height
                + spacing
            )

            row_height = 0.0

        if curr_y + h > max_y:
            raise RuntimeError(
                f"Could not fit all macros "
                f"while placing {m.name}"
            )

        m.x = snap(
            curr_x + m.halo_x,
            grid,
        )

        m.y = snap(
            curr_y + m.halo_y,
            grid,
        )

        placed.append(m)

        curr_x += w + spacing

        row_height = max(
            row_height,
            h,
        )

    return placed


# ============================================================================
# Skyline placement
# ============================================================================

def skyline_pack(
    macros: list[Macro],
    chip_w: float,
    chip_h: float,
    margin_west: float,
    margin_east: float,
    margin_south: float,
    margin_north: float,
    spacing: float,
    grid: float,
) -> list[Macro]:

    placed = []

    max_x = chip_w - margin_east
    max_y = chip_h - margin_north

    for source in macros:

        m = source.copy()

        w = m.total_width()
        h = m.total_height()

        candidate_x = {margin_west}

        for p in placed:
            candidate_x.add(
                p.x
                + p.total_width()
                + spacing
            )

        best = None

        for x in sorted(candidate_x):

            x = snap(x, grid)

            if x + w > max_x:
                continue

            y = margin_south

            while True:

                changed = False

                test = m.copy()
                test.x = x
                test.y = y

                for p in placed:

                    if rectangles_overlap(
                        test,
                        p,
                    ):

                        new_y = (
                            p.y
                            + p.total_height()
                            + spacing
                        )

                        if new_y > y:

                            y = new_y
                            changed = True

                if not changed:
                    break

            if y + h > max_y:
                continue

            candidate = (y, x)

            if (
                best is None
                or candidate < best[0]
            ):
                best = (
                    candidate,
                    x,
                    y,
                )

        if best is None:
            raise RuntimeError(
                f"Skyline packing failed "
                f"for {m.name}"
            )

        _, x, y = best

        m.x = snap(
            x + m.halo_x,
            grid,
        )

        m.y = snap(
            y + m.halo_y,
            grid,
        )

        placed.append(m)

    return placed


# ============================================================================
# Placement density
# ============================================================================

def placement_bbox(
    placed: list[Macro],
):

    if not placed:
        return 0, 0, 0, 0

    min_x = min(
        m.x - m.halo_x
        for m in placed
    )

    min_y = min(
        m.y - m.halo_y
        for m in placed
    )

    max_x = max(
        m.x
        + m.placed_width()
        + m.halo_x
        for m in placed
    )

    max_y = max(
        m.y
        + m.placed_height()
        + m.halo_y
        for m in placed
    )

    return (
        min_x,
        min_y,
        max_x,
        max_y,
    )


def macro_area(
    placed: list[Macro],
) -> float:

    return sum(
        m.placed_width()
        * m.placed_height()
        for m in placed
    )


def density_of(
    placed: list[Macro],
) -> float:

    if not placed:
        return 0.0

    x1, y1, x2, y2 = placement_bbox(
        placed
    )

    bbox_area = (
        (x2 - x1)
        * (y2 - y1)
    )

    if bbox_area <= 0:
        return 1.0

    return (
        macro_area(placed)
        / bbox_area
    )


def spread_placement(
    compact: list[Macro],
    chip_w: float,
    chip_h: float,
    margin_west: float,
    margin_east: float,
    margin_south: float,
    margin_north: float,
    target_density: float,
    grid: float,
) -> list[Macro]:
    """
    Expand a compact placement toward the requested density.

    The compact placement establishes the topology. We then scale
    macro coordinates around the placement centroid.

    This preserves relative macro ordering while using available
    floorplan area instead of artificially adding spacing to the
    packing algorithm.

    target_density = 1.0:
        essentially compact placement.

    target_density = 0.5:
        attempt to use approximately twice the compact bounding area.

    The result is always clipped by the legal floorplan boundaries.
    """

    if not compact:
        return []

    target_density = max(
        0.05,
        min(1.0, target_density),
    )

    result = [
        m.copy()
        for m in compact
    ]

    # A density target implies an approximate area scaling.
    #
    # Since area scales as scale^2:
    #
    #       scale = sqrt(1 / density)
    #
    scale = math.sqrt(
        1.0 / target_density
    )

    x1, y1, x2, y2 = placement_bbox(
        result
    )

    bbox_w = x2 - x1
    bbox_h = y2 - y1

    if bbox_w <= 0 or bbox_h <= 0:
        return result

    # Legal region.
    legal_x1 = margin_west
    legal_y1 = margin_south

    legal_x2 = chip_w - margin_east
    legal_y2 = chip_h - margin_north

    legal_w = legal_x2 - legal_x1
    legal_h = legal_y2 - legal_y1

    # Never expand beyond the available floorplan.
    max_scale_x = (
        legal_w / bbox_w
    )

    max_scale_y = (
        legal_h / bbox_h
    )

    scale = min(
        scale,
        max_scale_x,
        max_scale_y,
    )

    if scale <= 1.0:
        return result

    # Expand around the center of the compact placement.
    cx = (x1 + x2) / 2.0
    cy = (y1 + y2) / 2.0

    for m in result:

        old_x = m.x
        old_y = m.y

        new_x = (
            cx
            + (old_x - cx)
            * scale
        )

        new_y = (
            cy
            + (old_y - cy)
            * scale
        )

        m.x = snap(
            new_x,
            grid,
        )

        m.y = snap(
            new_y,
            grid,
        )

    # ------------------------------------------------------------
    # Recenter if grid rounding moved the placement.
    # ------------------------------------------------------------

    bx1, by1, bx2, by2 = placement_bbox(
        result
    )

    dx = 0.0
    dy = 0.0

    if bx1 < legal_x1:
        dx = legal_x1 - bx1

    if bx2 > legal_x2:
        dx = legal_x2 - bx2

    if by1 < legal_y1:
        dy = legal_y1 - by1

    if by2 > legal_y2:
        dy = legal_y2 - by2

    for m in result:

        m.x = snap(
            m.x + dx,
            grid,
        )

        m.y = snap(
            m.y + dy,
            grid,
        )

    return result


# ============================================================================
# Placement scoring
# ============================================================================

def placement_score(
    placed: list[Macro],
    chip_w: float,
    chip_h: float,
) -> float:

    if not placed:
        return float("inf")

    x1, y1, x2, y2 = placement_bbox(
        placed
    )

    bbox_w = x2 - x1
    bbox_h = y2 - y1

    bbox_area = bbox_w * bbox_h
    chip_area = chip_w * chip_h

    utilization = (
        bbox_area / chip_area
    )

    aspect = max(
        bbox_w / bbox_h,
        bbox_h / bbox_w,
    )

    aspect_penalty = (
        max(0.0, aspect - 1.5)
        * 0.10
    )

    return (
        utilization
        + aspect_penalty
    )


# ============================================================================
# Validation
# ============================================================================

def validate_placement(
    placed: list[Macro],
    chip_w: float,
    chip_h: float,
    margin_west: float,
    margin_east: float,
    margin_south: float,
    margin_north: float,
):

    errors = []

    seen = set()

    for m in placed:

        if m.instance_path in seen:
            errors.append(
                f"Duplicate instance: "
                f"{m.instance_path}"
            )

        seen.add(m.instance_path)

        left = m.x - m.halo_x
        bottom = m.y - m.halo_y

        right = (
            m.x
            + m.placed_width()
            + m.halo_x
        )

        top = (
            m.y
            + m.placed_height()
            + m.halo_y
        )

        if left < margin_west - 1e-6:
            errors.append(
                f"{m.name}: west margin violation"
            )

        if bottom < margin_south - 1e-6:
            errors.append(
                f"{m.name}: south margin violation"
            )

        if right > chip_w - margin_east + 1e-6:
            errors.append(
                f"{m.name}: east margin violation"
            )

        if top > chip_h - margin_north + 1e-6:
            errors.append(
                f"{m.name}: north margin violation"
            )

    for i in range(len(placed)):

        for j in range(i + 1, len(placed)):

            if rectangles_overlap(
                placed[i],
                placed[j],
            ):

                errors.append(
                    "OVERLAP: "
                    f"{placed[i].name} <-> "
                    f"{placed[j].name}"
                )

    if errors:

        raise RuntimeError(
            "Placement validation failed:\n"
            + "\n".join(
                f"  {e}"
                for e in errors
            )
        )


# ============================================================================
# macro.cfg
# ============================================================================

def parse_macro_cfg(
    cfg_path: str,
    macros_map: dict[str, Macro],
) -> list[Macro]:

    if not os.path.exists(cfg_path):
        raise FileNotFoundError(
            cfg_path
        )

    placed = []

    with open(cfg_path, "r") as f:

        for line in f:

            line = line.strip()

            if (
                not line
                or line.startswith("#")
            ):
                continue

            tokens = line.split()

            if len(tokens) < 3:
                continue

            instance = tokens[0]
            x = float(tokens[1])
            y = float(tokens[2])

            orientation = (
                tokens[3]
                if len(tokens) >= 4
                else "N"
            )

            macro = None

            for candidate in macros_map.values():

                if (
                    candidate.instance_path
                    == instance
                ):
                    macro = candidate
                    break

            if macro is None:

                match = re.search(
                    r"(team_[A-Za-z0-9_]+)",
                    instance,
                )

                if match:
                    macro = macros_map.get(
                        match.group(1)
                    )

            if macro is None:
                print(
                    f"WARNING: Unknown instance "
                    f"{instance}"
                )
                continue

            m = macro.copy()

            m.x = x
            m.y = y
            m.orientation = orientation
            m.instance_path = instance

            placed.append(m)

    return placed


def write_macro_cfg(
    placed: list[Macro],
    output_path: str,
):

    os.makedirs(
        os.path.dirname(output_path)
        or ".",
        exist_ok=True,
    )

    with open(output_path, "w") as f:

        f.write(
            "# Auto-generated macro placement\n"
        )
        f.write(
            "# instance_path x y orientation\n"
        )

        for m in placed:

            f.write(
                f"{m.instance_path} "
                f"{m.x:.2f} "
                f"{m.y:.2f} "
                f"{m.orientation}\n"
            )

    print(
        f"Wrote macro configuration: "
        f"{output_path}"
    )


# ============================================================================
# Automatic placement
# ============================================================================

def auto_place(
    macros_map: dict[str, Macro],
    chip_w: float,
    chip_h: float,
    margin_west: float,
    margin_east: float,
    margin_south: float,
    margin_north: float,
    spacing: float,
    density: float,
    grid: float,
) -> list[Macro]:

    macros = list(
        macros_map.values()
    )

    candidates = []

    # ------------------------------------------------------------
    # Generate compact candidates.
    # ------------------------------------------------------------

    for order in candidate_sort_orders(
        macros
    ):

        for algorithm in (
            shelf_pack,
            skyline_pack,
        ):

            try:

                result = algorithm(
                    order,
                    chip_w,
                    chip_h,
                    margin_west,
                    margin_east,
                    margin_south,
                    margin_north,
                    spacing,
                    grid,
                )

                validate_placement(
                    result,
                    chip_w,
                    chip_h,
                    margin_west,
                    margin_east,
                    margin_south,
                    margin_north,
                )

                candidates.append(result)

            except RuntimeError:
                pass

    if not candidates:
        raise RuntimeError(
            "No legal compact placement "
            "could be found."
        )

    # Pick best compact topology.
    candidates.sort(
        key=lambda p: placement_score(
            p,
            chip_w,
            chip_h,
        )
    )

    compact = candidates[0]

    compact_density = density_of(
        compact
    )

    print(
        f"Generated {len(candidates)} "
        "compact candidates."
    )

    print(
        f"Compact bounding-box density: "
        f"{compact_density:.3f}"
    )

    # ------------------------------------------------------------
    # Expand according to requested density.
    # ------------------------------------------------------------

    result = spread_placement(
        compact,
        chip_w,
        chip_h,
        margin_west,
        margin_east,
        margin_south,
        margin_north,
        density,
        grid,
    )

    validate_placement(
        result,
        chip_w,
        chip_h,
        margin_west,
        margin_east,
        margin_south,
        margin_north,
    )

    final_density = density_of(
        result
    )

    print(
        f"Requested placement density: "
        f"{density:.3f}"
    )

    print(
        f"Final bounding-box density: "
        f"{final_density:.3f}"
    )

    return result


# ============================================================================
# Plot
# ============================================================================

def plot_floorplan(
    placed: list[Macro],
    chip_w: float,
    chip_h: float,
    margin_west: float,
    margin_east: float,
    margin_south: float,
    margin_north: float,
    save_path: str,
):

    fig, ax = plt.subplots(
        figsize=(12, 9)
    )

    # Chip boundary
    ax.add_patch(
        patches.Rectangle(
            (0, 0),
            chip_w,
            chip_h,
            linewidth=2,
            edgecolor="black",
            facecolor="none",
        )
    )

    # Legal placement region
    ax.add_patch(
        patches.Rectangle(
            (
                margin_west,
                margin_south,
            ),
            chip_w
            - margin_west
            - margin_east,
            chip_h
            - margin_south
            - margin_north,
            linewidth=1,
            edgecolor="red",
            facecolor="none",
            linestyle="--",
        )
    )

    for m in placed:

        # Halo
        if (
            m.halo_x > 0
            or m.halo_y > 0
        ):

            ax.add_patch(
                patches.Rectangle(
                    (
                        m.x - m.halo_x,
                        m.y - m.halo_y,
                    ),
                    m.placed_width()
                    + 2 * m.halo_x,
                    m.placed_height()
                    + 2 * m.halo_y,
                    linewidth=0.8,
                    edgecolor="orange",
                    facecolor="none",
                    linestyle=":",
                )
            )

        # Macro
        ax.add_patch(
            patches.Rectangle(
                (m.x, m.y),
                m.placed_width(),
                m.placed_height(),
                linewidth=1.5,
                edgecolor="black",
                facecolor="lightgray",
                alpha=0.8,
            )
        )

        cx = (
            m.x
            + m.placed_width() / 2
        )

        cy = (
            m.y
            + m.placed_height() / 2
        )

        ax.text(
            cx,
            cy,
            m.name,
            fontsize=7,
            ha="center",
            va="center",
            weight="bold",
        )

    ax.set_xlim(
        -0.03 * chip_w,
        1.03 * chip_w,
    )

    ax.set_ylim(
        -0.03 * chip_h,
        1.03 * chip_h,
    )

    ax.set_aspect("equal")

    ax.set_xlabel(
        "X Position (µm)"
    )

    ax.set_ylabel(
        "Y Position (µm)"
    )

    ax.set_title(
        "NEBULA Macro Placement"
    )

    ax.grid(
        True,
        linestyle=":",
        alpha=0.4,
    )

    os.makedirs(
        os.path.dirname(save_path)
        or ".",
        exist_ok=True,
    )

    plt.savefig(
        save_path,
        dpi=300,
        bbox_inches="tight",
    )

    print(
        f"Floorplan saved: {save_path}"
    )

    plt.show()


# ============================================================================
# Report
# ============================================================================

def print_report(
    placed: list[Macro],
    chip_w: float,
    chip_h: float,
    density: float,
):

    if not placed:
        return

    x1, y1, x2, y2 = placement_bbox(
        placed
    )

    bbox_w = x2 - x1
    bbox_h = y2 - y1

    chip_area = (
        chip_w * chip_h
    )

    area = macro_area(
        placed
    )

    print()
    print("=" * 72)
    print("MACRO PLACEMENT REPORT")
    print("=" * 72)

    print(
        f"Macros:                  {len(placed)}"
    )

    print(
        f"Chip:                    "
        f"{chip_w:.1f} × {chip_h:.1f} µm"
    )

    print(
        f"Macro bounding box:      "
        f"{bbox_w:.1f} × {bbox_h:.1f} µm"
    )

    print(
        f"Macro area:              "
        f"{area:,.0f} µm²"
    )

    print(
        f"Chip macro utilization:  "
        f"{100 * area / chip_area:.2f}%"
    )

    print(
        f"BBox density:            "
        f"{100 * density_of(placed):.2f}%"
    )

    print(
        f"Requested density:       "
        f"{100 * density:.1f}%"
    )

    print()

    print(
        f"{'MACRO':<18}"
        f"{'X':>10}"
        f"{'Y':>10}"
        f"{'W':>10}"
        f"{'H':>10}"
        f"{'ORIENT':>8}"
    )

    print("-" * 72)

    for m in placed:

        print(
            f"{m.name:<18}"
            f"{m.x:>10.2f}"
            f"{m.y:>10.2f}"
            f"{m.placed_width():>10.2f}"
            f"{m.placed_height():>10.2f}"
            f"{m.orientation:>8}"
        )

    print("=" * 72)
    print()


# ============================================================================
# Main
# ============================================================================

def main():

    parser = argparse.ArgumentParser(
        description=(
            "NEBULA/OpenLane macro placement "
            "and floorplan visualization utility."
        )
    )

    parser.add_argument(
        "--chip-width",
        type=float,
        default=2920.0,
    )

    parser.add_argument(
        "--chip-height",
        type=float,
        default=3520.0,
    )

    # ------------------------------------------------------------
    # Independent borders
    # ------------------------------------------------------------

    parser.add_argument(
        "--margin",
        type=float,
        default=200.0,
        help=(
            "Default margin for all four chip borders."
        ),
    )

    parser.add_argument(
        "--margin-south",
        type=float,
        default=None,
        help=(
            "Override south/bottom margin."
        ),
    )

    parser.add_argument(
        "--margin-north",
        type=float,
        default=None,
        help=(
            "Override north/top margin."
        ),
    )

    parser.add_argument(
        "--margin-east",
        type=float,
        default=None,
        help=(
            "Override east/right margin."
        ),
    )

    parser.add_argument(
        "--margin-west",
        type=float,
        default=None,
        help=(
            "Override west/left margin."
        ),
    )

    # ------------------------------------------------------------
    # Packing
    # ------------------------------------------------------------

    parser.add_argument(
        "--spacing",
        type=float,
        default=50.0,
        help=(
            "Minimum spacing used when compact packing "
            "is required."
        ),
    )

    parser.add_argument(
        "--density",
        type=float,
        default=0.75,
        help=(
            "Target macro bounding-box density, "
            "0.05 to 1.0. Lower values spread macros "
            "out when space permits."
        ),
    )

    parser.add_argument(
        "--halo",
        type=float,
        default=0.0,
        help=(
            "Routing halo around every macro."
        ),
    )

    parser.add_argument(
        "--grid",
        type=float,
        default=5.0,
        help=(
            "Placement grid in µm."
        ),
    )

    # ------------------------------------------------------------
    # Input/output
    # ------------------------------------------------------------

    parser.add_argument(
        "--base-dir",
        type=str,
        default="openlane",
    )

    parser.add_argument(
        "--blackbox-json",
        type=str,
        default=None,
    )

    parser.add_argument(
        "--lef",
        action="append",
        default=[],
    )

    parser.add_argument(
        "--from-cfg",
        nargs="?",
        const=(
            "openlane/user_project_wrapper/"
            "macro.cfg"
        ),
        default=None,
    )

    parser.add_argument(
        "--output",
        type=str,
        default=None,
    )

    parser.add_argument(
        "--plot",
        type=str,
        default=None,
    )

    parser.add_argument(
        "--no-show",
        action="store_true",
    )

    args = parser.parse_args()

    # ------------------------------------------------------------
    # Validate density
    # ------------------------------------------------------------

    if not 0.05 <= args.density <= 1.0:
        parser.error(
            "--density must be between "
            "0.05 and 1.0"
        )

    # ------------------------------------------------------------
    # Resolve margins
    # ------------------------------------------------------------

    margin_south = (
        args.margin
        if args.margin_south is None
        else args.margin_south
    )

    margin_north = (
        args.margin
        if args.margin_north is None
        else args.margin_north
    )

    margin_east = (
        args.margin
        if args.margin_east is None
        else args.margin_east
    )

    margin_west = (
        args.margin
        if args.margin_west is None
        else args.margin_west
    )

    for name, value in (
        ("south", margin_south),
        ("north", margin_north),
        ("east", margin_east),
        ("west", margin_west),
    ):

        if value < 0:
            parser.error(
                f"--margin-{name} cannot be negative"
            )

    # ------------------------------------------------------------
    # Blackboxes
    # ------------------------------------------------------------

    blackboxes = dict(
        DEFAULT_IP_BLACKBOXES
    )

    if args.blackbox_json:

        with open(
            args.blackbox_json,
            "r",
        ) as f:
            blackboxes.update(
                json.load(f)
            )

    # ------------------------------------------------------------
    # Discover macros
    # ------------------------------------------------------------

    macros_map = find_and_parse_macros(
        args.base_dir,
        blackboxes,
    )

    if not macros_map:
        print(
            "ERROR: No macros found."
        )
        return 1

    # ------------------------------------------------------------
    # Optional LEF dimensions
    # ------------------------------------------------------------

    if args.lef:

        apply_lef_dimensions(
            macros_map,
            args.lef,
        )

    # ------------------------------------------------------------
    # Apply halos
    # ------------------------------------------------------------

    for m in macros_map.values():

        m.halo_x = args.halo
        m.halo_y = args.halo

    # ------------------------------------------------------------
    # Existing macro.cfg
    # ------------------------------------------------------------

    if args.from_cfg:

        print(
            f"Reading existing placement: "
            f"{args.from_cfg}"
        )

        placed = parse_macro_cfg(
            args.from_cfg,
            macros_map,
        )

        validate_placement(
            placed,
            args.chip_width,
            args.chip_height,
            margin_west,
            margin_east,
            margin_south,
            margin_north,
        )

    # ------------------------------------------------------------
    # Automatic placement
    # ------------------------------------------------------------

    else:

        print(
            f"Automatically placing "
            f"{len(macros_map)} macros..."
        )

        print(
            f"Margins: "
            f"W={margin_west:.1f}, "
            f"E={margin_east:.1f}, "
            f"S={margin_south:.1f}, "
            f"N={margin_north:.1f} µm"
        )

        print(
            f"Target density: "
            f"{100 * args.density:.1f}%"
        )

        placed = auto_place(
            macros_map,
            args.chip_width,
            args.chip_height,
            margin_west,
            margin_east,
            margin_south,
            margin_north,
            args.spacing,
            args.density,
            args.grid,
        )

        output_cfg = args.output

        if output_cfg is None:
            output_cfg = os.path.join(
                args.base_dir,
                "user_project_wrapper",
                "macro.cfg",
            )

        write_macro_cfg(
            placed,
            output_cfg,
        )

    # ------------------------------------------------------------
    # Report
    # ------------------------------------------------------------

    print_report(
        placed,
        args.chip_width,
        args.chip_height,
        args.density,
    )

    # ------------------------------------------------------------
    # Plot
    # ------------------------------------------------------------

    plot_file = args.plot

    if plot_file is None:

        plot_file = os.path.join(
            args.base_dir,
            "user_project_wrapper",
            "floorplan.png",
        )

    if args.no_show:
        plt.ioff()

    plot_floorplan(
        placed,
        args.chip_width,
        args.chip_height,
        margin_west,
        margin_east,
        margin_south,
        margin_north,
        plot_file,
    )

    if args.no_show:
        plt.close("all")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())