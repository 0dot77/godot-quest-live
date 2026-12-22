@tool
extends RefCounted

# Flatten external references into a private directory. Android cannot resolve
# editor import paths, and mounting a PCK would permanently shadow res://.
const LIMIT := 256 * 1024 * 1024
const FILE_LIMIT := 128 * 1024 * 1024
var entries := []
var references := RegEx.new()
var files := {}
var paths := {}
var error := ""
var total := 0
var temp := ""
var attribute := RegEx.new()
var uid := RegEx.new()

func build(path: String) -> PackedByteArray:
	temp = "user://quest-live-build-%d" % get_instance_id()
	DirAccess.make_dir_recursive_absolute(temp)
	attribute.compile(' path="([^"]+)"')
	uid.compile(' uid="[^"]+"')
	# Skip comments and ordinary string literals. Only rewrite literal
	# preload() and extends paths, never dynamic load expressions.
	references.compile("""(?m)#[^\\n]*|(?:\\bpreload\\s*\\(\\s*|^\\s*extends\\s+)["']([^"'\\n]+)["']|"(?:\\\\.|[^"\\\\])*"|'(?:\\\\.|[^'\\\\])*'""")
	var entry := _pack(path)
	DirAccess.remove_absolute(temp)
	if not error.is_empty() or entry.is_empty():
		return PackedByteArray()
	var header := var_to_bytes([path, entry, entries])
	var result := PackedByteArray()
	result.resize(4)
	result.encode_u32(0, header.size())
	result.append_array(header)
	for item in entries:
		result.append_array(files[item[0]])
	files.clear()
	return result

func _store(path: String, name: String, bytes: PackedByteArray) -> String:
	total += bytes.size()
	if total > LIMIT or bytes.size() > FILE_LIMIT or bytes.is_empty():
		error = "Empty resource, file above 128 MiB or scene above 256 MiB · " + path
		return ""
	var encoded := bytes.compress(FileAccess.COMPRESSION_ZSTD)
	entries.append([name, encoded.size(), bytes.size(), path if name.ends_with(".gd") else ""])
	files[name] = encoded
	return name

func _script(path: String) -> String:
	var name := str(paths.size()) + ".gd"
	paths[path] = name
	var source := FileAccess.get_file_as_string(path)
	var matches := references.search_all(source)
	matches.reverse()
	for found in matches:
		var dep: String = found.get_string(1)
		if dep.is_empty():
			continue
		if dep.begins_with("uid://"):
			dep = ResourceUID.get_id_path(ResourceUID.text_to_id(dep))
		elif not dep.begins_with("res://"):
			dep = path.get_base_dir().path_join(dep).simplify_path()
		if dep.begins_with("res://addons/quest_live/"):
			continue
		var local := _pack(dep)
		if local.is_empty():
			return ""
		source = source.left(found.get_start(1)) + local + source.substr(found.get_end(1))
	return _store(path, name, source.to_utf8_buffer())

func _pack(path: String) -> String:
	if paths.has(path):
		return paths[path]
	if not path.begins_with("res://") or path.simplify_path() != path or paths.size() >= 512:
		error = "Unsupported dependency or too many files · " + path
		return ""
	if path.ends_with(".gd"):
		return _script(path)
	var resource := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if resource == null:
		error = "Cannot load · " + path
		return ""
	var ext := ".tscn" if resource is PackedScene else ".tres"
	if resource is Texture2D and not resource is AtlasTexture:
		var image: Image = resource.get_image()
		if image == null or image.is_empty() or (image.is_compressed() and image.decompress() != OK):
			error = "Cannot read texture · " + path
			return ""
		resource = ImageTexture.create_from_image(image)
		ext = ".res"
	var name := str(paths.size()) + ext
	paths[path] = name
	var out := temp.path_join(name)
	if ResourceSaver.save(resource, out) != OK:
		error = "Cannot serialize · " + path
		return ""
	var bytes := FileAccess.get_file_as_bytes(out)
	DirAccess.remove_absolute(out)
	if ext != ".res":
		var lines := bytes.get_string_from_utf8().split("\n")
		for i in lines.size():
			var line := lines[i]
			if i == 0:
				lines[i] = uid.sub(line, "")
			elif line.begins_with("[ext_resource "):
				var match_path := attribute.search(line)
				if not match_path:
					error = "Missing dependency path · " + path
					return ""
				var dep := match_path.get_string(1)
				line = uid.sub(line, "")
				if not dep.begins_with("res://addons/quest_live/"):
					var local := _pack(dep)
					if local.is_empty():
						return ""
					line = line.replace(match_path.get_string(), ' path="' + local + '"')
				lines[i] = line
		bytes = "\n".join(lines).to_utf8_buffer()
	return _store(path, name, bytes)
