extends TestCase
## Wozy gangu czytelne w burzy i w nocy: świecące reflektory i pasy gangu we współdzielonych
## materiałach, zero świateł na wóz (liczba świateł nie rośnie z liczbą wrogów).


func _lights(root: Node) -> int:
	return root.find_children("*", "Light3D", true, false).size()


func _uses(root: Node, mat: Material) -> int:
	var n := 0
	for c in root.find_children("*", "MeshInstance3D", true, false):
		if (c as MeshInstance3D).material_override == mat:
			n += 1
	return n


func test_raiders_add_no_lights() -> void:
	var root := Node3D.new()
	for i in 6:
		var car := RaiderView.new()
		car.build(i, 1 if i % 2 == 0 else -1)
		root.add_child(car)
	assert_eq(_lights(root), 0, "wozy gangu nie mogą mieć własnych świateł")
	root.free()


func test_gang_marks_use_shared_emissive_materials() -> void:
	assert_true(RaiderView.gang_stripe_material() == RaiderView.gang_stripe_material(), "pasy gangu – jeden materiał")
	assert_true(RaiderView.headlight_material() == RaiderView.headlight_material(), "reflektory – jeden materiał")
	var a := RaiderView.new()
	a.build(0, 1)
	var b := RaiderView.new()
	b.build(2, -1)
	for car: RaiderView in [a, b]:
		assert_true(_uses(car, RaiderView.gang_stripe_material()) >= 3, "pasy gangu na bokach i dachu")
		assert_eq(_uses(car, RaiderView.headlight_material()), 2, "dwa reflektory")
	a.free()
	b.free()


func test_gang_stripe_glows_orange() -> void:
	var m := RaiderView.gang_stripe_material()
	assert_true(float(m.get_shader_parameter("emission_energy")) > 0.5, "pas gangu świeci w materiale")
	var c: Color = m.get_shader_parameter("emission")
	assert_true(c.r > c.g and c.g > c.b, "rdzawo-pomarańczowy odcień")
