"""Prepara el modelo del primer coche para el juego.
Origen: "Car Concept" (Eric Chadwick / Darmstadt Graphics Group, CC-BY 4.0), basado en un modelo CC0 de Unity Fan.
Uso: python build_car.py <CarConcept.glb> <salida.glb>
Cambios: proporciones, eliminación de logotipos, piezas agrupadas por función, ejes alineados, faldones/alerón/escapes propios."""
import bpy, bmesh, sys, math
from mathutils import Matrix, Vector, Euler
src, out = sys.argv[1], sys.argv[2]
SX = 0.93                      # el original mide 2.22 m de ancho
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
sc = bpy.context.scene
for o in list(sc.objects):     # sin variantes ni animaciones
    o.animation_data_clear()
bpy.context.view_layer.update()

DROP = {'InteriorSteeringEmblem', 'License Plate'}
WHEEL_KEEP = 'WheelRearL'
objs = {o.name: o for o in sc.objects}
groups = {}
def g(name, o): groups.setdefault(name, []).append(o)
for n, o in objs.items():
    if o.type != 'MESH' or n in DROP: continue
    p = o.parent.name if o.parent else ''
    if p.startswith('Wheel'):
        if p != WHEEL_KEEP: continue
        if 'BrakePad' in n: g('Caliper', o)
        elif 'BrakeDisc' in n: g('Disc', o)
        elif 'Rim' in n: g('Rim', o)
        else: g('Tyre', o)
    elif n.startswith('InteriorSteeringWheel'): g('SteeringWheel', o)
    elif n.startswith('InteriorPedalAccel'): g('PedalAccel', o)
    elif n.startswith('InteriorPedalBrake'): g('PedalBrake', o)
    elif n.startswith('BodyDoorL') or n.startswith('InteriorDoorL'): g('DoorL', o)
    elif n.startswith('BodyDoorR') or n.startswith('InteriorDoorR'): g('DoorR', o)
    elif n.startswith('BodyHood') or n == 'BodyHeadlights': g('Hood', o)
    elif n == 'BodyWindshieldWipers': g('Wipers', o)      # aparte: se oculta desde dentro
    elif n.startswith('Interior') or n == 'BodyWindshieldGasket': g('Interior', o)
    else: g('Body', o)

pivots = {'SteeringWheel': objs['InteriorSteeringWheel01'], 'PedalAccel': objs['InteriorPedalAccel'],
          'PedalBrake': objs['InteriorPedalBrake'], 'DoorL': objs['BodyDoorLColor1'], 'DoorR': objs['BodyDoorRColor1'],
          'Hood': objs['BodyHood']}
FLIP = Matrix.Rotation(math.pi, 4, 'Z')          # el frente pasa a -Z en Godot
wheel_m = objs[WHEEL_KEEP].matrix_world.copy()
made = {}
for name, lst in groups.items():
    verts_total = 0
    dup = []
    is_wheel = name in ('Tyre', 'Rim', 'Disc', 'Caliper')
    for o in lst:
        c = o.copy(); c.data = o.data.copy(); c.parent = None; sc.collection.objects.link(c)
        if o.name == 'BodyWindshieldWipers':      # 24 000 triangulos en unas escobillas
            c.matrix_world = o.matrix_world.copy()
            m = c.modifiers.new('d', 'DECIMATE'); m.ratio = 0.30
        if is_wheel:
            # el conjunto original viene girado: se alinea con el eje X y centro en el buje
            mw = wheel_m.inverted() @ o.matrix_world
            c.matrix_world = mw
        else:
            c.matrix_world = o.matrix_world.copy()
        dup.append(c)
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action='DESELECT')
    for c in dup: c.select_set(True)
    bpy.context.view_layer.objects.active = dup[0]
    bpy.ops.object.convert(target='MESH')
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(dup) > 1: bpy.ops.object.join()
    r = bpy.context.view_layer.objects.active
    r.name = name; r.data.name = name
    if not is_wheel:
        piv = pivots.get(name)
        pm = Matrix.Identity(4)
        if piv:
            pm = piv.matrix_world.copy()
            loc, rot, _ = pm.decompose()
            pm = Matrix.Translation(loc)
        r.data.transform(pm.inverted())
        if name == 'SteeringWheel':   # en el original el volante está girado 15 grados sobre la columna
            r.data.transform(Matrix.Rotation(math.radians(15), 4, Vector((0, 0.9293, 0.3694))))
        s = Matrix.Identity(4)
        if name not in ('SteeringWheel', 'PedalAccel', 'PedalBrake'): s = Matrix.Scale(SX, 4, (1, 0, 0))
        r.data.transform(FLIP @ s)
        loc = pm.translation.copy(); loc.x *= SX
        r.matrix_world = Matrix.Translation(FLIP @ loc)
    made[name] = r
