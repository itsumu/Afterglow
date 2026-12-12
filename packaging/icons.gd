extends SceneTree

# macOS ICNS, PNG payloads at the native and Retina sizes.
func _initialize():
	var path = OS.get_cmdline_user_args()[0]
	var file = FileAccess.open(path, FileAccess.WRITE)
	if not file:
		quit(1)
		return
	file.big_endian = true
	file.store_buffer("icns".to_ascii_buffer())
	file.store_32(0)
	var svg = FileAccess.get_file_as_string("res://packaging/emblem.svg")
	var entries = {"icp4":16, "icp5":32, "icp6":64, "ic07":128, "ic08":256, "ic09":512, "ic10":1024, "ic11":32, "ic12":64, "ic13":256, "ic14":512}
	for tag in entries:
		var im=Image.new()
		if im.load_svg_from_string(svg,entries[tag]/1024.)!=OK:
			quit(1)
			return
		var data = im.save_png_to_buffer()
		file.store_buffer(tag.to_ascii_buffer())
		file.store_32(8+data.size())
		file.store_buffer(data)
	var length_ = file.get_position()
	file.seek(4)
	file.store_32(length_)
	file.close()
	quit()
