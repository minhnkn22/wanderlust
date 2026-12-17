"""Build the editable exterior assembly from the in-game control meshes."""
from pathlib import Path
import sys

import bpy

glb, blend = map(lambda s: str(Path(s).resolve()), sys.argv[sys.argv.index('--') + 1:])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system='METRIC'
bpy.ops.import_scene.gltf(filepath=glb,merge_vertices=True)
objects=bpy.data.objects
for key in ('front-left','front-right','front-left-glass','front-right-glass','Charge door','Left front','Left rear','Right front','Right rear'):
    assert key in objects, key
for obj in objects:
    if obj.type=='EMPTY':
        obj.empty_display_size=.055
for img in bpy.data.images:
    if not img.packed_file and img.has_data:
        img.pack()
bpy.ops.wm.save_as_mainfile(filepath=blend,compress=True)
