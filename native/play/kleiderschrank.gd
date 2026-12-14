extends RefCounted
## Only the confirmed look goes into settings. Trying things on never
## changes the other character or the appearance of an NPC using the scan.
const Profile=preload("res://play/profil.gd")
const Hair=preload("res://humans/frisur.gd")
const Clothes=preload("res://humans/garderobe.gd")
const PRICES:=[0,3900,4900,5400,6700,7800]
const SUBJECTS:=["kaan","jessi"]
var _cut:={"kaan":0,"jessi":0}
var _wear:={"kaan":0,"jessi":0}
var _owned:={"kaan":1,"jessi":1}
var _game

func setup(game) -> void:
    _game=game
    restore()

func read(config: ConfigFile) -> void:
    for id in SUBJECTS:
        var count:=Clothes.names(id).size()
        _cut[id]=clampi(int(Profile.number(config,id,"frisur",0)),0,Hair.names(id).size()-1)
        _owned[id]=(int(Profile.number(config,id,"kleiderschrank",1))&((1<<count)-1))|1
        var item:=clampi(int(Profile.number(config,id,"outfit",0)),0,count-1)
        _wear[id]=item if (_owned[id]&(1<<item))!=0 else 0

func write(config: ConfigFile) -> void:
    for id in SUBJECTS:
        config.set_value(id,"frisur",_cut[id])
        config.set_value(id,"outfit",_wear[id])
        config.set_value(id,"kleiderschrank",_owned[id])

func restore() -> void:
    var player=_game.player
    Hair.apply(player.avatar,_cut[player.subject])
    Clothes.apply(player.avatar,_wear[player.subject])

func names(shop: String) -> PackedStringArray:
    var id: String=_game.player.subject
    return Hair.names(id) if shop=="friseur" else Clothes.names(id)

func current(shop: String) -> int:
    var id: String=_game.player.subject
    return _cut[id] if shop=="friseur" else _wear[id]

func price(shop: String,index: int) -> int:
    if index<0 or index>=names(shop).size():
        return -1
    if shop=="friseur":
        return 0 if index==current(shop) else 2800
    return PRICES[index] if (_owned[_game.player.subject]&(1<<index))==0 else 0

func preview(shop: String,index: int) -> bool:
    if shop=="friseur":
        return Hair.apply(_game.player.avatar,index)
    return shop=="mode" and Clothes.apply(_game.player.avatar,index)

func confirm(shop: String,index: int) -> bool:
    var bill:=price(shop,index)
    if bill<0 or bill>_game.cash or not preview(shop,index):
        return false
    var id: String=_game.player.subject
    if shop=="friseur":
        _cut[id]=index
    else:
        _wear[id]=index
        _owned[id]|=1<<index
    _game.earn(-bill,names(shop)[index])
    _game._save_settings()
    return true
