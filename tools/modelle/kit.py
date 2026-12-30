"""Kleiner Modellbaukasten auf Basis von bpy (aus dem Bagger Simulator): Teile mit Fasen, geglaetteten Normalen und
eingebackenem AO. Jedes Teil bekommt nur ein Material: Die Eckpunktfarbe traegt in Rot das AO und in Gruen die Nummer
in PALETTE (siehe gg_mats.gd und fahrzeug.gdshader), so wird jedes Teil in einem Aufruf gezeichnet."""
import bpy, bmesh, math, random
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

MATS = {}
# Reihenfolge wie GGMats.PALETTE
PALETTE = ['Paint', 'Paint2', 'Dark', 'Steel', 'Track', 'Bucket', 'Rubber', 'CabIn', 'Seat', 'Rail', 'Chrome', 'GlassDark', 'Mirror', 'Lamp', 'TailLamp', 'Beacon', 'ReflRed', 'ReflWhite', 'White', 'GlowGreen', 'GlowAmber', 'GlowRed', 'Yellow', 'Belly']
def mat(name):
    if name not in MATS:
        m = bpy.data.materials.new(name); MATS[name] = m
    return MATS[name]

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()

class Part:
    """Sammelt Koerper; origin = Drehpunkt."""
    def __init__(self, name, loc=(0, 0, 0)):
        self.name, self.loc, self.obs = name, Vector(loc), []

    def _add(self, bm, material, bevel, seg=2, smooth=35):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new('m'); bm.to_mesh(me); bm.free()
        ob = bpy.data.objects.new('o', me); bpy.context.collection.objects.link(ob)
        me.materials.append(mat(material))
        bpy.context.view_layer.objects.active = ob
        for o in bpy.context.selected_objects: o.select_set(False)
        ob.select_set(True)
        if bevel > 0:
            b = ob.modifiers.new('b', 'BEVEL'); b.width = bevel; b.segments = seg; b.limit_method = 'ANGLE'; b.angle_limit = math.radians(38)
            bpy.ops.object.modifier_apply(modifier='b')
        for p in ob.data.polygons: p.use_smooth = True
        w = ob.modifiers.new('w', 'WEIGHTED_NORMAL'); w.keep_sharp = True
        bm = bmesh.new(); bm.from_mesh(ob.data)
        for e in bm.edges:
            if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(smooth): e.smooth = False
        bm.to_mesh(ob.data); bm.free()
        bpy.ops.object.modifier_apply(modifier='w')
        self.obs.append(ob); return ob

    def box(self, c, s, m='Paint', bevel=.02, rot=None, seg=2):
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        bmesh.ops.scale(bm, vec=s, verts=bm.verts)
        if rot: bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(rot[1], 3, rot[0]), verts=bm.verts)
        bmesh.ops.translate(bm, vec=c, verts=bm.verts); return self._add(bm, m, bevel, seg)

    def prism(self, pts, x0, x1, m='Paint', bevel=.02, axis='x', seg=2):
        """Polygon in (y,z), entlang x gezogen. axis='z': Polygon in (x,y), entlang z."""
        bm = bmesh.new()
        f = (lambda p, a: (a, p[0], p[1])) if axis == 'x' else ((lambda p, a: (p[0], p[1], a)) if axis == 'z' else (lambda p, a: (p[0], a, p[1])))
        a = [bm.verts.new(f(p, x0)) for p in pts]; b = [bm.verts.new(f(p, x1)) for p in pts]
        n = len(pts); bm.faces.new(a); bm.faces.new(b[::-1])
        for i in range(n): bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))
        return self._add(bm, m, bevel, seg)

    def cyl(self, p0, p1, r, m='Steel', n=20, bevel=.008, r2=None):
        p0, p1 = Vector(p0), Vector(p1); d = p1 - p0
        bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r, radius2=r if r2 is None else r2, depth=d.length)
        q = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        bmesh.ops.transform(bm, matrix=Matrix.Translation((p0 + p1) / 2) @ q, verts=bm.verts)
        return self._add(bm, m, bevel, 1)

    def tube(self, pts, r, m='Dark', n=8):
        """Rohr entlang eines Pfads (Gelaender, Schlaeuche)."""
        pts = [Vector(p) for p in pts]; bm = bmesh.new(); rings = []
        up = Vector((0.3, 0.2, 1)).normalized()
        for i, p in enumerate(pts):
            t = ((pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)])).normalized()
            a = t.cross(up); a = a.normalized() if a.length > .01 else Vector((1, 0, 0)); b = t.cross(a)
            rings.append([bm.verts.new(p + (a * math.cos(k * math.tau / n) + b * math.sin(k * math.tau / n)) * r) for k in range(n)])
        for i in range(len(rings) - 1):
            for k in range(n): bm.faces.new((rings[i][k], rings[i][(k + 1) % n], rings[i + 1][(k + 1) % n], rings[i + 1][k]))
        bm.faces.new(rings[0]); bm.faces.new(rings[-1][::-1]); return self._add(bm, m, 0)

    def lathe(self, prof, m='Rubber', n=36, c=(0, 0, 0), smooth=35, axis='x'):
        """Drehkoerper um x (oder y, z) durch c: prof = (Lage auf der Achse, Radius)"""
        bm = bmesh.new(); rings = []; c = Vector(c)
        f = {'x': lambda a, u, v: (a, u, v), 'y': lambda a, u, v: (u, a, v), 'z': lambda a, u, v: (u, v, a)}[axis]
        for a, r in prof: rings.append([bm.verts.new(c + Vector(f(a, 0, 0)))] if r < 1e-5 else [bm.verts.new(c + Vector(f(a, math.cos(k * math.tau / n) * r, math.sin(k * math.tau / n) * r))) for k in range(n)])
        for a, b in zip(rings, rings[1:]):
            for k in range(n):
                q = [a[k % len(a)], a[(k + 1) % len(a)], b[(k + 1) % len(b)], b[k % len(b)]]; q = [v for i, v in enumerate(q) if v not in q[:i]]
                if len(q) > 2: bm.faces.new(q)
        return self._add(bm, m, 0, smooth=smooth)

    def hexas(self, secs, m='Rubber', smooth=20):
        """Viele Leisten auf einmal: je Leiste eine Liste von Querschnitten mit vier Punkten"""
        bm = bmesh.new()
        for s in secs:
            v = [[bm.verts.new(p) for p in q] for q in s]
            for a, b in zip(v, v[1:]):
                for q in range(4): bm.faces.new((a[q], a[(q + 1) % 4], b[(q + 1) % 4], b[q]))
            bm.faces.new(v[0][::-1]); bm.faces.new(v[-1])
        return self._add(bm, m, 0, smooth=smooth)

    def schale(self, faces, mitte, t, aussen, innen, raster=.45):
        """Bleche aus Flaechen: innen Material innen, nach aussen (weg von mitte) um t aufgedickt"""
        bm = bmesh.new(); cache = {}; mitte = Vector(mitte)
        for f in faces: bm.faces.new([cache.setdefault(tuple(round(c, 5) for c in p), None) or cache.__setitem__(tuple(round(c, 5) for c in p), bm.verts.new(p)) or cache[tuple(round(c, 5) for c in p)] for p in f])
        bm.normal_update()
        for f in bm.faces:
            if f.normal.dot(mitte - f.calc_center_median()) < 0: f.normal_flip()
        me = bpy.data.meshes.new('m'); bm.to_mesh(me); bm.free(); ob = bpy.data.objects.new('o', me); bpy.context.collection.objects.link(ob); me.materials.append(mat(innen)); me.materials.append(mat(aussen))
        d = ob.modifiers.new('s', 'SOLIDIFY'); d.thickness = t; d.offset = -1; d.use_even_offset = True; d.material_offset = 1; d.material_offset_rim = 1
        bpy.context.view_layer.objects.active = ob; [o.select_set(False) for o in bpy.context.selected_objects]; ob.select_set(True); bpy.ops.object.modifier_apply(modifier='s')
        bm = bmesh.new(); bm.from_mesh(ob.data) # Raster fuer das AO, sonst zieht ein dunkler Eckpunkt quer ueber das Blech
        for k in range(3):
            lo, hi = min(v.co[k] for v in bm.verts), max(v.co[k] for v in bm.verts); n = round((hi - lo) / raster)
            for i in range(1, n): bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-4, plane_co=[(lo + (hi - lo) * i / n) if j == k else 0 for j in range(3)], plane_no=[float(j == k) for j in range(3)])
        bm.to_mesh(ob.data); bm.free()
        for p in ob.data.polygons: p.use_smooth = False
        self.obs.append(ob); return ob

    def beam(self, a, b, w=.07, m='Paint', w2=None, bevel=.014):
        a, b = Vector(a), Vector(b); d = b - a; bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=(w, w2 or w, d.length + w * .5), verts=bm.verts)
        bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) / 2) @ d.to_track_quat('Z', 'Y').to_matrix().to_4x4(), verts=bm.verts); return self._add(bm, m, bevel, 1)

    def bolts(self, pts, d, r=.016, h=.012, m='Steel'):
        """Sechskantschrauben: pts = Mittelpunkte auf der Flaeche, d = Richtung nach aussen"""
        d = Vector(d).normalized()
        for p in pts: p = Vector(p); self.cyl(p - d * .004, p + d * h, r, m, 6, 0)

    def quad(self, a, b, c, d, m='Glass'):
        bm = bmesh.new(); bm.faces.new([bm.verts.new(v) for v in (a, b, c, d)]); return self._add(bm, m, 0)

    def poly(self, pts, m='Glass'):
        bm = bmesh.new(); bm.faces.new([bm.verts.new(v) for v in pts]); return self._add(bm, m, 0)

    def done(self):
        for o in bpy.context.selected_objects: o.select_set(False)
        for o in self.obs: o.select_set(True)
        bpy.context.view_layer.objects.active = self.obs[0]
        if len(self.obs) > 1: bpy.ops.object.join()
        ob = bpy.context.view_layer.objects.active; ob.name = ob.data.name = self.name; ob.location = self.loc
        bpy.context.view_layer.update(); return ob

