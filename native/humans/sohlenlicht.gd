extends RefCounted

## Project the worn shoe, after the last pose layer. The heel and ball
## follow the ankle, while the toe can flex independently at push-off.
## One plane per foot, in the same MultiMesh as the soft body shadow.
const Human=preload("res://humans/human.gd")
const RANGE:=14.

static func stamp(mesh: MultiMesh,start: int,human: Human,ground: float) -> int:
    var h:=human.hold
    var pose:=human.matrices
    var world:=human.global_transform
    var scale:=world.basis.y.length()*human.height/1.76
    var count:=start
    for side in 2:
        if count>=mesh.instance_count:
            break
        var j:=16+4*side
        var ankle:=world*pose[h._ids[j]]
        var heel:=ankle*h._heel[side]
        var ball:=ankle*h._ball[side]
        var toe:=world*(pose[h._ids[j+1]]*h._toe[side])
        if minf(minf(heel.y,ball.y),toe.y)-ground>.36:
            continue
        var delta:=toe-heel
        delta.y=.0
        var span:=delta.length()
        var along:=delta/span if span>.001 else Vector3.BACK
        var across:=Vector3(along.z,.0,-along.x)
        var center:=(heel+toe)*.5
        center.y=ground
        # The plane's X and Z scales carry width and projected length.
        # Its unused normal scale marks the ball along the heel-to-toe line.
        var pivot:=clampf(along.dot(ball-heel)/maxf(span,.001),.53,.91)
        var axes:=Basis(across*(.102*scale),Vector3.UP*pivot,along*maxf(span,.018))
        var roll:=clampf(ankle.basis.z.y*signf(ankle.basis.z.dot(across)),-.5,.5)
        mesh.set_instance_transform(count,Transform3D(axes,center))
        # Forward+ stores signed floats. The three heights are relative to
        # the floor and negative W distinguishes the shoe from old stamps.
        mesh.set_instance_custom_data(count,Color(heel.y-ground,ball.y-ground,toe.y-ground,roll-2.))
        count+=1
    return count
