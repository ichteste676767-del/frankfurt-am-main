extends "res://humans/standfuss.gd"
## Store the two shoe anchors in ship coordinates. At 6 m/s the water
## moves ten centimetres in a physics step, but the planks do not move
## under the supporting foot. Keep the usual street solve on the gangway.
var _aboard:=false
var _frame:=Transform3D.IDENTITY

func deck(aboard: bool,ship: Transform3D) -> void:
    if aboard!=_aboard:
        clear()
        _aboard=aboard
    _frame=ship.affine_inverse() if aboard else Transform3D.IDENTITY

func apply(pose: Array[Transform3D],h: Hold,world: Transform3D,now: float) -> void:
    super.apply(pose,h,_frame*world,now)

func settle(pose: Array[Transform3D],idle: Array[Transform3D],h: Hold,world: Transform3D,stopping: bool) -> void:
    super.settle(pose,idle,h,_frame*world,stopping)
