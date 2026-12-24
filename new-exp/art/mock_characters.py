import sys, os
HERE = r"E:\Projects\Exp-Game\new-exp\art"
exec(compile(open(os.path.join(HERE, "characters.py"), encoding="utf-8").read(), "characters.py", "exec"), globals())
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
S = bpy.context.scene
S.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in str(S.render.bl_rna.properties["engine"].enum_items.keys()) else S.render.engine
S.view_settings.view_transform = "Standard"; S.view_settings.look = "None"
S.render.film_transparent = True; S.render.image_settings.file_format = "PNG"; S.render.resolution_x, S.render.resolution_y = 840, 1120
w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.45, .70, .78, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .75
def sun(rot, e, col, ang=.05):
    l = bpy.data.lights.new("s", "SUN"); l.energy, l.color, l.angle = e, col, ang; o = bpy.data.objects.new("s", l); o.rotation_euler = [math.radians(a) for a in rot]; S.collection.objects.link(o)
sun((48, 0, -32), 3.4, (1, .93, .80)); sun((60, 0, 150), 2.6, (.35, .85, 1))
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); S.collection.objects.link(cam); S.camera = cam; cam.data.lens = 70
def aim(at, to): cam.location = at; cam.rotation_euler = (V(to)-V(at)).to_track_quat("-Z", "Y").to_euler()
heavy = dict(STAND, armR=(20, 34, 62, 0), handR=(0, 0, -5), armL=(8, 24, 34, 0), legL=(.10, 0, 0, .08), legR=(-.12, 0, 0, .08))
CAST = {"kit_runner": (lambda: kit(S, "runner"), STAND, 1.0), "kit_diver": (lambda: kit(S, "diver"), STAND, 1.0), "kit_glint": (lambda: kit(S, "glint"), STAND, 1.0),
        "bastian": (lambda: bastian(S), heavy, 1.3), "sabela": (lambda: sabela(S), dict(STAND, armL=(26, 26, 66, 0), armR=(20, 26, 50, 0), hips=(0, 0, -20), chest=(4, 0, 14)), 1.0),
        "edmund": (lambda: edmund(S), dict(STAND, armR=(10, 18, 30, 0), handR=(0, 0, -35), armL=(-8, 14, 40, 0)), 1.12), "oilskin": (lambda: oilskin(S), dict(STAND, armL=(40, 40, 50, 0), armR=(60, 30, 60, 0), chest=(8, 0, 4)), 1.1)}
only = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else CAST
for n in only:
    make, pose, k = CAST[n]; c = make(); c.set_pose(pose); c.rig.rotation_euler.z = math.radians(-24)
    aim((0, -6.4*k, 1.45), (0, 0, .99*k)); S.render.filepath = os.path.join(HERE, "mocks", n+".png"); bpy.ops.render.render(write_still=True)
    print("DONE", n, len(c.skin.data.polygons)); c.skin.hide_render = True
