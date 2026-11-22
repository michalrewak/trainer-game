class_name Pedaller
extends Node3D
## Człowiek kręcący korbą (kierowca, załoga, skuci pedalarze galery). Tułów z głową i ręce
## są sztywne, nogi liczone co klatkę z prostej kinematyki odwrotnej: biodro stałe, stopa
## na pedale. Budowany przez HumanFactory.pedaller(); punkty w układzie rodzica.

var hip_center := Vector3.ZERO
var crank_center := Vector3.ZERO
var crank_radius := 0.17
var pedal_spread := 0.17
## Kołysanie tułowia w rytm korby (rad); rośnie, gdy trzeba „dusić” pedały.
var rock := 0.035
var upper: Node3D
var arms: Array[Node3D] = []
var thighs: Array[Node3D] = []
var shins: Array[Node3D] = []
var _base_upper_y := -1.0
var _base_rot_x := 0.0
var _wave := 0.0


## angle: kąt korby (ten sam układ co obrót korby wokół osi X).
func pose(angle: float) -> void:
	if _base_upper_y < 0.0 and upper != null:
		_base_upper_y = upper.position.y
		_base_rot_x = upper.rotation.x
	var pole := Vector3(0, 0.55, -1.0).normalized()
	for i in thighs.size():
		var side := -1.0 if i == 0 else 1.0
		var hip := hip_center + Vector3(side * HumanFactory.HIP_HALF, 0, 0)
		var pedal := crank_center + Vector3(side * pedal_spread, side * crank_radius * cos(angle), side * crank_radius * sin(angle))
		var ankle := pedal + HumanFactory.ANKLE_ABOVE_PEDAL
		# Kolano lekko na zewnątrz, jak u prawdziwego kolarza.
		var knee := HumanFactory.two_bone(hip, ankle, HumanFactory.THIGH, HumanFactory.SHIN, pole + Vector3(side * 0.12, 0, 0))
		var foot := knee + (ankle - knee).normalized() * HumanFactory.SHIN
		HumanFactory.aim_limb(thighs[i], hip, knee)
		HumanFactory.aim_limb(shins[i], knee, foot)
	if upper != null:
		upper.rotation.z = rock * sin(angle)
		upper.position.y = _base_upper_y + 0.012 * absf(cos(angle))
		upper.rotation.x = _base_rot_x + _wave * 0.35
	for k in arms.size():
		var arm := arms[k]
		var side := -1.0 if k == 0 else 1.0
		# Machanie: ręce w górę i na boki – „zabierz nas!”.
		arm.rotation = Vector3(_wave * 2.3, 0.0, side * _wave * (0.5 + 0.3 * sin(angle * 0.7 + side * 1.4)))


## 0 = ręce na kierownicy/drążku, 1 = obie w górze.
func set_wave(amount: float) -> void:
	_wave = clampf(amount, 0.0, 1.0)


func is_waving() -> bool:
	return _wave > 0.0
