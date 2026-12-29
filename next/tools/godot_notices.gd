extends SceneTree

func _initialize() -> void:
	var file := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	file.store_line(Engine.get_license_text())
	for part in Engine.get_copyright_info():
		file.store_line(part.name)
		for section in part.parts:
			file.store_line("\n".join(section.copyright))
			file.store_line(section.license)
	var licenses := Engine.get_license_info()
	for name in licenses:
		file.store_line(name+"\n"+licenses[name])
	file.close()
	quit()
