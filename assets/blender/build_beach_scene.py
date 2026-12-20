"""Create the reusable beach board environment for Garrafa na Praia."""

import bpy
import math
import os
import random
from mathutils import Vector

PROJECT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUTPUT_DIR = os.path.join(PROJECT_DIR, "assets", "models")
SOURCE_DIR = os.path.join(PROJECT_DIR, "assets", "blender", "source")
os.makedirs(OUTPUT_DIR, exist_ok=True)
os.makedirs(SOURCE_DIR, exist_ok=True)
open(os.path.join(SOURCE_DIR, ".gdignore"), "a", encoding="utf-8").close()
random.seed(19)
SAND_TILE_SIZE_M = 3.0

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)


def make_material(name, color, roughness=0.8, metallic=0.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1.0)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    return mat


def sand_color_material():
    mat = bpy.data.materials.new("Warm fine beach sand")
    mat.diffuse_color = (0.83, 0.67, 0.42, 1.0)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = 0.96
    # Embed a subtle, tileable sand texture so it survives glTF export reliably.
    size = 768
    tile_size_m = SAND_TILE_SIZE_M

    def periodic_noise(u, v, frequency):
        x, y = u * frequency, v * frequency
        ix, iy = math.floor(x), math.floor(y)
        fx, fy = x - ix, y - iy
        fx, fy = fx * fx * (3.0 - 2.0 * fx), fy * fy * (3.0 - 2.0 * fy)

        def lattice(gx, gy):
            value = ((gx % frequency) * 73856093) ^ ((gy % frequency) * 19349663)
            value = (value * 83492791) & 0xFFFFFFFF
            return value / 4294967295.0

        a = lattice(ix, iy) * (1.0 - fx) + lattice(ix + 1, iy) * fx
        b = lattice(ix, iy + 1) * (1.0 - fx) + lattice(ix + 1, iy + 1) * fx
        return a * (1.0 - fy) + b * fy

    image = bpy.data.images.new("Fine warm sand albedo", width=size, height=size, alpha=True)
    albedo_pixels = []
    heights = []
    for py in range(size):
        height_row = []
        for px in range(size):
            u, v = px / size, py / size
            broad = periodic_noise(u, v, 5)
            mid = periodic_noise(u, v, 24)
            grain = periodic_noise(u, v, 128)
            fine = periodic_noise(u, v, 512)
            value = max(0.0, min(1.0, 0.52 + (broad - 0.5) * 0.14 + (mid - 0.5) * 0.16 + (grain - 0.5) * 0.16 + (fine - 0.5) * 0.10))
            # Slight grain-to-grain hue shifts keep the beach from looking airbrushed.
            hue_shift = (grain - 0.5) * 0.025
            # Pale tropical sand: reduce the red/yellow cast while preserving
            # warm variation and texture under the game's daylight.
            albedo_pixels.extend((0.42 + value * 0.25 + hue_shift, 0.32 + value * 0.23, 0.17 + value * 0.18 - hue_shift * 0.35, 1.0))
            height_row.append((grain - 0.5) * 0.0009 + (fine - 0.5) * 0.00035)
        heights.append(height_row)
    image.pixels.foreach_set(albedo_pixels)
    image.pack()

    normal_image = bpy.data.images.new("Fine sand grain normal", width=size, height=size, alpha=True)
    normal_image.colorspace_settings.name = "Non-Color"
    normal_pixels = []
    pixel_size_m = tile_size_m / size
    for py in range(size):
        for px in range(size):
            dx = (heights[py][(px + 1) % size] - heights[py][(px - 1) % size]) / (2.0 * pixel_size_m)
            dy = (heights[(py + 1) % size][px] - heights[(py - 1) % size][px]) / (2.0 * pixel_size_m)
            nx, ny, nz = -dx * 2.4, -dy * 2.4, 1.0
            length = math.sqrt(nx * nx + ny * ny + nz * nz)
            normal_pixels.extend((nx / length * 0.5 + 0.5, ny / length * 0.5 + 0.5, nz / length * 0.5 + 0.5, 1.0))
    normal_image.pixels.foreach_set(normal_pixels)
    normal_image.pack()

    tex = nodes.new("ShaderNodeTexImage")
    tex.image = image
    tex.interpolation = "Linear"
    coords = nodes.new("ShaderNodeTexCoord")
    links.new(coords.outputs["UV"], tex.inputs["Vector"])
    links.new(tex.outputs["Color"], shader.inputs["Base Color"])
    # Blend the generated albedo in gently so it adds grain without imposing
    # its repeating ridges on the whole beach.
    external_albedo_path = os.path.join(PROJECT_DIR, "assets", "textures", "sand_tropical_albedo.png")
    if os.path.isfile(external_albedo_path):
        external_image = bpy.data.images.load(external_albedo_path, check_existing=True)
        external_image.pack()
        external_tex = nodes.new("ShaderNodeTexImage")
        external_tex.name = "Generated tropical sand albedo"
        external_tex.image = external_image
        external_tex.interpolation = "Linear"
        external_tex.extension = "REPEAT"
        links.new(coords.outputs["UV"], external_tex.inputs["Vector"])
        sand_mix = nodes.new("ShaderNodeMixRGB")
        sand_mix.name = "Subtle generated sand detail"
        sand_mix.blend_type = "MIX"
        sand_mix.inputs["Fac"].default_value = 0.22
        links.new(tex.outputs["Color"], sand_mix.inputs["Color1"])
        links.new(external_tex.outputs["Color"], sand_mix.inputs["Color2"])
        links.new(sand_mix.outputs["Color"], shader.inputs["Base Color"])
    normal_tex = nodes.new("ShaderNodeTexImage")
    normal_tex.image = normal_image
    normal_tex.interpolation = "Linear"
    normal_tex.image.colorspace_settings.name = "Non-Color"
    links.new(coords.outputs["UV"], normal_tex.inputs["Vector"])
    normal_map = nodes.new("ShaderNodeNormalMap")
    normal_map.inputs["Strength"].default_value = 0.72
    links.new(normal_tex.outputs["Color"], normal_map.inputs["Color"])
    links.new(normal_map.outputs["Normal"], shader.inputs["Normal"])
    return mat


