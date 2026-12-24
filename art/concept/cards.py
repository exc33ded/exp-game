"""The little photo studio used for every card picture."""
import os

import bpy
from mathutils import Vector


class Stage:
    def __init__(self, scene, folder, make_halo):
        self.scene, self.folder, self.make_halo, self.halo = scene, folder, make_halo, None
        r = scene.render
        r.engine = "BLENDER_EEVEE"
        scene.eevee.taa_render_samples = 48
        scene.eevee.use_raytracing = True
        scene.view_settings.view_transform = "AgX"
        r.resolution_x, r.resolution_y = 480, 600
        r.image_settings.file_format = "PNG"
        world = bpy.data.worlds.get("Card world") or bpy.data.worlds.new("Card world")
        if world.node_tree is None:
            world.use_nodes = True
        next(n for n in world.node_tree.nodes if n.type == "BACKGROUND").inputs["Color"].default_value = (0.03, 0.03, 0.055, 1)
        scene.world = world
        self.cam = bpy.data.objects.new("Card camera", bpy.data.cameras.new("Card camera"))
        self.cam.data.lens = 85
        scene.collection.objects.link(self.cam)
        scene.camera = self.cam
        self.key, self.rim, self.fill = (self.lamp(c) for c in ((1, 0.86, 0.70), (1, 1, 1), (0.5, 0.6, 1)))

    def lamp(self, color):
        o = bpy.data.objects.new("Card light", bpy.data.lights.new("Card light", "AREA"))
        o.data.color = color
        self.scene.collection.objects.link(o)
        return o

    def card(self, name, objects, accent, bust=False):
        if self.halo:
            bpy.data.objects.remove(self.halo)
        view = bpy.context.evaluated_depsgraph_get()
        points = [o.matrix_world @ v.co for o in objects for v in o.evaluated_get(view).data.vertices]
        lo, hi = Vector([min(p[i] for p in points) for i in range(3)]), Vector([max(p[i] for p in points) for i in range(3)])
        h, centre = hi.z - lo.z, (lo + hi) / 2
        size = max(h, (hi.x - lo.x) * 1.25)
        if bust:
            centre, size = Vector((objects[0].matrix_world.translation.x, 0, lo.z + h * 0.70)), h * 0.62
        self.halo = self.make_halo("Halo", (centre.x - 0.26 * (hi.y - centre.y + size * 0.35), hi.y + size * 0.35, centre.z), size * 0.46, size * 0.012, accent)
        far = size * 3.15
        self.cam.location = centre + Vector((far * 0.26, -far, far * 0.05))
        self.cam.rotation_euler = (centre - self.cam.location).to_track_quat("-Z", "Y").to_euler()
        for o, at, power in ((self.key, (-1.1, -1.5, 1.2), 62), (self.rim, (1.3, 1.0, 0.8), 80), (self.fill, (1.5, -1.4, -0.1), 26)):
            o.location = centre + Vector(at) * size
            o.rotation_euler = (centre - o.location).to_track_quat("-Z", "Y").to_euler()
            o.data.energy, o.data.size = power * size * size, size * 0.8
        self.rim.data.color = accent.diffuse_color[:3]
        self.scene.render.filepath = os.path.join(self.folder, name + ".png")
        bpy.ops.render.render(write_still=True, scene=self.scene.name)
