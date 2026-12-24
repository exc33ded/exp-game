class_name Shape
extends RefCounted
## Simple coloured things (posts, barrels, cloth, ropes) put together into one mesh, so that many cost one draw call.

var at := Transform3D.IDENTITY      # where the next pieces go
var _st := SurfaceTool.new()
var _rnd := RandomNumberGenerator.new()

func _init() -> void:
	_rnd.seed = 5
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Array, col: Color) -> void:
	var p := [a, b, c, d]
	var ix := [0, 1, 2, 0, 2, 3] if (b - a).cross(c - a).dot(n[0]) + (c - a).cross(d - a).dot(n[0]) < 0.0 else [0, 2, 1, 0, 3, 2]
	_st.set_color(col.srgb_to_linear())
	for i: int in ix:
		_st.set_normal((at.basis * (n[i % n.size()] as Vector3)).normalized())
		_st.add_vertex(at * (p[i] as Vector3))

func _tone(c: Color) -> Color:
	return c * _rnd.randf_range(.88, 1.1)

## A box around a point; turn in degrees.
func box(mid: Vector3, size: Vector3, col: Color, turn := Vector3.ZERO) -> void:
	var b := Basis.from_euler(turn * PI / 180.0)
	var h := size / 2
	col = _tone(col)
	for i in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[i] = s
			var u := Vector3.ZERO
			u[(i + 1) % 3] = h[(i + 1) % 3]
			var v := Vector3.ZERO
			v[(i + 2) % 3] = h[(i + 2) % 3]
			var o := n * h[i]
			quad(mid + b * (o - u - v), mid + b * (o + u - v), mid + b * (o + u + v), mid + b * (o - u + v), [b * n], col * (1.0 if n.y >= 0 else .7))

## Round about the y axis: profile = radius, height, radius, height ...
func lathe(mid: Vector3, profile: Array, col: Color, sides := 10, stripe := Color.TRANSPARENT) -> void:
	for i in range(0, profile.size() - 2, 2):
		var c := _tone(stripe if stripe.a > 0.0 and i / 2 % 2 == 1 else col)
		for k in sides:
			var a := TAU * k / sides
			var b := TAU * (k + 1) / sides
			var da := Vector3(cos(a), 0, sin(a))
			var db := Vector3(cos(b), 0, sin(b))
			var slope := Vector2(profile[i + 3] - profile[i + 1], profile[i] - profile[i + 2]).normalized()
			var q := func(d: Vector3) -> Vector3: return d * slope.x + Vector3.UP * slope.y
			quad(mid + da * profile[i] + Vector3.UP * profile[i + 1], mid + db * profile[i] + Vector3.UP * profile[i + 1], mid + db * profile[i + 2] + Vector3.UP * profile[i + 3], mid + da * profile[i + 2] + Vector3.UP * profile[i + 3], [q.call(da), q.call(db), q.call(db), q.call(da)], c)

func tube(pts: Array, r: float, col: Color, sides := 6) -> void:
	for i in pts.size() - 1:
		var d: Vector3 = (pts[i + 1] - pts[i]).normalized()
		var u := d.cross(Vector3.UP if absf(d.y) < .95 else Vector3.RIGHT).normalized()
		var v := d.cross(u)
		for k in sides:
			var a := TAU * k / sides
			var b := TAU * (k + 1) / sides
			var na := u * cos(a) + v * sin(a)
			var nb := u * cos(b) + v * sin(b)
			quad(pts[i] + na * r, pts[i] + nb * r, pts[i + 1] + nb * r, pts[i + 1] + na * r, [na, nb, nb, na], col)

## A rope or a cloth line hanging between two points.
func rope(a: Vector3, b: Vector3, sag: float, r: float, col: Color) -> void:
	var p := []
	for i in 9:
		var t := i / 8.0
		p.append(a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
	tube(p, r, col, 5)

## Cloth between four corners (a-b is the upper edge), hanging through in the middle, with stripes.
func cloth(a: Vector3, b: Vector3, c: Vector3, d: Vector3, sag: float, col: Color, stripe: Color, n := 8) -> void:
	var p := func(u: float, v: float) -> Vector3: return a.lerp(b, u).lerp(d.lerp(c, u), v) + Vector3.DOWN * sag * (4.0 * u * (1.0 - u) + sin(u * 23.0) * .16) * lerpf(.4, 1.0, v)
	for i in n:
		for j in 4:
			var u0 := float(i) / n
			var u1 := float(i + 1) / n
			var q := [p.call(u0, j / 4.0), p.call(u1, j / 4.0), p.call(u1, (j + 1) / 4.0), p.call(u0, (j + 1) / 4.0)]
			var m: Vector3 = (q[1] - q[0]).cross(q[3] - q[0]).normalized()
			m = m if m.y >= 0.0 else -m
			quad(q[0], q[1], q[2], q[3], [m], stripe if i % 2 else col)

func done(mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _st.commit()
	m.material_override = mat
	return m
