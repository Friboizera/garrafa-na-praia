"""Build the two reusable bottle meshes for Garrafa na Praia.

Run from a terminal after Blender is installed:
  blender --background --python assets/blender/build_bottles.py
The script writes game-ready GLB files to assets/models/.
"""

import bpy
import math
import os
from mathutils import Vector, Quaternion

PROJECT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUTPUT_DIR = os.path.join(PROJECT_DIR, "assets", "models")
os.makedirs(OUTPUT_DIR, exist_ok=True)
SOURCE_DIR = os.path.join(PROJECT_DIR, "assets", "blender", "source")
os.makedirs(SOURCE_DIR, exist_ok=True)
open(os.path.join(SOURCE_DIR, ".gdignore"), "a", encoding="utf-8").close()


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def material(name, color, roughness=0.45, metallic=0.0, transmission=0.0, alpha=1.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, alpha)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, alpha)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    if "Transmission Weight" in shader.inputs:
        shader.inputs["Transmission Weight"].default_value = transmission
    elif "Transmission" in shader.inputs:
        shader.inputs["Transmission"].default_value = transmission
    if "Coat Weight" in shader.inputs:
        shader.inputs["Coat Weight"].default_value = 0.06 if transmission else 0.0
    if name == "Clear tinted PET plastic" and "Specular IOR Level" in shader.inputs:
        shader.inputs["Specular IOR Level"].default_value = 0.12
    if alpha < 1.0:
        try:
            mat.surface_render_method = "BLENDED"
        except Exception:
            pass
    return mat


def lathe(name, profile, mat, segments=64):
    verts = []
    faces = []
    for radius, z in profile:
        for side in range(segments):
            angle = math.tau * side / segments
            verts.append((radius * math.cos(angle), radius * math.sin(angle), z))
    for row in range(len(profile) - 1):
        for side in range(segments):
            a = row * segments + side
            b = row * segments + (side + 1) % segments
            c = (row + 1) * segments + side
            d = (row + 1) * segments + (side + 1) % segments
            faces.append((a, b, d, c))
    mesh = bpy.data.meshes.new(name + "Mesh")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(mat)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    return obj


def add_cylinder(name, radius, depth, z, mat, vertices=64):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=(0, 0, z))
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(mat)
    bevel = obj.modifiers.new("Soft molded edges", "BEVEL")
    bevel.width = 0.012
    bevel.segments = 3
    obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    return obj


def add_uv_sphere(name, location, scale, mat):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=1.0, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(mat)
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    return obj


