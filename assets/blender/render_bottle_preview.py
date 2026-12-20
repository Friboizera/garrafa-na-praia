"""Render the exported bottles together for quick art-direction review."""

import bpy
import math
import os
from mathutils import Vector

PROJECT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MODEL_DIR = os.path.join(PROJECT_DIR, "assets", "models")
PREVIEW_DIR = os.path.join(PROJECT_DIR, "assets", "blender", "preview")
os.makedirs(PREVIEW_DIR, exist_ok=True)
open(os.path.join(PREVIEW_DIR, ".gdignore"), "a", encoding="utf-8").close()
OUTPUT_PATH = os.path.join(PREVIEW_DIR, "bottles_preview.png")

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)

for filename, shift in [("bottle_still.glb", -0.43), ("bottle_sparkling.glb", 0.43)]:
    bpy.ops.import_scene.gltf(filepath=os.path.join(MODEL_DIR, filename))
    for obj in bpy.context.selected_objects:
        obj.location.x += shift

def mat(name, color, roughness=0.8, metallic=0.0):
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*color, 1.0)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    return material

bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -0.61))
ground = bpy.context.object
ground.name = "PreviewGround"
ground.data.materials.append(mat("Sand preview", (0.79, 0.58, 0.32)))

world = bpy.data.worlds.new("Soft studio")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.32, 0.47, 0.52, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.45
bpy.context.scene.world = world

for name, position, power, size in [
    ("Key softbox", (1.4, 2.3, 3.4), 450, 3.0),
    ("Fill softbox", (-2.5, -1.0, 2.1), 220, 2.5),
    ("Rim softbox", (0.0, 3.0, 1.7), 300, 2.0),
]:
    bpy.ops.object.light_add(type="AREA", location=position)
    light = bpy.context.object
    light.name = name
    light.data.energy = power
    light.data.shape = "DISK"
    light.data.size = size
    light.rotation_euler = (Vector((0, 0, 0)) - light.location).to_track_quat("-Z", "Y").to_euler()

bpy.ops.object.camera_add(location=(2.35, 4.2, 1.15))
camera = bpy.context.object
camera.rotation_euler = (Vector((0, 0, 0)) - camera.location).to_track_quat("-Z", "Y").to_euler()
camera.data.lens = 66
bpy.context.scene.camera = camera

scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x = 1200
scene.render.resolution_y = 850
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = OUTPUT_PATH
scene.view_settings.view_transform = "AgX"
scene.render.film_transparent = False
scene.camera.data.dof.use_dof = False
bpy.ops.render.render(write_still=True)
print("Wrote", OUTPUT_PATH)
