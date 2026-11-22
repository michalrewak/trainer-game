class_name MeshKit
extends RefCounted
## Składa wiele małych brył (prostopadłościany, stożki ścięte o eliptycznym przekroju,
## elipsoidy, torusy, rury) w jedną ArrayMesh: jedna siatka to jedno wywołanie rysowania.
## Postacie w świecie mają jeden wspólny materiał z atlasem kolorów, więc kolor bryły to
## punkt UV w atlasie (color()). Popiersia używają kilku materiałów: use() przełącza
## powierzchnię siatki.

var _surfaces: Dictionary = {}   # Material -> SurfaceTool
var _order: Array[Material] = []
var _st: SurfaceTool
var _uv := Vector2(0.5, 0.5)


func _init(material: Material = null) -> void:
	use(material)


## Kolejne bryły trafiają do powierzchni z tym materiałem.
func use(material: Material) -> MeshKit:
	if not _surfaces.has(material):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surfaces[material] = st
		_order.append(material)
	_st = _surfaces[material]
	return self


## Kolor kolejnych brył jako punkt UV w atlasie palety.
func color(uv: Vector2) -> MeshKit:
	_uv = uv
	return self


func commit() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for m in _order:
		var st: SurfaceTool = _surfaces[m]
		st.commit(mesh)
		if m != null:
			mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	return mesh


# --- Bryły ----------------------------------------------------------------------

## Prostopadłościan o rozmiarze size, środek i obrót w xf.
func box(size: Vector3, xf: Transform3D) -> MeshKit:
	var h := size * 0.5
	return tapered_box(Vector2(h.x, h.z), Vector2(h.x, h.z), size.y, xf)


## Bryła o prostokątnym przekroju, zwężana ku górze (tułów, naramienniki, płaszcz).
## bottom/top to połowy szerokości (x) i głębokości (z), wysokość wzdłuż lokalnego Y.
func tapered_box(bottom: Vector2, top: Vector2, height: float, xf: Transform3D, top_shift: Vector3 = Vector3.ZERO) -> MeshKit:
	var y0 := -height * 0.5
	var y1 := height * 0.5
	var b := [Vector3(-bottom.x, y0, -bottom.y), Vector3(bottom.x, y0, -bottom.y), Vector3(bottom.x, y0, bottom.y), Vector3(-bottom.x, y0, bottom.y)]
	var t := [Vector3(-top.x, y1, -top.y), Vector3(top.x, y1, -top.y), Vector3(top.x, y1, top.y), Vector3(-top.x, y1, top.y)]
	for i in 4:
		t[i] += top_shift
	var p: Array[Vector3] = []
	for v in b + t:
		p.append(xf * v)
	var c := xf * (top_shift * 0.5)
	_quad_flat(p[0], p[1], p[2], p[3], c)
	_quad_flat(p[4], p[5], p[6], p[7], c)
	for i in 4:
		var j := (i + 1) % 4
		_quad_flat(p[i], p[j], p[j + 4], p[i + 4], c)
	return self


## Stożek ścięty o eliptycznym przekroju wzdłuż lokalnego Y (rb/rt: półosie x i z).
func frustum(rb: Vector2, rt: Vector2, height: float, xf: Transform3D, sides: int = 8, caps: bool = true, smooth: bool = true) -> MeshKit:
	var y0 := -height * 0.5
	var y1 := height * 0.5
	var nb := xf.basis.inverse().transposed()
	var ring_b: Array[Vector3] = []
	var ring_t: Array[Vector3] = []
	var norms: Array[Vector3] = []
	for i in sides:
		var a := TAU * i / sides
		var ca := cos(a)
		var sa := sin(a)
		ring_b.append(xf * Vector3(rb.x * ca, y0, rb.y * sa))
		ring_t.append(xf * Vector3(rt.x * ca, y1, rt.y * sa))
		# Normalna boku (z pochodnych powierzchni), przeliczona przez transformację.
		var rx := maxf((rb.x + rt.x) * 0.5, 1e-4)
		var rz := maxf((rb.y + rt.y) * 0.5, 1e-4)
		var drx := (rt.x - rb.x) / maxf(height, 1e-4)
		var drz := (rt.y - rb.y) / maxf(height, 1e-4)
		var n := Vector3(rz * ca, -(rz * drx * ca * ca + rx * drz * sa * sa), rx * sa)
		norms.append((nb * n).normalized())
	for i in sides:
		var j := (i + 1) % sides
		if smooth:
			_tri(ring_b[i], ring_b[j], ring_t[j], norms[i], norms[j], norms[j])
			_tri(ring_b[i], ring_t[j], ring_t[i], norms[i], norms[j], norms[i])
		else:
			_quad_flat(ring_b[i], ring_b[j], ring_t[j], ring_t[i], xf.origin)
	if caps:
		var cb := xf * Vector3(0, y0, 0)
		var ct := xf * Vector3(0, y1, 0)
		var down := (nb * Vector3.DOWN).normalized()
		var up := (nb * Vector3.UP).normalized()
		for i in sides:
			var j := (i + 1) % sides
			if rb.x > 0.0005:
				_tri(cb, ring_b[i], ring_b[j], down, down, down)
			if rt.x > 0.0005:
				_tri(ct, ring_t[j], ring_t[i], up, up, up)
	return self


