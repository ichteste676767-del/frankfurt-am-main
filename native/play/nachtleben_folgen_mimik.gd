extends Node
## Run after the crowd's deferred pose pass. Use the avatar clock so that
## paused frames and distant animation throttling never advance the expression.
var actor
var since:=.0
var landing:=.0
var _last:=-1.

func _process(_dt: float) -> void:
    if not is_instance_valid(actor) or actor._event not in ["knockdown","stumble"]:
        queue_free()
        return
    var a=actor.avatar
    var time: float=a.clock-since
    if time==_last:
        return
    _last=time
    if not actor.down and time>.58:
        queue_free()
        return
    if actor.quality>1 or not a.parts.has("face") or not a.parts.face.visible:
        return
    var face: MeshInstance3D=a.parts.face
    var close:=smoothstep(.0,.053,time)*(1.-smoothstep(.11,.29,time))
    if actor.down:
        close=maxf(close,smoothstep(landing-.04,landing+.07,time)*(1.-smoothstep(landing+.23,landing+.48,time)))
    var rest:=smoothstep(landing,landing+.51,time) if actor.eliminated else .0
    var eyes:=lerpf(maxf(close,face.get_blend_shape_value(0)),.98,rest)
    var mouth:=lerpf(lerpf(a._mouth,.29,close),.057,rest)
    face.set_blend_shape_value(0,eyes)
    face.set_blend_shape_value(2,mouth)
    face.set_blend_shape_value(4,lerpf(face.get_blend_shape_value(4),.63,close)*(1.-rest))
    if rest>.0:
        for i in [1,3,5,6,7,8,9,10,11]:
            face.set_blend_shape_value(i,face.get_blend_shape_value(i)*(1.-rest))
    var gaze: Vector2=a._eyes*(1.-rest)
    face.set_instance_shader_parameter("expression",Vector4(gaze.x,gaze.y,eyes,mouth))
