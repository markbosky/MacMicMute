"""Finder layout for dmgbuild. The build script provides both paths."""
import os

app = defines["app"]
files = [app]
symlinks = {"Applications": "/Applications"}
icon = os.path.join(app, "Contents", "Resources", "AppIcon.icns")
background = defines["artwork"]
window_rect = ((160, 150), (620, 380))
icon_locations = {"MacMicMute.app": (152, 188), "Applications": (468, 188)}
icon_size = 112
text_size = 14
format = "UDZO"
