extends RefCounted
## Only the local crowd planner needs to see these neighbours. No spawn
## slot, weapon target, wallet, shop reservation or second avatar.
const Person=preload("res://street/leben_person.gd")
const Ink=preload("res://fx/kontakt.gd")
var _stand:Array[Person]=[null,null]
var _connected:=[[],[]]
var shade:Ink

func _clear(i:int) -> void:
    if not _stand[i]: return
    for p in _connected[i]:
        if is_instance_valid(p):
            p.neighbours.erase(_stand[i])
    _connected[i].clear()
    _stand[i].queue_free()
    _stand[i]=null

func reset() -> void:
    for i in 2: _clear(i)
    if shade: shade.hide()

func _space(c,i:int) -> void:
    var h=c.people[i]
    if not h or c.gap[i]>48.:
        _clear(i)
        return
    if not _stand[i]:
        var neighbour:=Person.new()
        _stand[i]=neighbour
        neighbour.uid=-2600-i
        neighbour.rest=INF
        neighbour.person_id=h.person_id
        neighbour.pos=Vector2(h.anchor.x,h.anchor.z)
        neighbour.avatar=h
        h.add_child(neighbour)
    var standing:=_stand[i]
    # The crowd rebuilds this short-lived list for each sector. Publish
    # only in the two metres either side of the actual handoff.
    var live:Array=_connected[i]
    for j in range(live.size()-1,-1,-1):
        var p=live[j]
        if not is_instance_valid(p):
            live.remove_at(j)
        elif p.pos.distance_squared_to(standing.pos)>10.:
            p.neighbours.erase(standing)
            live.remove_at(j)
    for p:Person in c.game.leben.people:
        if p.pos.distance_squared_to(standing.pos)>8.: continue
        if not live.has(p): live.append(p)
        if not p.neighbours.has(standing):
            p.neighbours.append(standing)

func tick(c) -> void:
    if not shade:
        shade=Ink.new()
        c.add_child(shade)
    shade.count=0
    shade.eye=c.game.camera.global_position
    shade.sight=-c.game.camera.global_basis.z
    for i in 2:
        _space(c,i)
        if c.people[i]: shade.actor(c.people[i],c.people[i].anchor)
    shade.visible=shade.count>0
    shade.multimesh.visible_instance_count=shade.count
