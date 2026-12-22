@tool
extends RefCounted

# Flatten external references into a private directory. Android cannot resolve
# editor import paths, and mounting a PCK would permanently shadow res://.
const LIMIT := 32 * 1024 * 1024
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
	var entry := _pack(path)
	DirAccess.remove_absolute(temp)
	if not error.is_empty() or entry.is_empty():
		return PackedByteArray()
	return var_to_bytes([path, entry, files]).compress(FileAccess.COMPRESSION_DEFLATE)

func _pack(path: String) -> String:
	if paths.has(path):
		return paths[path]
	if not path.begins_with("res://") or path.simplify_path() != path or paths.size() >= 512:
		error = "Unsupported dependency or too many files · " + path
		return ""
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
				# Scripts retain the project's preload graph and global classes.
				line = uid.sub(line, "")
				if not dep.ends_with(".gd"):
					var local := _pack(dep)
					if local.is_empty():
						return ""
					line = line.replace(match_path.get_string(), ' path="' + local + '"')
				lines[i] = line
		bytes = "\n".join(lines).to_utf8_buffer()
	total += bytes.size()
	if total > LIMIT or bytes.is_empty():
		error = "Empty file or scene above 32 MiB · " + path
		return ""
	files[name] = bytes
	return name
