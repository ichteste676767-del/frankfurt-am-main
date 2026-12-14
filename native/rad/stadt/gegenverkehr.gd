extends RefCounted
## Publish the footprint of a slow bicycle to the pedestrian proximity solver.
## They are only local neighbours, never crowd members, social targets or
## collision bodies. The ordinary walk planner owns all steps and poses.
const Person=preload("res://street/leben_person.gd")
const Ride=preload("res://rad/stadt/fahrt.gd")
var ends:Array[Person]=[]
var walkers:Array[Person]=[]

func setup(parent:Node3D,human) -> void:
    for i in 3:
        var end:=Person.new()
        end.name="Radkontakt%d"%i
        end.visible=false
        end.style="sport"
        end.person_id="Radkontakt"
        end.crossing=1.
        end.avatar=human
        parent.add_child(end)
        ends.append(end)

func clear() -> void:
    for p in walkers:
        if is_instance_valid(p):
            for end in ends:
                p.neighbours.erase(end)
    walkers.clear()

func share(r:Ride,people:Array) -> void:
    clear()
    if r.speed>2.65 or r.distance>67.: return
    for i in 3:
        var end:=ends[i]
        end.pos=r.at+r.dir*((i-1)*.48)
        end.facing=r.dir
        end.motion=r.dir*r.speed
        end.wish=end.motion
    for p:Person in people:
        if p.pos.distance_squared_to(r.at)>12.25: continue
        if p.busy or p.down: continue
        walkers.append(p)
        for end in ends:
            if p.pos.distance_squared_to(end.pos)>.305:
                p.neighbours.append(end)
