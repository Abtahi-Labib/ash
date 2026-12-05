"""
bkit.py - small helper library for building Ash's arena props in Blender
with Python (no clicking). Used by tools/blender/build_arena_props.py.

Everything is built with bmesh (fast) into ONE mesh object per prop, with a
few named materials ("M_Bark", "M_Blossom", ...). Godot replaces materials
whose names start with "M_" with its own (alpha-scissor blossoms, banner sway
shader, glowing lantern windows), so colours here are only a preview.

Blender is Z-up; the glTF exporter converts to Godot's Y-up automatically
(Blender +Y becomes Godot -Z, i.e. "away from the camera").
"""
import math
import random

import bmesh
import bpy
from mathutils import Matrix, Vector, noise


# ---------------------------------------------------------------- scene

def reset():
    """Empty scene (factory settings, no default cube)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, roughness=0.85, emission=None, metallic=0.0):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if emission is not None:
            bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
            bsdf.inputs["Emission Strength"].default_value = 2.0
    return m


class Builder:
    """Collects geometry for one object in a bmesh, with per-face materials,
    UVs and vertex colours."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.col = self.bm.loops.layers.color.new("Col")
        self.materials = []

    def mat_index(self, mat):
        if mat not in self.materials:
            self.materials.append(mat)
        return self.materials.index(mat)

    def _finish_faces(self, faces, mat, color=(1, 1, 1)):
        idx = self.mat_index(mat)
        for f in faces:
            f.material_index = idx
            f.smooth = True
            for loop in f.loops:
                loop[self.col] = (*color, 1.0)

    @staticmethod
    def _faces_of(verts):
        faces = set()
        for v in verts:
            faces.update(v.link_faces)
        return faces

    # ------------------------------------------------------------ primitives

    def tube(self, p0, p1, r0, r1, mat, segments=8, color=(1, 1, 1), cap=True):
        """Tapered cylinder from point p0 (radius r0) to p1 (radius r1)."""
        p0, p1 = Vector(p0), Vector(p1)
        d = p1 - p0
        length = d.length
        if length < 1e-4:
            return
        rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        m = Matrix.Translation((p0 + p1) * 0.5) @ rot
        res = bmesh.ops.create_cone(self.bm, cap_ends=cap, cap_tris=False, segments=segments,
                                    radius1=r0, radius2=r1, depth=length, matrix=m)
        self._finish_faces(self._faces_of(res["verts"]), mat, color)

    def box(self, center, size, mat, rot=(0, 0, 0), color=(1, 1, 1)):
        m = (Matrix.Translation(Vector(center))
             @ Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X')
             @ Matrix.Diagonal((*size, 1.0)))
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=m)
        faces = self._faces_of(res["verts"])
        self._finish_faces(faces, mat, color)
        for f in faces:
            f.smooth = False

    def cone(self, center, r_bottom, r_top, height, mat, segments=4, rot_z=0.0, color=(1, 1, 1)):
        """Upright frustum (used for roofs, lantern parts)."""
        m = Matrix.Translation(Vector(center)) @ Matrix.Rotation(rot_z, 4, 'Z')
        res = bmesh.ops.create_cone(self.bm, cap_ends=True, cap_tris=False, segments=segments,
                                    radius1=r_bottom, radius2=r_top, depth=height, matrix=m)
        faces = self._faces_of(res["verts"])
        self._finish_faces(faces, mat, color)
        for f in faces:
            f.smooth = segments > 8

    def sphere(self, center, radius, mat, subdiv=2, scale=(1, 1, 1), color=(1, 1, 1), displace=0.0, seed=0):
        m = Matrix.Translation(Vector(center)) @ Matrix.Diagonal((*scale, 1.0))
        res = bmesh.ops.create_icosphere(self.bm, subdivisions=subdiv, radius=radius, matrix=m)
        if displace > 0.0:
            off = Vector((seed * 3.7, seed * 1.3, seed * 5.1))
            for v in res["verts"]:
                n = (v.co - Vector(center)).normalized()
                v.co += n * noise.noise(v.co * 0.35 + off) * displace
        self._finish_faces(self._faces_of(res["verts"]), mat, color)

    def quad(self, center, right, up, mat, color=(1, 1, 1), uv_rect=(0, 0, 1, 1)):
        """A single two-sided-material card. right/up are half-extent vectors."""
        c, r, u = Vector(center), Vector(right), Vector(up)
        vs = [self.bm.verts.new(c - r - u), self.bm.verts.new(c + r - u),
              self.bm.verts.new(c + r + u), self.bm.verts.new(c - r + u)]
        f = self.bm.faces.new(vs)
        u0, v0, u1, v1 = uv_rect
        for loop, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
            loop[self.uv].uv = uv
            loop[self.col] = (*color, 1.0)
        f.material_index = self.mat_index(mat)
        f.smooth = False
        return f

    def grid(self, origin, right, down, cols, rows, mat, color=(1, 1, 1)):
        """Subdivided flat sheet (for banners that bend in a shader).
        UV x 0..1 across, UV y 0 at the top edge .. 1 at the bottom."""
        o, r, d = Vector(origin), Vector(right), Vector(down)
        verts = [[self.bm.verts.new(o + r * (i / cols) + d * (j / rows)) for i in range(cols + 1)]
                 for j in range(rows + 1)]
        idx = self.mat_index(mat)
        for j in range(rows):
            for i in range(cols):
                f = self.bm.faces.new([verts[j][i], verts[j + 1][i], verts[j + 1][i + 1], verts[j][i + 1]])
                for loop in f.loops:
                    # recover grid coordinates from the vertex position
                    p = loop.vert.co - o
                    loop[self.uv].uv = (p.dot(r) / r.length_squared, 1.0 - p.dot(d) / d.length_squared)
                    loop[self.col] = (*color, 1.0)
                f.material_index = idx
                f.smooth = True

    # ------------------------------------------------------------ output

    def to_object(self):
        mesh = bpy.data.meshes.new(self.name)
        self.bm.normal_update()
        self.bm.to_mesh(mesh)
        self.bm.free()
        for m in self.materials:
            mesh.materials.append(m)
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        if mesh.color_attributes:
            mesh.color_attributes.active_color = mesh.color_attributes[0]
            mesh.color_attributes.render_color_index = 0
        return obj


def export_glb(path):
    """Export everything in the scene as one .glb (with vertex colours).
    The colours are exported BY NAME ("Col", made by Builder): the 'ACTIVE'
    mode writes plain white when no render colour is set (the colours were
    silently lost before 2026-12-05)."""
    kwargs = dict(filepath=path, export_format='GLB', export_apply=True, export_yup=True)
    known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    if "export_vertex_color" in known:
        kwargs.update(export_vertex_color='NAME', export_vertex_color_name='Col', export_all_vertex_colors=False)
    else:
        kwargs.update(export_colors=True)
    bpy.ops.export_scene.gltf(**kwargs)
    print("EXPORTED", path)


def rng(seed):
    return random.Random(seed)


def jitter(r, amount):
    return Vector((r.uniform(-amount, amount), r.uniform(-amount, amount), r.uniform(-amount, amount)))


def lerp(a, b, t):
    return a + (b - a) * t


TAU = math.tau