for o in list(sc.objects):
    if o.name not in made or made[o.name] is not o: bpy.data.objects.remove(o)
for n, r in made.items():
    ps = [v.co for v in r.data.vertices]
    mn = [round(min(p[i] for p in ps), 3) for i in range(3)]; mx = [round(max(p[i] for p in ps), 3) for i in range(3)]
    r.data.calc_loop_triangles()
    print(n, 'tris', len(r.data.loop_triangles), 'loc', [round(x, 3) for x in r.location], mn, mx, [m.name for m in r.data.materials])
# --- Zaga propia: barra de luz ceñida a la carrocería, matrícula y salidas de escape ---
from mathutils.bvhtree import BVHTree
import bmesh
bm0 = bmesh.new(); bm0.from_mesh(made['Body'].data); tree = BVHTree.FromBMesh(bm0)
def rear(x, h):
    hit = tree.ray_cast(Vector((x, -4.0, h)), Vector((0, 1, 0)))
    return hit[0] if hit[0] is not None else None
def mat(n):
    m = bpy.data.materials.get(n)
    return m if m else bpy.data.materials.new(n)
bm = bmesh.new(); uvl = bm.loops.layers.uv.new('UVMap'); mats = [mat('Tail Bezel'), mat('Brakelight'), mat('Plate'), mat('Exhaust')]
def band(rows, off, mi, xmax, n=72):
    grid = []
    for i in range(n + 1):
        x = -xmax + 2 * xmax * i / n
        col = []
        for h in rows:
            p = rear(x, h)
            col.append(None if p is None or p.y > -1.55 else bm.verts.new((p.x, p.y - off, p.z)))
        grid.append(col)
    for a, b in zip(grid, grid[1:]):
        for k in range(len(rows) - 1):
            q = [a[k], b[k], b[k + 1], a[k + 1]]
            if all(q):
                f = bm.faces.new(q); f.material_index = mi; f.smooth = True
H = 0.735
band([H - .036, H - .018, H, H + .018, H + .036], .004, 0, .90)
band([H - .011, H, H + .011], .008, 1, .885)
pc, pt = rear(0, .50), rear(0, .61)
y = min(pc.y, pt.y) - .012
q = [bm.verts.new(v) for v in ((-.26, y, .50), (.26, y, .50), (.26, y, .61), (-.26, y, .61))]
f = bm.faces.new(q); f.material_index = 2
for l, uv in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))): l[uvl].uv = uv
for sx in (-1, 1):
    for dx in (.30, .42):
        c = rear(sx * dx, .335); yb = (c.y if c else -1.85) - .035; N = 28
        def ring(r, yy): return [bm.verts.new((sx * dx + r * math.cos(t * math.tau / N), yy, .335 + r * math.sin(t * math.tau / N))) for t in range(N)]
        rs = [ring(.050, yb + .16), ring(.050, yb), ring(.043, yb - .003), ring(.040, yb + .14)]
        for ra, rb in zip(rs, rs[1:]):
            for t in range(N):
                ff = bm.faces.new((ra[t], ra[(t + 1) % N], rb[(t + 1) % N], rb[t])); ff.material_index = 3; ff.smooth = True
        ff = bm.faces.new(rs[-1]); ff.material_index = 0
bmesh.ops.recalc_face_normals(bm, faces=[ff for ff in bm.faces if ff.material_index == 3])
for ff in bm.faces:
    ff.normal_update()
    if ff.material_index < 3 and ff.normal.y > 0: ff.normal_flip()
me = bpy.data.meshes.new('Tail'); bm.to_mesh(me)
for m in mats: me.materials.append(m)
o = bpy.data.objects.new('Tail', me); bpy.context.scene.collection.objects.link(o); made['Tail'] = o
print('Tail', len(me.polygons), 'caras')
bpy.ops.object.select_all(action='SELECT')
for m in bpy.data.materials:                      # los materiales se crean en Godot
    m.use_nodes = True; m.node_tree.nodes.clear()
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_materials='EXPORT', export_tangents=True, export_yup=True, export_animations=False)
