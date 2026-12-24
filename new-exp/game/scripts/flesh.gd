class_name Flesh
extends RefCounted
## Weight for an animated body. A point sits on every main joint. Points are pulled towards the pose of the clip,
## so they lag, swing past and settle; a blow pushes the ones it lands on. With grip 0 nothing pulls any more: a ragdoll.

const PULL := 520.0        # spring strength at softness 1
const CARRY := .7          # share of the body's own turns and pushes that all points go along with; the rest makes them lag
const KICK := .8           # most speed (m/s) a joint loses to a sudden start or stop: a jump does not throw the arms up
const DAMP := .42          # share of critical damping: below 1 swings past a little

var sk: Skeleton3D
var frame = null           # where the skeleton is drawn, if that differs from where physics has it
var grip := 1.0            # how hard the pose is held, 0 = limp
var exact := 0.0           # 1 = follow the clip to the millimetre (hands on a ledge or rope)
var p := PackedVector3Array()
var v := PackedVector3Array()
var _t := PackedVector3Array()
var _bone := PackedInt32Array()
var _soft := PackedFloat32Array()
var _r := PackedFloat32Array()
var _up := PackedInt32Array()
var _kids: Array[PackedInt32Array] = []
var _links: Array = []     # [a, b, least share of the length]: 1 = a rod, below 1 = may fold up to that
var _len := PackedFloat32Array()

## joints: [bone, index of the parent joint, softness (0 = follows the clip while alive), radius]. A joint with several
## children lists left, right, then the one along the spine. brace: joints that keep their distances. fold: [a, b, share].
func _init(skeleton: Skeleton3D, joints: Array, brace: Array, fold: Array) -> void:
	sk = skeleton
	for i in joints.size():
		var j: Array = joints[i]
		_bone.append(sk.find_bone(j[0]))
		assert(_bone[i] >= 0, "no bone " + j[0])
		_up.append(j[1])
		_soft.append(j[2])
		_r.append(j[3])
		_kids.append(PackedInt32Array())
		if j[1] >= 0:
			_kids[j[1]].append(i)
			_links.append([j[1], i, 1.0])
	for a in brace.size():
		for b in range(a + 1, brace.size()):
			if _up[brace[b]] != brace[a] and _up[brace[a]] != brace[b]:
				_links.append([brace[a], brace[b], 1.0])
	_links.append_array(fold)
	_len.resize(_links.size())
	reset()

func _place() -> Transform3D:
	return sk.global_transform if frame == null else frame

func reset() -> void:
	p.clear()

func _targets() -> PackedVector3Array:
	var r := PackedVector3Array()
	var g := _place()
	for b in _bone:
		r.append(g * sk.get_bone_global_pose(b).origin)
	return r

## A blow at a place in the world. Points near it take most of it.
func punch(at: Vector3, push: Vector3) -> void:
	for i in p.size():
		if _soft[i] > 0.0 or grip <= 0.0:
			v[i] += push * exp(-p[i].distance_squared_to(at) * 5.0)

