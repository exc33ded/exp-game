"""Step 2 of 2: bake clips onto kit_game.blend.   blender -b kit_game.blend -P animate.py -- export | preview name,name [frames] [view]"""
import bpy, sys, os, json, math, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import motion, clips; from mathutils import Vector as V, Matrix
args = sys.argv[sys.argv.index("--")+1:]; rig = bpy.data.objects["rig"]; FPS = 30
bones = {b.name: (b.parent.name if b.parent else None, b.head_local.copy(), b.tail_local.copy(), b.matrix_local.to_3x3()) for b in rig.data.bones}
body = motion.Body(bones, json.load(open(os.path.join(HERE, "kit_frames.json"))))
if args[0] != "preview": print("GRIP gaps in mm", {k: [round(x*1000, 1) for x in v] for k, v in body.contact.items() if k.endswith("_r")})
pb = rig.pose.bones
for b in pb: b.rotation_mode = "QUATERNION"
def apply(name, t, got=None):
    D, body.P = got[:2]; L = body.local(D)
    for n, q in L.items(): pb[n].rotation_quaternion = q
    pb["pelvis"].location = bones["pelvis"][3].inverted() @ (body.P["pelvis"]-body.h["pelvis"])
    if args[0] == "preview": rig.update_tag(refresh={"OBJECT", "DATA"}); bpy.context.view_layer.update()
    return D
def track(name, n=None):
    c = clips.CLIPS[name]; n = n or max(12, round(c["T"]*60)); return body.track(clips.sample, name, c["T"], n, c["loop"])
if args[0] == "export":
    T0 = time.time(); bpy.context.scene.render.fps = FPS; ad = rig.animation_data_create()
    for name, c in clips.CLIPS.items():
        act = bpy.data.actions.new(name); act.use_fake_user = True; ad.action = act; tr = track(name); n = len(tr)-1; prev = {}
        for i in range(n+1):
            apply(name, 0, tr[i]); f = c["T"]*FPS*i/n
            for b in pb:
                q = b.rotation_quaternion.copy()
                if b.name in prev and prev[b.name].dot(q) < 0: q.negate(); b.rotation_quaternion = q
                prev[b.name] = q; b.keyframe_insert("rotation_quaternion", frame=f)
            pb["pelvis"].keyframe_insert("location", frame=f)
    ad.action = None
    out = os.path.join(HERE, "..", "game", "models"); os.makedirs(out, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, "kit.glb"), export_format="GLB", export_animation_mode="ACTIONS", export_force_sampling=False, export_optimize_animation_size=True, export_vertex_color="MATERIAL", export_yup=True, export_def_bones=False, export_frame_range=False)
    print("EXPORTED", len(clips.CLIPS), "clips", round(time.time()-T0, 1), "s", os.path.getsize(os.path.join(out, "kit.glb"))//1024, "KB")
else:
    names = args[1].split(",") if args[1] != "all" else list(clips.CLIPS); N = int(args[2]) if len(args) > 2 else 8; view = args[3] if len(args) > 3 else "three"; tag = args[4] if len(args) > 4 else "p"
    S = bpy.context.scene; S.render.engine = "BLENDER_WORKBENCH"; sh = S.display.shading; sh.light = "STUDIO"; sh.color_type = "VERTEX"; sh.show_cavity = True; S.display.render_aa = "FXAA"; S.render.resolution_x = S.render.resolution_y = 300; S.view_settings.view_transform = "Standard"
    for m in bpy.data.meshes: m.color_attributes.active_color = m.color_attributes["Col"]
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); S.collection.objects.link(cam); S.camera = cam; cam.data.type = "ORTHO"; import numpy as np
    A, scale = {"three": (32, 1.95), "side": (90, 1.95), "left": (-60, 1.95), "back": (150, 1.95), "front": (0, 1.95), "hand": (18, .55), "handside": (75, .55)}[view]; cam.data.ortho_scale = scale; rows = []; w = bpy.data.worlds.new("w"); S.world = w; w.color = (.35, .42, .45); S.render.film_transparent = False
    bpy.ops.mesh.primitive_plane_add(size=1.6, location=(0, 0, -.004)); fl = bpy.context.object; fl.data.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); [setattr(x, "color", (.25, .33, .36, 1)) for x in fl.data.color_attributes["Col"].data]
    for name in names:
        c = clips.CLIPS[name]; row = []; air = c["frames"].get("frame_feet") == "b" or name.startswith(("rise", "apex", "fall")); fl.hide_render = air and not c["frames"].get("ground"); tr = track(name)
        for i in range(N):
            t = c["T"]*i/(N if c["loop"] else N-1); D = apply(name, t, tr[round((len(tr)-1)*t/c["T"])]); drawn = name.endswith(("_s", "_s-loop")) or name in ("light1", "light2", "light3", "heavy", "air_attack", "parry") or (name == "draw" and t >= .33) or (name == "sheathe" and t < .64) or (name == "draw_cut" and t >= .18)
            bpy.data.objects["sword_hand"].hide_render = not drawn; bpy.data.objects["flask"].hide_render = not (name == "drink" and .27 <= t < 1.0); bpy.data.objects["sword_hip"].hide_render = drawn
            tgt = V((0, 0, .86)) if view not in ("hand", "handside") else body.P["hand_r"]+D["hand_r"] @ (body.S0.translation-body.h["hand_r"]); a = math.radians(A); cam.location = tgt+V((math.sin(a)*-4, -math.cos(a)*4, .7 if scale > 1 else .9)) if A != 90 else tgt+V((-4, 0, .25)); cam.rotation_euler = (tgt-cam.location).to_track_quat("-Z", "Y").to_euler()
            fp = os.path.join(bpy.app.tempdir, "f.png"); S.render.filepath = fp; bpy.ops.render.render(write_still=True); im = bpy.data.images.load(fp, check_existing=False); px = np.empty(300*300*4, np.float32); im.pixels.foreach_get(px); row.append(px.reshape(300, 300, 4)); bpy.data.images.remove(im)
        rows.append(np.concatenate(row, 1))
    a = np.concatenate(rows[::-1], 0); im = bpy.data.images.new("o", a.shape[1], a.shape[0]); im.pixels.foreach_set(a.ravel()); im.filepath_raw = os.path.join(HERE, "mocks", f"_{tag}.png"); im.file_format = "PNG"; im.save()
for k in sorted({(l[0].split("@")[0], l[1]) for l in body.log}): v = [l for l in body.log if l[0].split("@")[0] == k[0] and l[1] == k[1]]; print("LIMIT", *k, "frames", len(v), "worst", max(abs(x[2]) for x in v), "at", max(v, key=lambda x: abs(x[2]))[0].split("@")[1])