def create_sand():
    # Keep the shoreline edge in place but let the inland beach run far past
    # the camera, so a low beach-facing view never reveals a rectangular edge.
    n = 192
    x_extent = 65.0
    y_min = -15.0
    y_max = 115.0
    verts = []
    faces = []
    colors = []
    dark = (0.73, 0.55, 0.34)
    light = (0.95, 0.80, 0.53)
    for row in range(n + 1):
        y = y_min + (y_max - y_min) * row / n
        for col in range(n + 1):
            x = -x_extent + 2.0 * x_extent * col / n
            noise = (
                0.50
                + 0.16 * math.sin(x * 1.7 + math.sin(y * 0.8) * 1.1)
                + 0.12 * math.cos(y * 2.1 + math.sin(x * 1.2))
                + 0.07 * math.sin((x + y) * 4.8)
                + 0.035 * math.sin(x * 17.0 + y * 11.0)
            )
            noise = max(0.0, min(1.0, noise))
            # Gentle inland dunes are part of the sand surface, keeping its
            # texture and normals continuous across the whole beach.
            inland = max(0.0, min(1.0, (y - 10.0) / 6.0))
            inland = inland * inland * (3.0 - 2.0 * inland)
            end = max(0.0, min(1.0, (44.0 - y) / 8.0))
            end = end * end * (3.0 - 2.0 * end)
            dune = (0.5 + 0.5 * math.sin(y * 0.62 + math.sin(x * 0.13) * 1.8 + noise * 2.0)) ** 2
            z = -0.05 + (noise - 0.5) * 0.018 + inland * end * (0.08 + dune * 0.65)
            verts.append((x, y, z))
            t = max(0.0, min(1.0, 0.38 + noise * 0.58))
            colors.append(tuple(dark[i] * (1.0 - t) + light[i] * t for i in range(3)) + (1.0,))
    for row in range(n):
        for col in range(n):
            a = row * (n + 1) + col
            b = a + 1
            c = a + n + 1
            d = c + 1
            faces.append((a, b, d, c))
    mesh = bpy.data.meshes.new("BeachSandSurface")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    uv_layer = mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        for loop_index in poly.loop_indices:
            vertex = mesh.vertices[mesh.loops[loop_index].vertex_index].co
            uv_layer.data[loop_index].uv = (vertex.x / SAND_TILE_SIZE_M + 5.0, vertex.y / SAND_TILE_SIZE_M + 5.0)
    color_attr = mesh.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="POINT")
    for i, color in enumerate(colors):
        color_attr.data[i].color = color
    obj = bpy.data.objects.new("SandSurface", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(sand_color_material())
    for poly in mesh.polygons:
        poly.use_smooth = True
    return obj


def add_cube(name, location, dimensions, mat, bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    if bevel > 0:
        mod = obj.modifiers.new("Soft sand-worn edges", "BEVEL")
        mod.width = bevel
        mod.segments = 3
        obj.modifiers.new("Weighted corner normals", "WEIGHTED_NORMAL")
    return obj


def make_curve(name, points, mat, bevel_depth, resolution=3):
    curve = bpy.data.curves.new(name + "Curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 16
    curve.bevel_depth = bevel_depth
    curve.bevel_resolution = resolution
    spline = curve.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for item, point in zip(spline.points, points):
        item.co = (point[0], point[1], point[2], 1.0)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def make_tapered_frond_leaf(points, material, parent):
    curve = bpy.data.curves.new("Tapered palm leaflet", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 2
    curve.bevel_depth = 0.043
    curve.bevel_resolution = 2
    spline = curve.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for index, (item, point) in enumerate(zip(spline.points, points)):
        item.co = (point[0], point[1], point[2], 1.0)
        item.radius = (0.15, 0.88, 0.03)[index]
    obj = bpy.data.objects.new("Palm tapered green leaflet", curve)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    parent_preserving_world_transform(obj, parent)
    return obj


def parent_preserving_world_transform(obj, parent):
    world_matrix = obj.matrix_world.copy()
    obj.parent = parent
    obj.matrix_world = world_matrix


def create_palm(base_x, base_y, height, lean):
    trunk_mat = make_material("Palm trunk warm brown", (0.34, 0.20, 0.10), 0.95)
    ring_mat = make_material("Palm trunk rings", (0.25, 0.13, 0.06), 0.9)
    spine_mat = make_material("Palm frond midribs", (0.055, 0.14, 0.04), 0.88)
    green_mats = [
        make_material("Palm leaf deep green", (0.035, 0.15, 0.045), 0.88),
        make_material("Palm leaf sunlit green", (0.085, 0.26, 0.075), 0.86),
    ]
    leaf_shadow_mat = make_material("Palm leaflet shadow green", (0.025, 0.09, 0.025), 0.9)
    for leaf_mat in green_mats:
        leaf_mat.use_backface_culling = False
    segments = 12
    levels = 10
    trunk_verts = []
    trunk_faces = []
    for row in range(levels + 1):
        t = row / levels
        z = height * t
        cx = base_x + lean * t
        cy = base_y
        radius = 0.21 * (1 - t) + 0.075 * t
        for side in range(segments):
            angle = math.tau * side / segments
            trunk_verts.append((cx + math.cos(angle) * radius, cy + math.sin(angle) * radius, z))
    for row in range(levels):
        for side in range(segments):
            a = row * segments + side
            b = row * segments + (side + 1) % segments
            c = (row + 1) * segments + side
            d = (row + 1) * segments + (side + 1) % segments
            trunk_faces.append((a, b, d, c))
    trunk_mesh = bpy.data.meshes.new("PalmTrunkMesh")
    trunk_mesh.from_pydata(trunk_verts, [], trunk_faces)
    trunk_mesh.materials.append(trunk_mat)
    trunk_obj = bpy.data.objects.new("PalmTrunk", trunk_mesh)
    bpy.context.collection.objects.link(trunk_obj)
    for face in trunk_mesh.polygons:
        face.use_smooth = True

    for i in range(10):
        t = 0.14 + i * 0.077
        z = height * t
        cx = base_x + lean * t
        radius = 0.21 * (1 - t) + 0.075 * t
        ring_pts = []
        for side in range(segments + 1):
            angle = math.tau * side / segments
            ring_pts.append((cx + math.cos(angle) * (radius + 0.004), base_y + math.sin(angle) * (radius + 0.004), z))
        make_curve("Palm growth ring", ring_pts, ring_mat, 0.012, 2)

    crown = Vector((base_x + lean, base_y, height))
    coconut_mats = [make_material("Young coconut deep green", (0.12, 0.20, 0.07), 0.82),
                    make_material("Mature coconut brown", (0.22, 0.11, 0.045), 0.9)]
    for coconut in range(4):
        angle = math.tau * coconut / 4.0 + 0.3
        center = crown + Vector((math.cos(angle) * 0.20, math.sin(angle) * 0.20, -0.18))
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=0.15, location=center)
        fruit = bpy.context.object
        fruit.name = "Coconut cluster fruit"
        fruit.scale = (1.0, 0.92, 1.12)
        fruit.data.materials.append(coconut_mats[coconut % 2])
        for polygon in fruit.data.polygons:
            polygon.use_smooth = True
    for frond in range(15):
        angle = math.tau * frond / 15 + 0.18
        direction = Vector((math.cos(angle), math.sin(angle), 0))
        side = Vector((-direction.y, direction.x, 0))
        length = random.uniform(2.35, 3.0)
        wind_pivot = bpy.data.objects.new("WindFrond_%02d" % frond, None)
        wind_pivot.empty_display_type = "SPHERE"
        wind_pivot.location = crown
        bpy.context.collection.objects.link(wind_pivot)

        def rachis(t):
            return crown + direction * (length * t) + Vector((0, 0, -0.82 * t * t))

        stem_points = [rachis(i / 12) for i in range(13)]
        stem = make_curve("Palm frond spine", [tuple(p) for p in stem_points], spine_mat, 0.026, 2)
        parent_preserving_world_transform(stem, wind_pivot)
        # Raised, tapered leaflets keep the crown readable in glTF and at game scale.
        for j in range(2, 14, 2):
            t = j / 16.0
            start = rachis(t)
            leaflet_length = 0.52 + 0.46 * math.sin(math.pi * t)
            for sign in (-1, 1):
                end = start + side * sign * leaflet_length + direction * 0.22 + Vector((0, 0, -0.24 * t - 0.08))
                middle = start.lerp(end, 0.52) + Vector((0, 0, -0.055))
                make_tapered_frond_leaf([start, middle, end], green_mats[frond % 2], wind_pivot)

        # A continuous tapered leaflet mass behind the individual leaflets
        # prevents the crown from reading as a bare wire frame at game scale.
        blade_verts, blade_faces = [], []
        blade_steps = 24
        for step in range(blade_steps + 1):
            t = 0.035 + 0.965 * step / blade_steps
            center = rachis(t)
            half_span = 0.34 * math.sin(math.pi * t) ** 0.72
            blade_verts.append(tuple(center + side * half_span))
            blade_verts.append(tuple(center - side * half_span))
        for step in range(blade_steps):
            a = step * 2
            face = (a, a + 1, a + 3, a + 2)
            blade_faces.append(face)
        blade_mesh = bpy.data.meshes.new("PalmFrondMainBlade")
        blade_mesh.from_pydata(blade_verts, [], blade_faces)
        blade_mesh.materials.append(leaf_shadow_mat)
        blade_obj = bpy.data.objects.new("Palm frond broad leaf", blade_mesh)
        bpy.context.collection.objects.link(blade_obj)
        blade_obj.modifiers.new("Palm leaf body thickness", "SOLIDIFY").thickness = 0.025
        parent_preserving_world_transform(blade_obj, wind_pivot)

        leaf_verts = []
        leaf_faces = []
        for j in range(1, 13):
            t = j / 14
            start = rachis(t)
            leaflet_length = 0.38 + 0.50 * math.sin(math.pi * t)
            for sign in (-1, 1):
                outward = side * sign * leaflet_length + direction * 0.16
                drop = Vector((0, 0, -0.13 - 0.16 * t))
                end = start + outward + drop
                leaf_start = len(leaf_verts)
                steps = 4
                for k in range(steps + 1):
                    q = k / steps
                    center = start.lerp(end, q) + Vector((0, 0, -0.035 * math.sin(math.pi * q)))
                    half_width = (0.12 + 0.015 * math.sin(math.pi * t)) * (1 - q) ** 0.8
                    perp = (direction * 0.35 + side * sign * 0.94).normalized() * half_width
                    leaf_verts.append(tuple(center + perp))
                    leaf_verts.append(tuple(center - perp))
                for k in range(steps):
                    a = leaf_start + k * 2
                    face = (a, a + 1, a + 3, a + 2)
                    leaf_faces.append(face)
        foliage_mesh = bpy.data.meshes.new("PalmFeatheredLeaflets")
        foliage_mesh.from_pydata(leaf_verts, [], leaf_faces)
        foliage_mesh.materials.append(green_mats[frond % 2])
        foliage = bpy.data.objects.new("PalmFrondLeaflets", foliage_mesh)
        bpy.context.collection.objects.link(foliage)
        foliage.modifiers.new("Thin leaf thickness", "SOLIDIFY").thickness = 0.012
        parent_preserving_world_transform(foliage, wind_pivot)
        for face in foliage_mesh.polygons:
            face.use_smooth = True


def create_shell(x, y, scale):
    shell_mat = make_material("Scallop shell warm blush", random.choice([(0.48, 0.27, 0.17), (0.62, 0.39, 0.25), (0.38, 0.26, 0.20)]), 0.58)
    ridge_mat = make_material("Scallop shell raised ribs", (0.72, 0.52, 0.34), 0.62)
    radial_steps, angle_steps = 10, 24
    rotation = random.uniform(0.0, math.tau)
    verts, faces = [], []

    def shell_point(radius, angle, lift=0.0):
        scallop = 1.0 + 0.055 * math.cos(angle * 12.0) * radius ** 6
        r = radius * scallop
        local_x = scale * 1.25 * r * math.cos(angle)
        local_y = scale * 0.95 * r * math.sin(angle)
        px = x + local_x * math.cos(rotation) - local_y * math.sin(rotation)
        py = y + local_x * math.sin(rotation) + local_y * math.cos(rotation)
        pz = -0.038 + scale * 0.46 * math.sqrt(max(0.0, 1.0 - radius * radius)) + lift
        return (px, py, pz)

    for ring in range(radial_steps + 1):
        radius = 0.04 + 0.96 * ring / radial_steps
        for side in range(angle_steps + 1):
            angle = math.pi * side / angle_steps
            verts.append(shell_point(radius, angle))
    row_width = angle_steps + 1
    for ring in range(radial_steps):
        for side in range(angle_steps):
            a = ring * row_width + side
            b = a + 1
            c = a + row_width
            d = c + 1
            faces.append((a, c, d, b))
    mesh = bpy.data.meshes.new("ScallopFanShellMesh")
    mesh.from_pydata(verts, [], faces)
    mesh.materials.append(shell_mat)
    shell = bpy.data.objects.new("Scallop fan shell", mesh)
    bpy.context.collection.objects.link(shell)
    for face in mesh.polygons:
        face.use_smooth = True

    for rib in range(11):
        angle = math.pi * (rib + 0.5) / 11
        points = [shell_point(0.08 + 0.90 * step / 10, angle, scale * 0.025) for step in range(11)]
        make_curve("Scallop shell radial rib", points, ridge_mat, scale * 0.018, 2)


def create_ocean_surface(material):
    # A subdivided surface gives the Godot wave shader enough vertices to bend.
    x_steps, y_steps = 241, 400
    x_min, x_max = -300.0, 300.0
    y_min, y_max = -400.0, -4.0
    verts, faces = [], []
    for row in range(y_steps + 1):
        y = y_min + (y_max - y_min) * row / y_steps
        for col in range(x_steps + 1):
            x = x_min + (x_max - x_min) * col / x_steps
            verts.append((x, y, 0.025))
    row_width = x_steps + 1
    for row in range(y_steps):
        for col in range(x_steps):
            a = row * row_width + col
            b = a + 1
            c = a + row_width
            d = c + 1
            faces.append((a, b, d, c))
    mesh = bpy.data.meshes.new("SubdividedOceanSurfaceMesh")
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    mesh.materials.append(material)
    ocean = bpy.data.objects.new("OceanSurface", mesh)
    bpy.context.collection.objects.link(ocean)
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    return ocean


def build_scene():
    sand = create_sand()
    sand.name = "Warm sand with subtle color variation"

    # A narrow, darker, slightly smoother band suggests damp sand at the tide line.
    wet_mat = make_material("Damp reflective shoreline sand", (0.33, 0.22, 0.12), 0.48, 0.0)
    wet_verts, wet_faces, wet_uvs = [], [], []
    for step in range(121):
        x = -15.0 + step * 0.25
        wave = math.sin(x * 0.34) * 0.12 + math.sin(x * 0.77) * 0.035
        for row, base_y in enumerate([-3.58, -3.98]):
            wet_verts.append((x, base_y + wave, -0.035))
            wet_uvs.append((x / SAND_TILE_SIZE_M + 5.0, (base_y + wave) / SAND_TILE_SIZE_M + 5.0))
    for step in range(120):
        a = step * 2
        wet_faces.append((a, a + 2, a + 3, a + 1))
    wet_mesh = bpy.data.meshes.new("TidalDampSandBand")
    wet_mesh.from_pydata(wet_verts, [], wet_faces)
    uv_layer = wet_mesh.uv_layers.new(name="UVMap")
    for polygon in wet_mesh.polygons:
        for loop_index in polygon.loop_indices:
            uv_layer.data[loop_index].uv = wet_uvs[wet_mesh.loops[loop_index].vertex_index]
    wet_mesh.materials.append(wet_mat)
    wet_shore = bpy.data.objects.new("Damp sand at the waterline", wet_mesh)
    bpy.context.collection.objects.link(wet_shore)

    # The playable grid is drawn on the sand by the Godot scene.

    water_mat = make_material("Deep blue tropical ocean", (0.018, 0.16, 0.27), 0.24, 0.02)
    # Continue the sea well beyond the beach. Its dense mesh is animated in Godot.
    create_ocean_surface(water_mat)
    # Animated waves and shoreline foam are shaded in Godot.

    # Palms and beach props are placed as separate, replaceable Godot scenes.

    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = bpy.context.selected_objects[0]
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SOURCE_DIR, "beach_environment.blend"))
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUTPUT_DIR, "beach_environment.glb"),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
    )
    print("Wrote", os.path.join(OUTPUT_DIR, "beach_environment.glb"))


build_scene()