func step(dt: float) -> void:
	dt = minf(dt, 1.0 / 30.0)
	if dt <= 0.0:
		return
	var limp := grip <= 0.0
	var t := _t if limp and not p.is_empty() else _targets()
	if p.is_empty() or not limp and t[0].distance_to(_t[0]) > 2.0:
		p = t.duplicate()
		_t = t.duplicate()
		v.resize(p.size())
		v.fill(Vector3.ZERO)
		_facing = _place().basis.orthonormalized()
		_going = Vector3.ZERO
	if not limp or _len[0] == 0.0:
		for i in _links.size():
			_len[i] = t[_links[i][0]].distance_to(t[_links[i][1]])
	if not limp:
		var now_ := _place().basis.orthonormalized()
		var turn := Basis(Quaternion.IDENTITY.slerp((now_ * _facing.inverse()).get_rotation_quaternion(), CARRY))
		_facing = now_
		for i in p.size():
			p[i] = _t[0] + turn * (p[i] - _t[0])
			v[i] = turn * v[i]
			_t[i] = _t[0] + turn * (_t[i] - _t[0])
		var go := (t[0] - _t[0]) / dt
		var push := (go - _going) - ((go - _going) * (1.0 - CARRY)).limit_length(KICK)
		for i in p.size():
			v[i] += push
		_going = go
	var was := p.duplicate()
	for i in p.size():
		if limp:
			v[i] = v[i] * (1.0 - .6 * dt) + Vector3.DOWN * 22.0 * dt
		elif _soft[i] == 0.0:
			v[i] = (t[i] - _t[i]) / dt
			p[i] = t[i]
			continue
		else:
			# p is still where it was a picture ago: count the way the body went since, or the arms run ahead of a fast body
			var k := PULL * grip / _soft[i]
			v[i] += (k * (t[i] - p[i] - _going * dt) + 2.0 * DAMP * sqrt(k) * ((t[i] - _t[i]) / dt - v[i]) + Vector3.DOWN * 14.0 * (1.0 - grip)) * dt
		p[i] += v[i] * dt
	for n in 10 if limp else 3:
		for i in _links.size():
			var l: Array = _links[i]
			var d := p[l[1]] - p[l[0]]
			var now := d.length()
			var want := maxf(now, _len[i] * l[2]) if l[2] < 1.0 else _len[i]
			if now < .0001 or is_equal_approx(now, want):
				continue
			var wa := 1.0 if limp or _soft[l[0]] > 0.0 else 0.0
			var wb := 1.0 if limp or _soft[l[1]] > 0.0 else 0.0
			if wa + wb == 0.0:
				continue
			d *= (now - want) / now / (wa + wb)
			p[l[0]] += d * wa
			p[l[1]] -= d * wb
		if limp and n % 3 == 0:
			_ground(was)
	for i in p.size():
		if limp or _soft[i] > 0.0:
			var with := Vector3.ZERO if limp else _going  # measured against the body, or a long fall leaves the arms behind
			v[i] = with + ((p[i] - was[i]) / dt - with).limit_length(14.0)
			if limp and p[i].y - _floor[i] < _r[i] + .02:  # drags along the ground
				v[i] = Vector3(v[i].x * .82, minf(v[i].y, 1.0), v[i].z * .82)
			p[i] = p[i].lerp(t[i], exact)
	_t = t

var _floor := PackedFloat32Array()
var _facing := Basis.IDENTITY
var _going := Vector3.ZERO

func _ground(was: PackedVector3Array) -> void:
	var space := sk.get_world_3d().direct_space_state
	if _floor.size() != p.size():
		_floor.resize(p.size())
		_floor.fill(-1e9)
	for i in p.size():
		var q := PhysicsRayQueryParameters3D.create(Vector3(p[i].x, maxf(was[i].y, p[i].y) + .35, p[i].z), p[i] + Vector3.DOWN * (_r[i] + .05), 1)
		var h := space.intersect_ray(q)
		_floor[i] = h.position.y if h else -1e9
		p[i].y = maxf(p[i].y, _floor[i] + _r[i])

## Turns the bones so that the joints lie on their points.
func apply() -> void:
	if p.is_empty():
		return
	var inv := _place().affine_inverse()
	for i in p.size():
		var b := _bone[i]
		var g := sk.get_bone_global_pose(b)
		if _up[i] < 0:
			g.origin = inv * p[i]
			sk.set_bone_global_pose(b, g)
		var c := _kids[i]
		if c.is_empty():
			continue
		var q := Quaternion.IDENTITY
		if c.size() == 1:
			var a := sk.get_bone_global_pose(_bone[c[0]]).origin - g.origin
			var z := inv * p[c[0]] - (inv * p[i])
			if a.length_squared() < 1e-12 or z.length_squared() < 1e-12:
				continue
			q = Quaternion(a.normalized(), z.normalized())
		else:
			var old := _frame(sk.get_bone_global_pose(_bone[c[0]]).origin, sk.get_bone_global_pose(_bone[c[1]]).origin, sk.get_bone_global_pose(_bone[c[2]]).origin)
			q = (_frame(inv * p[c[0]], inv * p[c[1]], inv * p[c[2]]) * old.inverse()).get_rotation_quaternion()
		if q.get_angle() < .0005:
			continue
		g.basis = Basis(q) * g.basis
		sk.set_bone_global_pose(b, g)

func _frame(l: Vector3, r: Vector3, top: Vector3) -> Basis:
	var x := (l - r).normalized()
	var y := top - (l + r) / 2
	y = (y - x * y.dot(x)).normalized()
	return Basis(x, y, x.cross(y))
