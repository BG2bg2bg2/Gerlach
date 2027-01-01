extends SceneTree
func _init():
	var f=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	f.store_string("GODOT ENGINE\n\n"+Engine.get_license_text()+"\n\nTHIRD-PARTY PARTS INCLUDED IN THE ENGINE\n\n")
	for c in Engine.get_copyright_info():
		f.store_string(c.name+"\n")
		for p in c.parts:
			for x in p.copyright: f.store_string("  (c) "+x+"\n")
			f.store_string("  License: "+p.license+"\n")
		f.store_string("\n")
	var l=Engine.get_license_info()
	for k in l: f.store_string("---- "+k+" ----\n"+l[k]+"\n\n")
	quit()
