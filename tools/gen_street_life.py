#!/usr/bin/env python3
"""Mobiliario para ir a pie: banco, quiosco de café, terraza, papelera y catalejo. Todo original. Uso: /opt/bl/bin/python tools/gen_street_life.py"""
import bpy, math, os, sys
from mathutils import Vector
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "props", "calle.glb")
bpy.ops.wm.read_factory_settings(use_empty=True)
MAT = {}
def mat(n, c, r=0.6, m=0.0, e=0.0, a=1.0):
    if n in MAT: return MAT[n]
    x = bpy.data.materials.new(n); x.use_nodes = True
    b = x.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = r; b.inputs["Metallic"].default_value = m
    if e: b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = e
    if a < 1: b.inputs["Alpha"].default_value = a
    MAT[n] = x; return x
WOOD = mat("Madera", (0.26, 0.13, 0.06), 0.62); IRON = mat("Hierro", (0.035, 0.05, 0.045), 0.45, 0.6); STEEL = mat("Acero", (0.62, 0.63, 0.64), 0.28, 1.0)
GREEN = mat("Verde", (0.03, 0.13, 0.10), 0.4); CREAM = mat("Crema", (0.78, 0.72, 0.58), 0.55); RED = mat("Toldo", (0.55, 0.07, 0.05), 0.8); WHITE = mat("Blanco", (0.85, 0.84, 0.80), 0.7)
DARK = mat("Oscuro", (0.03, 0.03, 0.035), 0.5); GLOW = mat("Luz", (1.0, 0.72, 0.38), 0.5, 0, 2.2); GLASS = mat("Cristal", (0.10, 0.13, 0.14), 0.08, 0.2); STONE = mat("Granito", (0.36, 0.35, 0.34), 0.85); BLUE = mat("Azul", (0.05, 0.16, 0.30), 0.35, 0.3)
parts = []
def fin(o, m, bev=0.0, seg=2, smooth=True):
    o.data.materials.clear(); o.data.materials.append(m)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bev:
        b = o.modifiers.new("b", "BEVEL"); b.width = bev; b.segments = seg; b.limit_method = 'ANGLE'; b.harden_normals = False
        bpy.ops.object.modifier_apply(modifier="b")
    if smooth: bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    parts.append(o); return o
def box(c, s, m, bev=0.008, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=rot); o = bpy.context.object; o.scale = s; return fin(o, m, bev)
def cyl(c, r, h, m, n=20, rot=(0, 0, 0), bev=0.0, r2=None):
    if r2 is None: bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=h, vertices=n, location=c, rotation=rot)
    else: bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r2, depth=h, vertices=n, location=c, rotation=rot)
    return fin(bpy.context.object, m, bev)
def tube(pts, r, m, res=6):
    cu = bpy.data.curves.new("t", "CURVE"); cu.dimensions = '3D'; cu.bevel_depth = r; cu.bevel_resolution = 3; cu.resolution_u = res; cu.use_fill_caps = True
    s = cu.splines.new("NURBS"); s.points.add(len(pts) - 1)
    for p, q in zip(s.points, pts): p.co = (*q, 1)
    s.use_endpoint_u = True; s.order_u = 3
    o = bpy.data.objects.new("t", cu); bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.ops.object.convert(target='MESH')
    return fin(bpy.context.object, m)
def text(t, c, size, m, rot):
    bpy.ops.object.text_add(location=c, rotation=rot); o = bpy.context.object; o.data.body = t; o.data.size = size; o.data.extrude = 0.012; o.data.align_x = 'CENTER'; o.data.align_y = 'CENTER'; o.data.resolution_u = 3
    f = os.path.join(os.path.dirname(OUT), "..", "fonts", "Inter-Black.ttf")
    for q in FONTS:
        if os.path.exists(q): o.data.font = bpy.data.fonts.load(q); break
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.ops.object.convert(target='MESH')
    return fin(bpy.context.object, m, smooth=False)
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
FONTS = [os.path.join(d, f) for d, _, fs in os.walk(os.path.join(R, "assets")) for f in fs if f.lower().endswith((".ttf", ".otf")) and ("Black" in f or "Bold" in f)]
def done(name):
    global parts
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); bpy.ops.object.join()
    o = bpy.context.object; o.name = name; o.data.name = name; bpy.context.scene.cursor.location = (0, 0, 0); bpy.ops.object.origin_set(type='ORIGIN_CURSOR'); parts = []
    print(name, len(o.data.polygons)); return o
