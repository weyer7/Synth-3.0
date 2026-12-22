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
import random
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
    """Test overlap using the actual halo-expanded macro boundaries."""
    return not (
        a.x + a.placed_width() + a.halo_x <= b.x - b.halo_x
        or b.x + b.placed_width() + b.halo_x <= a.x - a.halo_x
        or a.y + a.placed_height() + a.halo_y <= b.y - b.halo_y
        or b.y + b.placed_height() + b.halo_y <= a.y - a.halo_y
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
# Search-based rectangle packing
# ============================================================================

def snap_up(value: float, grid: float) -> float:
    """Round upward so snapping can never violate a minimum clearance."""
    return value if grid <= 0 else math.ceil((value - 1e-9) / grid) * grid

def candidate_sort_orders(macros: list[Macro]) -> list[list[Macro]]:
    """Useful deterministic starting orders for the permutation search."""
    keys = [
        (lambda m: m.width * m.height, True),
        (lambda m: max(m.width, m.height), True),
        (lambda m: m.height, True),
        (lambda m: m.width, True),
        (lambda m: m.width + m.height, True),
        (lambda m: max(m.width, m.height) / min(m.width, m.height), True),
        (lambda m: m.width * m.height, False),
        (lambda m: max(m.width, m.height), False),
    ]
    orders, seen = [], set()
    for key, reverse in keys:
        order = sorted(macros, key=lambda m: (key(m), m.name), reverse=reverse)
        signature = tuple(m.name for m in order)
        if signature not in seen:
            seen.add(signature)
            orders.append(order)
    return orders

def _has_clearance(m: Macro, other: Macro, spacing: float) -> bool:
    """True when two halo-expanded macros are separated by the required gap."""
    ml, mb = m.x - m.halo_x, m.y - m.halo_y
    mr = m.x + m.placed_width() + m.halo_x
    mt = m.y + m.placed_height() + m.halo_y
    ol, ob = other.x - other.halo_x, other.y - other.halo_y
    or_, ot = other.x + other.placed_width() + other.halo_x, other.y + other.placed_height() + other.halo_y
    return (mr + spacing <= ol or or_ + spacing <= ml
            or mt + spacing <= ob or ot + spacing <= mb)


def rectangle_gap(a: Macro, b: Macro) -> float:
    """Euclidean edge-to-edge distance between halo-expanded macro boxes."""
    al, ab = a.x - a.halo_x, a.y - a.halo_y
    ar, at = a.x + a.placed_width() + a.halo_x, a.y + a.placed_height() + a.halo_y
    bl, bb = b.x - b.halo_x, b.y - b.halo_y
    br, bt = b.x + b.placed_width() + b.halo_x, b.y + b.placed_height() + b.halo_y
    dx = max(bl - ar, al - br, 0.0)
    dy = max(bb - at, ab - bt, 0.0)
    return math.hypot(dx, dy)

def bottom_left_pack(
    ordered: list[Macro], chip_w: float, chip_h: float,
    margin_west: float, margin_east: float,
    margin_south: float, margin_north: float,
    spacing: float, grid: float, allow_rotation: bool = False,
    mode: str = "area",
) -> list[Macro]:
    """Place each macro at the best legal edge-aligned position.
    Unlike shelf/skyline packing, candidates include positions on either side
    of every placed macro, so the search can fill holes and interlock shapes.
    """
    placed = []
    max_x, max_y = chip_w - margin_east, chip_h - margin_north
    for source in ordered:
        best, best_key = None, None
        orientations = ["N"]
        if allow_rotation and not math.isclose(source.width, source.height):
            orientations.append("E")
        for orient in orientations:
            m = source.copy()
            m.orientation = orient
            xs = {snap_up(margin_west + m.halo_x, grid)}
            ys = {snap_up(margin_south + m.halo_y, grid)}
            for p in placed:
                xs.add(snap_up(p.x + p.placed_width() + p.halo_x + spacing + m.halo_x, grid))
                xs.add(snap_up(p.x - p.halo_x - spacing - m.placed_width() - m.halo_x, grid))
                ys.add(snap_up(p.y + p.placed_height() + p.halo_y + spacing + m.halo_y, grid))
                ys.add(snap_up(p.y - p.halo_y - spacing - m.placed_height() - m.halo_y, grid))
            for x in xs:
                if x - m.halo_x < margin_west - 1e-7 or x + m.placed_width() + m.halo_x > max_x + 1e-7:
                    continue
                for y in ys:
                    if y - m.halo_y < margin_south - 1e-7 or y + m.placed_height() + m.halo_y > max_y + 1e-7:
                        continue
                    m.x, m.y = x, y
                    if not all(_has_clearance(m, p, spacing) for p in placed):
                        continue
                    trial = placed + [m]
                    score = placement_score(trial, chip_w, chip_h)
                    key = ((y, x, score) if mode == "bottom-left"
                           else (score, y, x))
                    if best_key is None or key < best_key:
                        best, best_key = m.copy(), key
        if best is None:
            raise RuntimeError(f"Packing failed for {source.name}")
        placed.append(best)
    return placed

def _mutate_order(order: list[Macro], rng: random.Random) -> list[Macro]:
    """Swap, insert, or reverse a short sequence in a candidate order."""
    result = order[:]
    if len(result) < 2:
        return result
    i, j = sorted(rng.sample(range(len(result)), 2))
    op = rng.randrange(3)
    if op == 0:
        result[i], result[j] = result[j], result[i]
    elif op == 1:
        item = result.pop(i)
        result.insert(j, item)
    else:
        result[i:j + 1] = reversed(result[i:j + 1])
    return result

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

def _position_limits(
    m: Macro, chip_w: float, chip_h: float,
    margin_west: float, margin_east: float,
    margin_south: float, margin_north: float, grid: float,
) -> tuple[float, float, float, float]:
    """Return grid-aligned legal lower-left coordinate limits for a macro."""
    x0, x1 = margin_west + m.halo_x, chip_w - margin_east - m.halo_x - m.placed_width()
    y0, y1 = margin_south + m.halo_y, chip_h - margin_north - m.halo_y - m.placed_height()
    if grid > 0:
        x0, y0 = snap_up(x0, grid), snap_up(y0, grid)
        x1, y1 = math.floor((x1 + 1e-9) / grid) * grid, math.floor((y1 + 1e-9) / grid) * grid
    return x0, x1, y0, y1


def _spread_score(
    placed: list[Macro], legal_w: float, legal_h: float, spread: float,
) -> tuple[float, ...]:
    """Return the sorted pairwise gaps, smallest first.

    Comparing this tuple lexicographically implements max-min dispersion:
    maximize the closest pair first, then the second-closest pair, and so on.
    The optional compactness preference is deliberately only a final tie-break.
    """
    gaps = sorted(
        rectangle_gap(a, b)
        for i, a in enumerate(placed)
        for b in placed[i + 1:]
    )
    # Round away insignificant floating-point noise without masking grid moves.
    key = tuple(round(gap, 6) for gap in gaps)
    if spread < 1.0 and placed:
        x1, y1, x2, y2 = placement_bbox(placed)
        legal_area = max(legal_w * legal_h, 1e-9)
        compactness_penalty = (1.0 - spread) * (x2 - x1) * (y2 - y1) / legal_area
        key += (-compactness_penalty,)
    return key


def _lexicographic_delta(
    old: tuple[float, ...], new: tuple[float, ...], pair_count: int,
    diagonal: float,
) -> float:
    """Return the normalized change at the first differing objective level."""
    for index, (before, after) in enumerate(zip(old, new)):
        delta = after - before
        if abs(delta) > 1e-9:
            # Pairwise gaps are normalized to keep annealing scale die-size
            # independent. The final compactness tie-break is already unitless.
            return delta / diagonal if index < pair_count else delta
    return 0.0


def spread_placement(
    compact: list[Macro], chip_w: float, chip_h: float,
    margin_west: float, margin_east: float,
    margin_south: float, margin_north: float,
    spacing: float, spread: float, grid: float, iterations: int = 0,
    rng: Optional[random.Random] = None,
) -> list[Macro]:
    """Maximize the minimum pairwise edge gap, then the next-smallest gap.

    The full sorted list of pairwise gaps is the objective, so a move that
    improves the closest pair always outranks improvements to already-distant
    pairs. Halo-expanded geometry and the configured clearance remain hard
    constraints throughout the search.
    """
    if not compact:
        return []
    spread = max(0.05, min(1.0, spread))
    rng = rng or random.Random(0)
    result = [m.copy() for m in compact]
    legal_w = chip_w - margin_west - margin_east
    legal_h = chip_h - margin_south - margin_north

    if len(result) == 1:
        m = result[0]
        x0, x1, y0, y1 = _position_limits(
            m, chip_w, chip_h, margin_west, margin_east,
            margin_south, margin_north, grid,
        )
        m.x = snap((x0 + x1) / 2, grid)
        m.y = snap((y0 + y1) / 2, grid)
        return result

    # With two macros, the farthest pair of legal corners is the exact
    # max-min solution; avoid relying on stochastic search for this case.
    if len(result) == 2:
        a, b = result
        ax0, ax1, ay0, ay1 = _position_limits(
            a, chip_w, chip_h, margin_west, margin_east,
            margin_south, margin_north, grid,
        )
        bx0, bx1, by0, by1 = _position_limits(
            b, chip_w, chip_h, margin_west, margin_east,
            margin_south, margin_north, grid,
        )
        best, best_key = None, None
        for ap in ((ax0, ay0), (ax0, ay1), (ax1, ay0), (ax1, ay1)):
            for bp in ((bx0, by0), (bx0, by1), (bx1, by0), (bx1, by1)):
                a.x, a.y = ap
                b.x, b.y = bp
                if _has_clearance(a, b, spacing):
                    key = (round(rectangle_gap(a, b), 6),)
                    if best_key is None or key > best_key:
                        best, best_key = ([a.copy(), b.copy()], key)
        if best is not None:
            return best

    # Coordinate annealing. Propose moves for an endpoint of the closest pair
    # more often, since that pair currently limits the max-min objective.
    current = [m.copy() for m in result]
    best = [m.copy() for m in result]
    pair_count = len(current) * (len(current) - 1) // 2
    diagonal = max(math.hypot(legal_w, legal_h), 1e-9)
    current_key = _spread_score(current, legal_w, legal_h, spread)
    best_key = current_key
    limits = [
        _position_limits(m, chip_w, chip_h, margin_west, margin_east,
                         margin_south, margin_north, grid)
        for m in current
    ]

    def random_coord(lo: float, hi: float) -> float:
        if hi < lo - 1e-7:
            return lo
        if grid > 0:
            count = max(0, int(math.floor((hi - lo + 1e-8) / grid)))
            return lo + rng.randrange(count + 1) * grid
        return rng.uniform(lo, hi)

    for step in range(max(0, iterations)):
        # Usually choose a member of the current closest pair, but retain
        # occasional unconstrained selection to escape a poor local topology.
        if rng.random() < 0.75:
            closest = (float("inf"), 0, 1)
            for i, a in enumerate(current):
                for j in range(i + 1, len(current)):
                    gap = rectangle_gap(a, current[j])
                    if gap < closest[0]:
                        closest = (gap, i, j)
            index = rng.choice((closest[1], closest[2]))
        else:
            index = rng.randrange(len(current))

        old = current[index]
        x0, x1, y0, y1 = limits[index]
        candidate = old.copy()
        kind = rng.random()
        if kind < 0.68:
            candidate.x, candidate.y = random_coord(x0, x1), random_coord(y0, y1)
        elif kind < 0.88:
            candidate.x = rng.choice((x0, x1))
            candidate.y = rng.choice((y0, y1))
        else:
            dx = rng.uniform(-0.18, 0.18) * legal_w
            dy = rng.uniform(-0.18, 0.18) * legal_h
            candidate.x = max(x0, min(x1, snap(old.x + dx, grid)))
            candidate.y = max(y0, min(y1, snap(old.y + dy, grid)))

        if (math.isclose(candidate.x, old.x, abs_tol=1e-8)
                and math.isclose(candidate.y, old.y, abs_tol=1e-8)):
            continue
        others = current[:index] + current[index + 1:]
        if not all(_has_clearance(candidate, other, spacing) for other in others):
            continue

        trial = current[:]
        trial[index] = candidate
        new_key = _spread_score(trial, legal_w, legal_h, spread)
        delta = _lexicographic_delta(current_key, new_key, pair_count, diagonal)

        # Anneal in normalized distance units. Best-so-far is always selected
        # strictly lexicographically, even when a worse move is accepted to
        # escape a local optimum.
        progress = step / max(1, iterations)
        temperature = 0.003 * (1.0 - progress) + 0.00005
        if delta > 0 or (delta < 0 and rng.random() < math.exp(max(-50.0, delta / temperature))):
            current = trial
            current_key = new_key
            if current_key > best_key:
                best = [m.copy() for m in current]
                best_key = current_key

    return best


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
    macros_map: dict[str, Macro], chip_w: float, chip_h: float,
    margin_west: float, margin_east: float,
    margin_south: float, margin_north: float,
    spacing: float, spread: float, grid: float,
    iterations: int = 400, allow_rotation: bool = False,
) -> list[Macro]:
    """Optimize macro orderings, then maximize global edge-to-edge separation."""
    macros = list(macros_map.values())
    seeds = candidate_sort_orders(macros)
    rng = random.Random(0)  # Reproducible placement; change for a new search seed.
    evaluations = 0

    def solve(order: list[Macro]):
        nonlocal evaluations
        results = []
        for mode in ("area", "bottom-left"):
            evaluations += 1
            try:
                result = bottom_left_pack(
                    order, chip_w, chip_h, margin_west, margin_east,
                    margin_south, margin_north, spacing, grid,
                    allow_rotation, mode,
                )
                validate_placement(
                    result, chip_w, chip_h, margin_west, margin_east,
                    margin_south, margin_north,
                )
                results.append(result)
            except RuntimeError:
                pass
        return min(results, key=lambda p: placement_score(p, chip_w, chip_h)) if results else None

    # Preserve several distinct compact topologies for the global spread phase.
    pool: dict[tuple, list[Macro]] = {}

    def remember(placed: list[Macro]):
        signature = tuple(
            (m.name, round(m.x, 3), round(m.y, 3), m.orientation)
            for m in placed
        )
        pool.setdefault(signature, [m.copy() for m in placed])

    starts = []
    for order in seeds:
        result = solve(order)
        if result is not None:
            starts.append((order[:], result, placement_score(result, chip_w, chip_h)))
            remember(result)

    if not starts:
        for _ in range(100):
            order = macros[:]
            rng.shuffle(order)
            result = solve(order)
            if result is not None:
                starts.append((order, result, placement_score(result, chip_w, chip_h)))
                remember(result)
                if len(starts) >= 4:
                    break
    if not starts:
        raise RuntimeError("No legal compact placement could be found.")

    # Anneal insertion orders as in the original optimizer. A changed order can
    # expose a different interlocking topology even when the initial sorts fail.
    steps_per_start = max(0, iterations // len(starts))
    for start_order, start_result, start_score in starts:
        current_order, current_score = start_order[:], start_score
        for step in range(steps_per_start):
            order = _mutate_order(current_order, rng)
            result = solve(order)
            if result is None:
                continue
            remember(result)
            score = placement_score(result, chip_w, chip_h)
            temperature = 0.015 * (1.0 - step / max(1, steps_per_start)) + 0.0001
            delta = score - current_score
            if delta < 0 or rng.random() < math.exp(-delta / temperature):
                current_order, current_score = order, score

    # Spread each of the best distinct topologies. The objective is global
    # pairwise edge-gap distance, rather than the compact bounding-box score.
    compact_candidates = sorted(
        pool.values(), key=lambda p: placement_score(p, chip_w, chip_h)
    )[:min(8, len(pool))]
    spread_seeds = compact_candidates[:min(4, len(compact_candidates))]
    total_steps = max(0, iterations) * max(1, len(macros)) * 12
    per_seed = total_steps // len(spread_seeds) if spread_seeds else 0
    legal_w = chip_w - margin_west - margin_east
    legal_h = chip_h - margin_south - margin_north
    best_result, best_score = None, None

    for seed in spread_seeds:
        result = spread_placement(
            seed, chip_w, chip_h, margin_west, margin_east,
            margin_south, margin_north, spacing, spread, grid, per_seed, rng,
        )
        score = _spread_score(result, legal_w, legal_h, spread)
        if best_score is None or score > best_score:
            best_result, best_score = result, score

    if best_result is None:
        raise RuntimeError("Global spreading search did not produce a placement.")
    validate_placement(
        best_result, chip_w, chip_h, margin_west, margin_east,
        margin_south, margin_north,
    )
    if not all(
        _has_clearance(best_result[i], best_result[j], spacing)
        for i in range(len(best_result)) for j in range(i + 1, len(best_result))
    ):
        raise RuntimeError("Final placement violates the requested macro spacing.")

    print(f"Evaluated {evaluations} compact packing variants; retained {len(pool)} layouts.")
    min_gap = best_score[0] if len(best_result) > 1 else 0.0
    print(f"Best minimum pairwise edge gap: {min_gap:.2f} µm")
    print(f"Lexicographic max-min objective evaluated across {len(spread_seeds)} starting topologies.")
    print(f"Final macro bounding-box density: {density_of(best_result):.3f}")
    return best_result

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
    spread: float,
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
    gaps = sorted(rectangle_gap(placed[i], placed[j])
                  for i in range(len(placed)) for j in range(i + 1, len(placed)))
    if gaps:
        print(f"Minimum pairwise edge gap: {gaps[0]:.1f} µm")
        if len(gaps) > 1:
            print(f"Second-smallest edge gap: {gaps[1]:.1f} µm")
    print(
        f"Compactness tie-break:   "
        f"{100 * spread:.1f}%"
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
        help="Minimum edge-to-edge macro clearance; larger gaps are preferred when space permits.",
    )
    parser.add_argument(
        "--spread", "--density", dest="spread",
        type=float, default=1.0,
        help="Max-min pairwise spacing is always primary; values below 1.0 add a compactness tie-break; --density is a legacy alias.",
    )
    parser.add_argument(
        "--iterations", type=int, default=400,
        help="Search effort for both macro-order optimization and global spreading (default: 400).",
    )
    parser.add_argument(
        "--allow-rotation", action="store_true",
        help="Also try 90-degree macro rotations (use only when LEFs permit them).",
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
    # Validate spread preference
    # ------------------------------------------------------------
    if not 0.05 <= args.spread <= 1.0:
        parser.error("--spread must be between 0.05 and 1.0")
    if args.iterations < 0:
        parser.error("--iterations cannot be negative")
    if args.spacing < 0 or args.halo < 0 or args.grid < 0:
        parser.error("--spacing, --halo, and --grid must be non-negative")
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
        print(f"Global dispersion preference: {100 * args.spread:.1f}%")
        placed = auto_place(
            macros_map,
            args.chip_width,
            args.chip_height,
            margin_west,
            margin_east,
            margin_south,
            margin_north,
            args.spacing,
            args.spread,
            args.grid,
            args.iterations,
            args.allow_rotation,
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
        args.spread,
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