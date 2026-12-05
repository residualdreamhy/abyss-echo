class_name WeaponAffinity
extends Resource
## An enemy's single resistance and weakness. Neither entry is immunity;
## all other weapon families and untyped environmental effects use x1.
@export var resisted:WeaponData.Family=WeaponData.Family.UNTYPED
@export var weak:WeaponData.Family=WeaponData.Family.UNTYPED
@export_range(0.50,1.0,0.01) var resist_multiplier:=0.75
@export_range(1.0,1.50,0.01) var weak_multiplier:=1.25

func multiplier(family:int)->float:
	if family==WeaponData.Family.UNTYPED:return 1.0
	if family==resisted:return clampf(resist_multiplier,0.50,1.0)
	if family==weak:return clampf(weak_multiplier,1.0,1.50)
	return 1.0