# En Blender: x a lo ancho, -y hacia delante (en Godot +z), z arriba. El banco mira hacia -y.
def bench():
    for i in range(5): box((0, -0.40 + i * 0.105, 0.445 - 0.006 * i), (1.80, 0.085, 0.034), WOOD, 0.007)
    for i in range(4):
        a = math.radians(-14); z = 0.56 + i * 0.105
        box((0, 0.115 + (z - 0.45) * 0.25, z), (1.80, 0.032, 0.085), WOOD, 0.007, (a, 0, 0))
    for x in (-0.72, 0.72):
        tube([(x, -0.46, 0.0), (x, -0.44, 0.20), (x, -0.42, 0.40), (x, -0.20, 0.42), (x, 0.06, 0.40), (x, 0.12, 0.60), (x, 0.21, 0.93)], 0.021, IRON)
        tube([(x, 0.20, 0.0), (x, 0.14, 0.20), (x, 0.06, 0.40)], 0.021, IRON)
        tube([(x, -0.42, 0.40), (x, -0.46, 0.62), (x, -0.36, 0.68), (x, 0.0, 0.66), (x, 0.13, 0.64)], 0.018, IRON)
        for y in (-0.46, 0.20): cyl((x, y, 0.012), 0.045, 0.024, IRON, 14)
    done("Banco")
