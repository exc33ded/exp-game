import sys, os, time
T0 = time.time(); lap = lambda n: print("LAP", n, round(time.time()-T0, 1))
HERE = r"E:\Projects\Exp-Game\new-exp\art"
for o in list(__import__("bpy").data.objects): __import__("bpy").data.objects.remove(o)
exec(compile(open(os.path.join(HERE, "people.py"), encoding="utf-8").read(), "people.py", "exec"), globals())
who, views = sys.argv[sys.argv.index("--")+1], sys.argv[sys.argv.index("--")+2].split(",")
lap("load"); p = kit(who[4:]) if who.startswith("kit_") else globals()[who]()
(globals().get("pose_"+who) or stand)(p)
lap("built"); S = bpy.context.scene; S.render.engine = "BLENDER_EEVEE"; S.view_settings.view_transform = "AgX"; S.view_settings.look = "AgX - Medium High Contrast"; S.render.film_transparent = True; DRAFT = "draft" in sys.argv; S.eevee.taa_render_samples = 12 if DRAFT else 32; S.render.resolution_percentage = 60 if DRAFT else 100
try: S.eevee.use_raytracing = not DRAFT
except Exception: pass
w = bpy.data.worlds.new("w"); S.world = w; w.use_nodes = True; bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs[0].default_value = (.30, .48, .56, 1); bg.inputs[1].default_value = .55
def light(kind, at, to, e, c, size=1.5):
    l = bpy.data.lights.new("l", kind); l.energy, l.color = e, c; l.size = size; o = bpy.data.objects.new("l", l); o.location = at; o.rotation_euler = (V(to)-V(at)).to_track_quat("-Z", "Y").to_euler(); S.collection.objects.link(o)
light("AREA", (-2.2, -2.8, 3.0), (0, 0, 1.1), 210, (1, .90, .76)); light("AREA", (2.6, 2.2, 2.4), (0, 0, 1.1), 260, (.45, .88, 1), 1.0); light("AREA", (2.6, -2.6, 1.2), (0, 0, 1), 45, (.75, .90, 1), 2)
top = p.bones["head"][1].z*1.0+.06; cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); S.collection.objects.link(cam); S.camera = cam; bpy.context.view_layer.update()
hd = p.rig.pose.bones["head"].head+V((0, -.02, .10*p.big))
VIEWS = {"three": (26, 1), "front": (0, 1), "side": (90, 1), "back": (180, 1), "face": (24, 0)}
for v in views:
    a, full = VIEWS[v]; a = R(-a)  # camera circles the character
    if full: S.render.resolution_x, S.render.resolution_y = 760, 1140; cam.data.lens = 85; t = V((0, 0, top*.5)); d = top*2.95
    else: S.render.resolution_x, S.render.resolution_y = 760, 760; cam.data.lens = 85; t = hd; d = 1.02
    c = t+V((math.sin(a)*d, -math.cos(a)*d, .10*d if full else .02)); cam.location = c; cam.rotation_euler = (t-c).to_track_quat("-Z", "Y").to_euler()
    for o in S.objects:
        if o.name.split(".")[0] in ("blade", "guard", "handle", "pommel", "haft", "socket", "binding", "fluke"): o.hide_render = not full
    S.render.filepath = os.path.join(HERE, "mocks", f"{who}_{v}.png"); bpy.ops.render.render(write_still=True)
lap("rendered"); print("DONE", who, round(top, 2))
