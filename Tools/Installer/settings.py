from pathlib import Path
import os
base = Path(os.environ['TOOLBOX_ROOT'])
target = base / 'build' / '李先生Mac工具箱.app'
files = [str(target), str(base / 'Tools' / 'Installer' / 'Language.html')]
symlinks = {'Applications': '/Applications'}
icon = str(target / 'Contents/Resources/Lid.icns')
icon_locations = {target.name: (158, 215), 'Applications': (512, 215), 'Language.html': (335, 397)}
background = os.path.join(os.environ['TOOLBOX_ART'], 'panel.png')
format = 'UDZO'
filesystem = 'HFS+'
window_rect = ((180, 120), (670, 500))
default_view = 'icon-view'
text_size = 13.0
icon_size = 92.0
show_status_bar = False
show_toolbar = False
show_sidebar = False
show_pathbar = False
show_tab_view = False
include_icon_view_settings = 'auto'
include_list_view_settings = False
shrink = True