## Elipsoida (głowy, policzki, brzuch). hemi = tylko górna połowa (kask, kaptur).
func ellipsoid(radii: Vector3, xf: Transform3D, seg: int = 10, rings: int = 6, hemi: bool = false) -> MeshKit:
	var nb := xf.basis.inverse().transposed()
	var r0 := int(rings * 0.5) if hemi else 0
	var pts: Array = []
	var nrm: Array = []
	for r in range(r0, rings + 1):
		var phi := PI * float(r) / rings - PI * 0.5   # -pi/2 (dół) .. pi/2 (góra)
		var row_p: Array[Vector3] = []
		var row_n: Array[Vector3] = []
		for s in seg + 1:
			var th := TAU * float(s) / seg
			var u := Vector3(cos(phi) * cos(th), sin(phi), cos(phi) * sin(th))
			row_p.append(xf * Vector3(u.x * radii.x, u.y * radii.y, u.z * radii.z))
			row_n.append((nb * Vector3(u.x / radii.x, u.y / radii.y, u.z / radii.z)).normalized())
		pts.append(row_p)
		nrm.append(row_n)
	for r in pts.size() - 1:
		for s in seg:
			var a: Vector3 = pts[r][s]
			var b: Vector3 = pts[r][s + 1]
			var c: Vector3 = pts[r + 1][s + 1]
			var d: Vector3 = pts[r + 1][s]
			var na: Vector3 = nrm[r][s]
			var nb2: Vector3 = nrm[r][s + 1]
			var nc: Vector3 = nrm[r + 1][s + 1]
			var nd: Vector3 = nrm[r + 1][s]
			if a.distance_squared_to(b) > 1e-10:
				_tri(a, b, c, na, nb2, nc)
			if c.distance_squared_to(d) > 1e-10:
				_tri(a, c, d, na, nc, nd)
	return self


## Torus w płaszczyźnie XZ (obroże, ogniwa łańcucha, monokl, korona).
func torus(major: float, minor: float, xf: Transform3D, seg: int = 12, ring_seg: int = 6) -> MeshKit:
	var nb := xf.basis.inverse().transposed()
	for i in seg:
		for k in ring_seg:
			var quad: Array[Vector3] = []
			var ns: Array[Vector3] = []
			for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var a := TAU * float(i + o.x) / seg
				var b := TAU * float(k + o.y) / ring_seg
				var center := Vector3(cos(a) * major, 0, sin(a) * major)
				var n := Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b))
				quad.append(xf * (center + n * minor))
				ns.append((nb * n).normalized())
			_tri(quad[0], quad[1], quad[2], ns[0], ns[1], ns[2])
			_tri(quad[0], quad[2], quad[3], ns[0], ns[2], ns[3])
	return self


## Rura (stożek ścięty) między dwoma punktami.
func tube(from: Vector3, to: Vector3, r_from: float, r_to: float, sides: int = 6, caps: bool = true) -> MeshKit:
	var length := from.distance_to(to)
	if length < 1e-4:
		return self
	var xf := Transform3D(MeshKit.basis_along((to - from) / length), (from + to) * 0.5)
	return frustum(Vector2(r_from, r_from), Vector2(r_to, r_to), length, xf, sides, caps)


# --- Pomocnicze -----------------------------------------------------------------

## Baza, w której lokalne +Y wskazuje kierunek dir (oś X możliwie w prawo).
static func basis_along(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var ref := Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK
	var x := (ref - y * y.dot(ref)).normalized()
	var z := x.cross(y)
	return Basis(x, y, z)


## Skrót: transformacja z pozycji, obrotu (Euler, radiany) i skali.
static func xf(pos: Vector3, rot: Vector3 = Vector3.ZERO, scale: Vector3 = Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot) * Basis.from_scale(scale), pos)


func _quad_flat(a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		n = (c - a).cross(d - a)
	n = n.normalized()
	if n.dot((a + b + c + d) * 0.25 - inside) < 0.0:
		n = -n
	_tri(a, b, c, n, n, n)
	_tri(a, c, d, n, n, n)


## Trójkąt z normalnymi; kolejność wierzchołków dobierana tak, żeby przód patrzył na
## zewnątrz (Godot: przednie ściany zgodnie z ruchem wskazówek zegara).
func _tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var face := (b - a).cross(c - a)
	if face.dot(na + nb + nc) > 0.0:
		_v(a, na)
		_v(c, nc)
		_v(b, nb)
	else:
		_v(a, na)
		_v(b, nb)
		_v(c, nc)


func _v(p: Vector3, n: Vector3) -> void:
	_st.set_normal(n)
	_st.set_uv(_uv)
	_st.add_vertex(p)
