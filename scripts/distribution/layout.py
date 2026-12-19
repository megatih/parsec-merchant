# SPDX-License-Identifier: GPL-2.0-or-later
# dmgbuild settings. Coordinates are Finder points, measured from the top left.
from pathlib import Path

app = Path(defines["app"])
files = [str(app)]
symlinks = {"Applications": "/Applications"}
icon = str(app / "Contents/Resources/AppIcon.icns")
background = defines["background"]
format = "UDZO"
window_rect = ((160, 160), (660, 390))
icon_locations = {app.name: (163, 199), "Applications": (497, 199)}
icon_size = 104
text_size = 13
