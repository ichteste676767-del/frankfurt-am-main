extends RefCounted
## Settings and progress retain their existing ConfigFile formats. Complete
## entries preceding a damaged final line can still be recovered by Godot.

static func read(path: String) -> ConfigFile:
    var file:=ConfigFile.new()
    var result:=file.load(path)
    if result==ERR_PARSE_ERROR:
        var old:=path+".defekt"
        if not FileAccess.file_exists(old):
            DirAccess.copy_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(old))
        return file
    return file if result==OK else null

static func number(file: ConfigFile,section: String,key: String,fallback: float) -> float:
    var value: Variant=file.get_value(section,key,fallback)
    if value is int or (value is float and is_finite(value)):
        return float(value)
    return fallback

static func boolean(file: ConfigFile,section: String,key: String,fallback: bool) -> bool:
    var value: Variant=file.get_value(section,key,fallback)
    return value if value is bool else fallback

static func store(file: ConfigFile,path: String) -> Error:
    # Put the small candidate beside the original. A partial write or
    # failed rename keeps the old file intact and allows an autosave retry.
    var target:=ProjectSettings.globalize_path(path)
    var temp:=target+".tmp."+str(OS.get_process_id())
    var encoded:=file.encode_to_text().to_utf8_buffer()
    var output:=FileAccess.open(temp,FileAccess.WRITE)
    if not output:
        return FileAccess.get_open_error()
    output.store_buffer(encoded)
    output.flush()
    var status:=output.get_error()
    output.close()
    if status==OK:
        if FileAccess.get_file_as_bytes(temp)==encoded:
            status=DirAccess.rename_absolute(temp,target)
        else:
            status=ERR_FILE_CANT_WRITE
    if status!=OK and FileAccess.file_exists(temp):
        DirAccess.remove_absolute(temp)
    return status