def spline(pts, n=6):
    """Catmull-Rom fuer Schlaeuche"""
    P = [Vector(p) for p in pts]; P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]; out = []
    for i in range(1, len(P) - 2):
        for k in range(n):
            t = k / n; a, b, c, d = P[i - 1:i + 3]
            out.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [P[-2]]

def offset(pts, dist, toward=None):
    """Offenen Linienzug (2D) senkrecht verschieben. toward: Punkt auf der Seite, zu der verschoben wird"""
    out = []
    for i, p in enumerate(pts):
        a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]; d = Vector((b[0] - a[0], b[1] - a[1])).normalized(); n = Vector((-d.y, d.x))
        if toward and n.dot(Vector((toward[0] - p[0], toward[1] - p[1]))) < 0: n = -n
        out.append((p[0] + n.x * dist, p[1] + n.y * dist))
    return out

def limb(cl, hw=None):
    """Umriss aus Mittellinie (y, z, halbe Hoehe)"""
    up, lo = [], []
    for i, (y, z, h) in enumerate(cl):
        a, b = cl[max(i - 1, 0)], cl[min(i + 1, len(cl) - 1)]; d = Vector((b[0] - a[0], b[1] - a[1])).normalized(); n = Vector((-d.y, d.x))
        up.append((y + n.x * h, z + n.y * h)); lo.append((y - n.x * h, z - n.y * h))
    return up + lo[::-1]

