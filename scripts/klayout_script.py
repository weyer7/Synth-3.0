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

'''
Created on

@Author: Alex Weyer
'''

import pya
import os

lv = pya.LayoutView.current()
cv = pya.CellView.active()

if lv is None or cv is None:
    raise RuntimeError("No active KLayout view or cell loaded")

ly = cv.layout()
top = ly.top_cell()

# GDS layers to hide: (layer, datatype)
hidden_layers = {
    # (81, 23),  # areaid.diode
    (81, 4),   # areaid.standardc
}

found_layers = set()

for layer in lv.each_layer():
    layer_id = (layer.source_layer, layer.source_datatype)

    # print(
    #     f"Layer: {layer.name}, "
    #     f"GDS: {layer_id}, "
    #     f"Visible: {layer.visible}"
    # )

    if layer_id in hidden_layers:
        layer.visible = False
        found_layers.add(layer_id)
        print(f"HIDING GDS layer {layer_id}")

missing = hidden_layers - found_layers

if missing:
    print(f"WARNING: Could not find display entries for {missing}")

# Get bounding box in micrometers and pad by 5% on each side
bbox = top.dbbox()
bbox = bbox.enlarged(0.05 * bbox.width(), 0.05 * bbox.height())

# Target resolution based on pixel density (pixels per micrometer)
px_per_um = 10.0
w = min(int(0.5 + bbox.width() * px_per_um), 6000)
h = int(0.5 + w * bbox.height() / bbox.width())

# Use -rd output_file=... if provided, otherwise derive from the loaded GDS name
if "output_file" in globals() and output_file:
    output = os.path.abspath(output_file)
else:
    stem = os.path.splitext(os.path.basename(cv.filename()))[0] or "layout_highres"
    output = os.path.abspath(f"{stem}.png")

os.makedirs(os.path.dirname(output), exist_ok=True)

lv.save_image_with_options(
    output,
    w,
    h,
    0,       # linewidth
    0,       # oversampling
    0,       # resolution
    bbox,
    False    # monochrome
)

print(f"Exported {output} ({w}x{h})")

# Close KLayout automatically when batch-rendering so the Makefile loop continues
if globals().get("auto_exit", "0") == "1":
    pya.Application.instance().exit(0)