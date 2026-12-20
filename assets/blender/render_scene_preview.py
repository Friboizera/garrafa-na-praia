"""Render the Blender beach asset with a few game pieces for art review."""

import bpy
import os
from mathutils import Vector

PROJECT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MODEL_DIR = os.path.join(PROJECT_DIR, "assets", "models")
PREVIEW_DIR = os.path.join(PROJECT_DIR, "assets", "blender", "preview")
os.makedirs(PREVIEW_DIR, exist_ok=True)
open(os.path.join(PREVIEW_DIR, ".gdignore"), "a", encoding="utf-8").close()

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=os.path.join(MODEL_DIR, "beach_environment.glb"))

for filename, x, y in [
    ("bottle_still.glb", -1.55, -1.55),
    ("bottle_sparkling.glb", 0.0, 0.0),
    ("bottle_still.glb", 1.55, 1.55),
]:
    bpy.ops.import_scene.gltf(filepath=os.path.join(MODEL_DIR, filename))
    for obj in bpy.context.selected_objects:
        obj.location += Vector((x, y, 0.65))

world = bpy.data.worlds.new("Soft tropical sky")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.16, 0.28, 0.34, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.27
bpy.context.scene.world = world

for name, light_type, position, power, size in [
    ("Warm sun", "SUN", (4.0, 3.0, 9.0), 1.7, 0.10),
    ("Cool sky fill", "AREA", (-4.0, 2.0, 5.5), 75, 4.5),
]:
    bpy.ops.object.light_add(type=light_type, location=position)
    light = bpy.context.object
    light.name = name
    light.data.energy = power
    if light_type == "SUN":
        light.data.angle = size
    else:
        light.data.shape = "DISK"
        light.data.size = size
    light.data.color = (1.0, 0.84, 0.67) if name == "Warm sun" else (0.68, 0.82, 0.88)
    light.rotation_euler = (Vector((0, 0, 0)) - light.location).to_track_quat("-Z", "Y").to_euler()

scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE"
scene.eevee.taa_render_samples = 48
scene.render.resolution_x = 1280
scene.render.resolution_y = 800
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
scene.view_settings.exposure = -0.12

# The camera is lower, farther back, and wider. It looks beyond the board so
# the board sits in the near foreground while each selected landscape dominates.
camera_options = [
    ("panorama_sea_view.png", 9.0, 6.2, -5.0, 0.2),
    ("panorama_beach_view.png", -9.0, 6.2, 5.0, 0.2),
]
for filename, distance, height, target_y, target_height in camera_options:
    bpy.ops.object.camera_add(location=(0, distance, height))
    camera = bpy.context.object
    camera.rotation_euler = (Vector((0, target_y, target_height)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.lens = 28
    camera.data.dof.use_dof = False
    scene.camera = camera
    scene.render.filepath = os.path.join(PREVIEW_DIR, filename)
    bpy.ops.render.render(write_still=True)
    print("Wrote", scene.render.filepath)