def bake_ao(obs, dist=.9, rays=32, floor=.25, extra=()):
    """AO pro Vertex per Strahlen gegen alle Teile, landet als Vertexfarbe im glTF"""
    random.seed(1); vs, fs = [], []
    for o in list(obs) + list(extra):
        if o.data.materials and all(m and m.name == 'Glass' for m in o.data.materials): continue
        b = len(vs); mw = o.matrix_world; vs += [mw @ v.co for v in o.data.vertices]
        gl = {i for i, m in enumerate(o.data.materials) if m.name == 'Glass'}
        fs += [[b + i for i in p.vertices] for p in o.data.polygons if p.material_index not in gl]
    tree = BVHTree.FromPolygons(vs, fs)
    dirs = []
    while len(dirs) < rays:
        v = Vector((random.gauss(0, 1), random.gauss(0, 1), random.gauss(0, 1)))
        if v.length > .01: dirs.append(v.normalized())
    for o in obs:
        me = o.data; ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); mw = o.matrix_world; cache = {}
        nor = [n.vector.copy() for n in me.corner_normals]
        for f in me.polygons:
            name = me.materials[f.material_index].name; idx = 0 if name == 'Glass' else PALETTE.index(name)
            for li in f.loop_indices:
                l = me.loops[li]; n = nor[li]; key = (l.vertex_index, round(n.x, 1), round(n.y, 1), round(n.z, 1))
                if key not in cache:
                    p = mw @ me.vertices[l.vertex_index].co + n * .006; occ = tot = 0
                    for d in dirs:
                        c = d.dot(n)
                        if c < 0: d = -d; c = -c
                        tot += c; h = tree.ray_cast(p, d, dist)
                        if h[0] is not None: occ += c * (1 - .6 * h[3] / dist)
                    cache[key] = max(floor, 1 - occ / max(tot, 1e-6))
                ca.data[li].color = (cache[key], idx * 8 / 255, 0, 1)
        me.color_attributes.render_color_index = 0; me.color_attributes.active_color_index = 0
        if name != 'Glass':
            me.materials.clear(); me.materials.append(mat('Alles'))
            for f in me.polygons: f.material_index = 0

def export(path):
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_apply=False, export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_texcoords=False, export_animations=False)
    n = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == 'MESH' for p in o.data.polygons); print(path, 'Dreiecke', n)
