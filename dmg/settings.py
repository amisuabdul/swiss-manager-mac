# How the disk image looks in Finder. Read by dmgbuild, see build-release.sh.
import os.path
app = defines["app"]  # noqa: F821 (dmgbuild provides it)
files = [app]
icon = defines["icon"]  # noqa: F821
background = defines["background"]  # noqa: F821
format = "UDZO"
window_rect = ((200, 160), (760, 508))   # 480 points of content and the title bar
default_view = "icon-view"
show_toolbar = show_sidebar = show_status_bar = show_tab_view = show_pathbar = False
icon_size = 128
text_size = 13
icon_locations = {os.path.basename(app): (180, 180)}