def build_bottle(kind, output_name, label_color, cap_color, accent, title):
    clear_scene()
    pet = material("Clear tinted PET plastic", (0.035, 0.105, 0.13), roughness=0.38, metallic=0.0, transmission=0.0, alpha=0.86)
    water_mat = material("Fresh water", (0.004, 0.035, 0.055), roughness=0.38, transmission=0.0, alpha=0.95)
    label_mat = material("Printed label", label_color, roughness=0.42)
    cap_mat = material("Textured cap", cap_color, roughness=0.55)
    cream = material("Warm cream ink", (0.50, 0.40, 0.22), roughness=0.62)
    accent_mat = material("Label accent", accent, roughness=0.5)
    bubble_mat = material("Air bubbles", (0.79, 0.96, 1.0), roughness=0.08, transmission=0.5, alpha=0.66)

    profile = [
        (0.05, -0.60), (0.18, -0.60), (0.235, -0.575), (0.262, -0.53),
        (0.272, -0.47), (0.272, -0.03), (0.263, 0.10), (0.232, 0.18),
        (0.158, 0.245), (0.115, 0.285), (0.108, 0.33), (0.108, 0.49),
        (0.125, 0.505), (0.125, 0.535), (0.0, 0.535)
    ]
    lathe("BottleShell", profile, pet)

    # Water sits inside the lower body; its height is kept below the label.
    add_cylinder("WaterInside", 0.205, 0.37, -0.365, water_mat)

    # Wrap band: a real 3D label with warm coastal colors and embossed details.
    lathe("WrapLabel", [(0.273, -0.235), (0.279, -0.225), (0.279, 0.015), (0.273, 0.025)], label_mat)
    lathe("LabelLowerStripe", [(0.280, -0.216), (0.281, -0.188)], accent_mat)
    lathe("LabelUpperStripe", [(0.280, -0.015), (0.281, 0.008)], cream)

    # Small front-facing droplet mark and readable product name.
    front_upright = Quaternion(Vector((1, 0, 0)), -math.pi / 2) @ Quaternion(Vector((0, 0, 1)), math.pi)
    bpy.ops.object.text_add(location=(0.0, 0.286, -0.105))
    text = bpy.context.object
    text.name = "LabelName"
    text.rotation_mode = "QUATERNION"
    text.rotation_quaternion = front_upright
    text.data.body = "BRISA"
    text.data.align_x = "CENTER"
    text.data.align_y = "CENTER"
    text.data.size = 0.092
    text.data.extrude = 0.0005
    text.data.materials.append(cream)
    bpy.ops.object.convert(target="MESH")

    bpy.ops.object.text_add(location=(0.0, 0.286, -0.190))
    subtitle = bpy.context.object
    subtitle.name = "LabelType"
    subtitle.rotation_mode = "QUATERNION"
    subtitle.rotation_quaternion = front_upright
    subtitle.data.body = "AGUA NATURAL" if kind == "still" else "AGUA COM GAS"
    subtitle.data.align_x = "CENTER"
    subtitle.data.align_y = "CENTER"
    subtitle.data.size = 0.031
    subtitle.data.extrude = 0.0003
    subtitle.data.materials.append(cream)
    bpy.ops.object.convert(target="MESH")

    # Neck ring and ribbed screw cap.
    add_cylinder("NeckCollar", 0.123, 0.035, 0.515, accent_mat)
    add_cylinder("Cap", 0.132, 0.125, 0.595, cap_mat)
    for index in range(18):
        angle = math.tau * index / 18
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0.131 * math.cos(angle), 0.131 * math.sin(angle), 0.595))
        rib = bpy.context.object
        rib.name = "CapRib_%02d" % index
        rib.dimensions = (0.010, 0.018, 0.095)
        rib.rotation_euler[2] = angle
        rib.data.materials.append(cap_mat)
        bevel = rib.modifiers.new("Rounded rib", "BEVEL")
        bevel.width = 0.003
        bevel.segments = 2

    # Tiny molded base feet and carbonation bubbles for the sparkling bottle.
    for index in range(5):
        angle = math.tau * index / 5
        add_uv_sphere("BaseFoot_%02d" % index, (0.19 * math.cos(angle), 0.19 * math.sin(angle), -0.535), (0.055, 0.055, 0.045), pet)
    if kind == "sparkling":
        for index, (x, y, z, radius) in enumerate([
            (-0.10, 0.10, -0.11, 0.023), (0.06, 0.13, -0.02, 0.031),
            (0.12, 0.04, -0.17, 0.019), (-0.04, 0.18, 0.00, 0.021),
            (0.02, 0.02, -0.23, 0.027), (-0.14, 0.06, -0.22, 0.016)
        ]):
            add_uv_sphere("Bubble_%02d" % index, (x, y, z), (radius, radius, radius), bubble_mat)

    # The origin stays at the bottle's center so Godot can flip it naturally.
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SOURCE_DIR, output_name.replace(".glb", ".blend")))
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUTPUT_DIR, output_name),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
    )
    print("Wrote", os.path.join(OUTPUT_DIR, output_name))


build_bottle("still", "bottle_still.glb", (0.008, 0.17, 0.20), (0.18, 0.045, 0.006), (0.34, 0.18, 0.035), "AGUA NATURAL")
build_bottle("sparkling", "bottle_sparkling.glb", (0.30, 0.025, 0.10), (0.006, 0.16, 0.14), (0.40, 0.08, 0.20), "AGUA COM GAS")
