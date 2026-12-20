"""Build the playable coastal props and isolated Meshy reference renders.

Run with Blender --background --python assets/blender/build_meshy_pack.py
The exported bottles have their origin at the center for the throw animation.
"""
import math
import os
import random
import bpy
from mathutils import Vector, Quaternion

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MODELS = os.path.join(ROOT, "assets", "models", "coastal")
REFS = os.path.join(ROOT, "assets", "meshy", "references")
os.makedirs(MODELS, exist_ok=True)
os.makedirs(REFS, exist_ok=True)
open(os.path.join(REFS, ".gdignore"), "a", encoding="utf-8").close()
random.seed(17)


def linear_color(hex_color):
    rgb = [int(hex_color[i:i+2], 16) / 255 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb)


def material(name, color, roughness=0.55, alpha=1.0, coat=0.0):
    mat = bpy.data.materials.new(name)
    rgb = linear_color(color)
    mat.diffuse_color = (*rgb, alpha)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Alpha"].default_value = alpha
    shader.inputs["Coat Weight"].default_value = coat
    if alpha < 1:
        mat.surface_render_method = "DITHERED"
    return mat


def mesh_object(name, vertices, faces, mat, smooth=True):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for face in mesh.polygons:
        face.use_smooth = smooth
    return obj


def ball(name, location, scale, mat):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(mat)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj


def lathe(name, profile, mat, segments=64):
    verts, faces = [], []
    for radius, z in profile:
        for i in range(segments):
            a = math.tau * i / segments
            verts.append((radius * math.cos(a), radius * math.sin(a), z))
    for row in range(len(profile) - 1):
        for i in range(segments):
            a = row * segments + i
            b = row * segments + (i + 1) % segments
            faces.append((a, b, b + segments, a + segments))
    return mesh_object(name, verts, faces, mat)


def tube(name, points, radii, mat, sides=9, irregular=0.0):
    verts, faces = [], []
    points = [Vector(p) for p in points]
    for i, p in enumerate(points):
        tangent = (points[min(i + 1, len(points)-1)] - points[max(i-1, 0)]).normalized()
        ref = Vector((0, 0, 1)) if abs(tangent.z) < 0.9 else Vector((0, 1, 0))
        u = tangent.cross(ref).normalized()
        v = tangent.cross(u).normalized()
        for j in range(sides):
            a = math.tau * j / sides
            r = radii[i] * (1 + irregular * math.sin(j * 2.7 + i * 0.9))
            verts.append(tuple(p + r * (u * math.cos(a) + v * math.sin(a))))
    for i in range(len(points)-1):
        for j in range(sides):
            a = i * sides + j
            b = i * sides + (j + 1) % sides
            faces.append((a, b, b+sides, a+sides))
    faces.append(tuple(reversed(range(sides))))
    faces.append(tuple((len(points)-1)*sides + j for j in range(sides)))
    return mesh_object(name, verts, faces, mat)


def bottle(sparkling):
    pet = material("PET claro", "82cce5", 0.19, 0.30, 0.35)
    water = material("Água", "79c6e4" if sparkling else "a0d6e6", 0.22, 0.46, 0.2)
    label = material("Rótulo", "0daba8" if sparkling else "ef5389", 0.48)
    accent = material("Faixa", "ffc84f" if sparkling else "ff8c98", 0.48)
    cap = material("Tampa", "f58c23" if sparkling else "20b9aa", 0.42)
    ink = material("Ícone creme", "fff2d6", 0.45)
    profile = [(0.0,-.60),(.16,-.60),(.23,-.58),(.265,-.53),(.27,-.46),
               (.27,-.40),(.26,-.38),(.27,-.35),(.27,-.29),(.26,-.27),
               (.27,-.24),(.27,.04),(.26,.12),(.23,.19),(.16,.25),
               (.112,.30),(.108,.48),(.126,.50),(.126,.53),(0,.53)]
    lathe("BottleShell", profile, pet)
    lathe("WaterInside", [(0,-.55),(.215,-.55),(.237,-.51),(.237,.09),(.22,.14),(0,.14)], water)
    lathe("WrapLabel", [(.272,-.24),(.279,-.23),(.279,.035),(.272,.045)], label)
    lathe("LabelBottom", [(.281,-.23),(.281,-.195)], accent)
    lathe("LabelTop", [(.281,.015),(.281,.04)], accent)
    lathe("NeckRing", [(.11,.46),(.13,.47),(.13,.50),(.11,.51)], cap)
    lathe("Cap", [(0,.515),(.13,.515),(.137,.53),(.137,.64),(.12,.66),(0,.66)], cap)
    for i in range(28):
        a = math.tau*i/28
        ball("CapRib", (.137*math.cos(a), .137*math.sin(a), .582), (.008,.008,.047), cap)
    # Label artwork faces +Y, visible from the reference camera.
    if sparkling:
        for x, z, r in [(-.12,-.08,.046),(.015,-.11,.035),(.12,-.045,.026),(-.045,-.025,.020)]:
            y = math.sqrt(max(.001, .281**2-x*x)) + .004
            pts = [(x+r*math.cos(t*math.tau/32), y, z+r*math.sin(t*math.tau/32)) for t in range(33)]
            tube("BubbleIcon", pts, [.007]*len(pts), ink, 6)
        bubble = material("Bolhas", "e2f7ff", 0.2, .72)
        for i in range(15):
            a = random.random()*math.tau
            z = random.uniform(.07,.20)
            r = random.uniform(.009,.021)
            ball("Carbonation", (.19*math.cos(a),.19*math.sin(a),z), (r,r,r), bubble)
    else:
        pts = [(0,.285,.012),(-.066,.285,-.065),(-.062,.285,-.12),(0,.285,-.15),
               (.062,.285,-.12),(.066,.285,-.065),(0,.285,.012)]
        tube("DropIcon", pts, [.010]*len(pts), ink, 8)
        pts = [(x,.282,-.165+.012*math.cos(x*20)) for x in [-.13,-.09,-.045,0,.045,.09,.13]]
        tube("WaveIcon", pts, [.007]*len(pts), ink, 6)