def kiosk():
    w, d, h = 2.6, 1.9, 2.45
    box((0, 0, 0.06), (w + 0.1, d + 0.1, 0.12), STONE, 0.01)
    box((0, 0, 0.62), (w, d, 1.0), GREEN, 0.03)
    for x in (-0.86, 0, 0.86): box((x, -d / 2 - 0.012, 0.62), (0.74, 0.03, 0.74), GREEN, 0.012)
    box((0, -d / 2 - 0.10, 1.135), (w + 0.12, 0.44, 0.05), WOOD, 0.012)
    for x in (-w / 2 + 0.05, w / 2 - 0.05):
        for y in (-d / 2 + 0.05, d / 2 - 0.05): box((x, y, 1.75), (0.10, 0.10, 1.35), GREEN, 0.012)
    box((0, d / 2 - 0.05, 1.75), (w - 0.1, 0.05, 1.3), CREAM, 0.004)
    for x in (-w / 2 + 0.03, w / 2 - 0.03): box((x, 0.1, 1.75), (0.03, d - 0.4, 1.2), GLASS, 0.002)
    box((0, d / 2 - 0.25, 1.55), (w - 0.3, 0.30, 0.03), WOOD, 0.004); box((0, d / 2 - 0.25, 1.95), (w - 0.3, 0.30, 0.03), WOOD, 0.004)
    for i in range(12):
        cyl((-1.05 + i * 0.19, d / 2 - 0.25, 1.62 + 0.0), 0.04, 0.11, [WHITE, RED, CREAM, BLUE][i % 4], 12); cyl((-1.02 + i * 0.185, d / 2 - 0.25, 2.03), 0.045, 0.14, [CREAM, DARK, WHITE][i % 3], 12)
    box((0.66, -0.36, 1.36), (0.62, 0.42, 0.40), STEEL, 0.03); box((0.66, -0.585, 1.42), (0.50, 0.03, 0.14), DARK, 0.004)
    for x in (0.52, 0.80): cyl((x, -0.60, 1.29), 0.03, 0.10, STEEL, 12); cyl((x, -0.60, 1.20), 0.035, 0.07, WHITE, 12)
    box((-0.62, -0.62, 1.30), (0.80, 0.34, 0.26), GLASS, 0.012)
    for i in range(6): cyl((-0.92 + (i % 3) * 0.30, -0.68 + (i // 3) * 0.13, 1.22), 0.06, 0.05, WOOD, 12, bev=0.01)
    box((0, 0, h), (w + 0.24, d + 0.24, 0.10), GREEN, 0.02)
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=1.95, radius2=0.25, depth=0.52, location=(0, 0, h + 0.31), rotation=(0, 0, math.pi / 4)); o = bpy.context.object; o.scale = (1.0, 1.0, 1.0); fin(o, GREEN, 0.02, smooth=False)
    cyl((0, 0, h + 0.66), 0.07, 0.18, STEEL, 14, r2=0.02)
    n = 13
    for i in range(n): box((-w / 2 - 0.05 + (i + 0.5) * (w + 0.1) / n, -d / 2 - 0.46, h - 0.17), ((w + 0.1) / n, 0.98, 0.022), RED if i % 2 == 0 else WHITE, 0.0, (math.radians(17), 0, 0))
    for i in range(n): box((-w / 2 - 0.05 + (i + 0.5) * (w + 0.1) / n, -d / 2 - 0.935, h - 0.395), ((w + 0.1) / n, 0.016, 0.17), RED if i % 2 == 0 else WHITE, 0.0)
    box((0, -d / 2 - 0.14, h + 0.23), (1.5, 0.06, 0.40), DARK, 0.02); text("CAFÉ", (0, -d / 2 - 0.185, h + 0.235), 0.34, GLOW, (math.pi / 2, 0, 0))
    box((0, -0.1, h - 0.07), (1.7, 0.10, 0.03), GLOW, 0.004)
    box((-1.75, -1.15, 0.45), (0.50, 0.03, 0.80), DARK, 0.012, (math.radians(-12), 0, 0)); box((-1.75, -0.98, 0.45), (0.50, 0.03, 0.80), DARK, 0.012, (math.radians(12), 0, 0))
    for i, z in enumerate((0.68, 0.58, 0.48, 0.38)): box((-1.75, -1.168 - (0.45 - z) * -0.21, z), (0.34 - 0.05 * (i % 2), 0.004, 0.022), WHITE, 0.0, (math.radians(-12), 0, 0))
    done("Quiosco")
def table():
    cyl((0, 0, 0.72), 0.34, 0.03, STEEL, 28, bev=0.008); cyl((0, 0, 0.36), 0.025, 0.72, IRON, 12); cyl((0, 0, 0.015), 0.20, 0.03, IRON, 24, bev=0.006)
    for s in (-1, 1):
        x = 0.62 * s
        cyl((x, 0, 0.45), 0.20, 0.025, WOOD, 22, bev=0.006)
        for a in range(4):
            q = math.pi / 4 + a * math.pi / 2; tube([(x + 0.15 * math.cos(q), 0.15 * math.sin(q), 0.45), (x + 0.21 * math.cos(q), 0.21 * math.sin(q), 0.0)], 0.011, IRON)
        tube([(x + 0.17 * s, -0.16, 0.44), (x + 0.23 * s, -0.17, 0.72), (x + 0.24 * s, 0, 0.86), (x + 0.23 * s, 0.17, 0.72), (x + 0.17 * s, 0.16, 0.44)], 0.012, IRON); box((x + 0.235 * s, 0, 0.72), (0.016, 0.24, 0.14), WOOD, 0.005)
    cyl((0.10, 0.05, 0.765), 0.035, 0.06, WHITE, 14); cyl((-0.12, -0.08, 0.765), 0.035, 0.06, WHITE, 14)
    cyl((0, 0, 1.45), 0.018, 1.5, WHITE, 10)
    for i in range(8):
        a0, a1 = i * math.pi / 4, (i + 1) * math.pi / 4
        me = bpy.data.meshes.new("s"); top = (0, 0, 2.32); p = [(1.12 * math.cos(a0), 1.12 * math.sin(a0), 1.98), (1.12 * math.cos(a1), 1.12 * math.sin(a1), 1.98)]
        q = [(x, y, z - 0.14) for x, y, z in p]
        me.from_pydata([top, *p, *q], [], [(0, 1, 2), (1, 3, 4, 2), (2, 1, 0), (2, 4, 3, 1)]); o = bpy.data.objects.new("s", me); bpy.context.collection.objects.link(o); fin(o, RED if i % 2 else WHITE, smooth=False)
    done("Terraza")
def bin_():
    cyl((0, 0, 0.45), 0.20, 0.72, GREEN, 24, bev=0.012); cyl((0, 0, 0.05), 0.17, 0.10, IRON, 20)
    for z in (0.22, 0.45, 0.68): cyl((0, 0, z), 0.207, 0.022, STEEL, 24)
    cyl((0, 0, 0.93), 0.22, 0.05, IRON, 24, bev=0.012); cyl((0, 0, 0.855), 0.15, 0.10, DARK, 18)
    done("Papelera")
def scope():
    cyl((0, 0, 0.03), 0.24, 0.06, STONE, 28, bev=0.01); cyl((0, 0, 0.60), 0.055, 1.12, BLUE, 18); cyl((0, 0, 1.14), 0.085, 0.06, STEEL, 20)
    box((0, 0, 1.34), (0.34, 0.30, 0.24), BLUE, 0.06)
    for x in (-0.085, 0.085):
        cyl((x, -0.24, 1.37), 0.060, 0.26, BLUE, 20, (math.pi / 2, 0, 0)); cyl((x, -0.372, 1.37), 0.048, 0.01, GLASS, 20, (math.pi / 2, 0, 0)); cyl((x, 0.185, 1.37), 0.032, 0.09, DARK, 16, (math.pi / 2, 0, 0))
    box((0, 0.155, 1.25), (0.07, 0.02, 0.05), STEEL, 0.004)
    tube([(-0.17, 0.02, 1.32), (-0.27, 0.06, 1.30), (-0.27, 0.20, 1.30)], 0.014, STEEL); tube([(0.17, 0.02, 1.32), (0.27, 0.06, 1.30), (0.27, 0.20, 1.30)], 0.014, STEEL)
    done("Catalejo")
bench(); kiosk(); table(); bin_(); scope()
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_apply=True, export_yup=True, export_tangents=False)
print(os.path.getsize(OUT))