def palm():
    bark = material("Tronco", "91613c", .85)
    ring = material("Anéis", "68442b", .9)
    greens = [material("Folha verde", "4a9135", .72), material("Folha clara", "78ae3d", .72)]
    coconut = material("Coco", "809738", .78)
    height = 3.8
    pts = [(0.35*(i/16)**1.6, 0, height*i/16) for i in range(17)]
    tube("PalmTrunk", pts, [.20*(1-i/20)+.055 for i in range(17)], bark, 14, .10)
    for i in range(1,16):
        z = height*i/16
        cx = .35*(i/16)**1.6
        rad = .20*(1-i/20)+.058
        pts_ring = [(cx+rad*math.cos(j*math.tau/24),rad*math.sin(j*math.tau/24),z) for j in range(25)]
        tube("TrunkRing", pts_ring, [.010]*25, ring, 5)
    crown = Vector((.35,0,height))
    for i in range(4):
        a = i*math.tau/4
        ball("Coconut", crown+Vector((.16*math.cos(a),.16*math.sin(a),-.16)), (.14,.14,.18), coconut)
    for i in range(12):
        a = math.tau*i/12+.15
        direction = Vector((math.cos(a),math.sin(a),0))
        side = Vector((-math.sin(a),math.cos(a),0))
        length = 2.15 + .24*math.sin(i*2.1)
        def center(t):
            return direction*(length*t) + Vector((0,0,.28*math.sin(math.pi*t)-.72*t*t))
        verts, faces = [], []
        for j in range(13):
            t = j/12
            c = center(t)
            w = .045*(1-t)+.012
            verts += [tuple(c+side*w),tuple(c-side*w)]
        for j in range(12):
            k = 2*j
            faces.append((k,k+1,k+3,k+2))
        for j in range(1,13):
            t = j/14
            start = center(t)
            span = .25+.46*math.sin(math.pi*t)
            for sign in (-1,1):
                end = start + side*sign*span + direction*.19 + Vector((0,0,-.10-.17*t))
                k = len(verts)
                for qn in range(5):
                    q = qn/4
                    c = start.lerp(end,q) + Vector((0,0,-.035*math.sin(math.pi*q)))
                    w = direction*(.095*(1-q)**.8)
                    verts += [tuple(c+w),tuple(c-w)]
                for qn in range(4):
                    b = k+qn*2
                    faces.append((b,b+1,b+3,b+2))
        leaf = mesh_object("WindFrond_%02d" % i, verts, faces, greens[i%2])
        leaf.location = crown


def shell():
    mat = material("Concha coral", "e9a68e", .48, 1, .15)
    edge = material("Nácar", "ffe4c1", .42)
    verts, faces = [], []
    rings, sides = 16, 48
    for i in range(rings+1):
        t = .015+.985*i/rings
        for j in range(sides+1):
            a = math.pi*j/sides
            ridge = math.cos(a*22)
            r = t*(1+.035*ridge*t**4)
            verts.append((.27*r*math.cos(a), .24*r*math.sin(a)-.10,
                          .015+.11*math.sqrt(max(0,1-t*t))+.013*ridge*t))
    for i in range(rings):
        for j in range(sides):
            a = i*(sides+1)+j
            faces.append((a,a+1,a+sides+2,a+sides+1))
    mesh_object("Scallop", verts, faces, mat)
    for j in range(1,11):
        a = math.pi*j/11
        pts = []
        for i in range(10):
            t = .12+.85*i/9
            pts.append((.27*t*math.cos(a),.24*t*math.sin(a)-.10,.02+.11*math.sqrt(max(0,1-t*t))))
        tube("ShellRib",pts,[.004]*10,edge,5)


def starfish():
    mat = material("Estrela coral", "ed7745", .78)
    dots = material("Nódulos", "ffad68", .75)
    verts, faces = [], []
    n = 100
    for row in range(9):
        t = row/8
        for j in range(n):
            a = math.tau*j/n
            tip = ((1+math.cos(5*a))/2)**2.8
            r = t*(.13+.20*tip)
            verts.append((r*math.cos(a),r*math.sin(a),.018+.075*(1-t*t)+.018*tip*(1-t)))
    for row in range(8):
        for j in range(n):
            a=row*n+j; b=row*n+(j+1)%n
            faces.append((a,b,b+n,a+n))
    mesh_object("Starfish",verts,faces,mat)
    for arm in range(5):
        a=math.tau*arm/5
        for i in range(1,7):
            r=.035*i
            ball("StarNodule",(r*math.cos(a),r*math.sin(a),.095-.15*r),(.011,.011,.009),dots)


def driftwood():
    wood=material("Madeira salgada", "a77a52", .9)
    light=material("Madeira clara", "c29669", .91)
    pts=[(-.95,0,.13),(-.67,.02,.17),(-.33,.08,.20),(0,.12,.21),(.35,.19,.19),(.68,.27,.16),(.98,.39,.15)]
    tube("DriftwoodMain",pts,[.10,.15,.17,.18,.14,.11,.065],wood,13,.22)
    tube("DriftwoodBranch",[pts[2],(-.41,.33,.28),(-.55,.57,.32),(-.77,.75,.34)],
         [.11,.095,.064,.025],wood,10,.2)
    tube("DriftwoodBranch",[pts[4],(.42,-.02,.26),(.58,-.24,.30),(.75,-.36,.31)],
         [.09,.072,.045,.02],light,9,.2)
    for i in range(4):
        off=(i-1.5)*.045
        line=[(p[0],p[1]+off,p[2]+.13-abs(off)*.2) for p in pts[1:-1]]
        tube("WoodGrain",line,[.008]*len(line),light,5)


def sea_glass():
    mat=material("Vidro de mar", "58b8a8", .24, .76, .4)
    obj=ball("SeaGlass",(0,0,.055),(.16,.11,.065),mat)
    obj.rotation_euler[2]=.35


def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def export_and_render(name):
    objects = list(bpy.context.scene.objects)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(MODELS,name+".glb"), export_format="GLB",
                              use_selection=True, export_yup=True, export_apply=True)
    bpy.context.view_layer.update()
    corners=[obj.matrix_world @ Vector(c) for obj in objects if obj.type == "MESH" for c in obj.bound_box]
    lo=Vector(tuple(min(p[i] for p in corners) for i in range(3)))
    hi=Vector(tuple(max(p[i] for p in corners) for i in range(3)))
    center=(lo+hi)*.5
    size=max(hi-lo)
    floor=material("Fundo neutro", "c4b9a9", .95)
    bpy.ops.mesh.primitive_plane_add(size=size*200, location=(center.x,center.y,lo.z-.015*size))
    bpy.context.object.data.materials.append(floor)
    world=bpy.data.worlds.new("Estúdio")
    world.use_nodes=True
    world.node_tree.nodes["Background"].inputs["Color"].default_value=(.55,.60,.66,1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value=.45
    bpy.context.scene.world=world
    for pos, power, radius in [((2,3,4),480,3),((-3,1,2),230,3),((0,-3,3),360,2)]:
        bpy.ops.object.light_add(type="AREA",location=center+Vector(pos)*size)
        light=bpy.context.object
        light.data.energy=power*size*size
        light.data.shape="DISK"; light.data.size=radius*size
        light.rotation_euler=(center-light.location).to_track_quat("-Z","Y").to_euler()
    bpy.ops.object.camera_add(location=center+Vector((2.0,4.5,2.5))*size)
    camera=bpy.context.object
    camera.rotation_euler=(center-camera.location).to_track_quat("-Z","Y").to_euler()
    camera.data.type="ORTHO"; camera.data.ortho_scale=size*1.65
    scene=bpy.context.scene; scene.camera=camera
    scene.render.engine="BLENDER_EEVEE"
    scene.render.resolution_x=1024; scene.render.resolution_y=1024; scene.render.resolution_percentage=100
    scene.eevee.taa_render_samples=48
    scene.view_settings.view_transform="AgX"
    scene.view_settings.look="AgX - Medium High Contrast"
    scene.render.image_settings.file_format="PNG"
    scene.render.filepath=os.path.join(REFS,name+".png")
    bpy.ops.render.render(write_still=True)
    print("Wrote",name)


for name, build in [("bottle_still",lambda: bottle(False)),("bottle_sparkling",lambda: bottle(True)),
                    ("palm",palm),("shell",shell),("starfish",starfish),
                    ("driftwood",driftwood),("sea_glass",sea_glass)]:
    clear()
    build()
    export_and_render(name)
