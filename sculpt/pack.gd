extends SceneTree
## godot --headless --path game -s ../sculpt/pack.gd -- папка_з_bin [id...]: сітки .bin -> chars/*.res із рівнями деталізації
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for id in a.slice(1):
		var f := FileAccess.open("%s/%s.bin" % [a[0], id], FileAccess.READ)
		var r := Resource.new()
		while f.get_position() < f.get_length():
			var part := f.get_buffer(8).get_string_from_ascii().strip_edges()
			var nv := f.get_32()
			var ni := f.get_32()
			var d := f.get_buffer(nv * 56).to_float32_array()
			var ar := []
			ar.resize(Mesh.ARRAY_MAX)
			var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var u := PackedVector2Array(); var w := PackedVector2Array()
			for i in nv:
				var o := i * 14
				v.append(Vector3(d[o], d[o + 1], d[o + 2]))
				n.append(Vector3(d[o + 3], d[o + 4], d[o + 5]).normalized())
				c.append(Color(d[o + 6], d[o + 7], d[o + 8], d[o + 9]))
				u.append(Vector2(d[o + 10], d[o + 11]))
				w.append(Vector2(clampf(d[o + 12], -2, 2), clampf(d[o + 13], -2, 2)))
			ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = n; ar[Mesh.ARRAY_COLOR] = c; ar[Mesh.ARRAY_TEX_UV] = u; ar[Mesh.ARRAY_TEX_UV2] = w
			ar[Mesh.ARRAY_INDEX] = f.get_buffer(ni * 4).to_int32_array()
			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, ar, [], {}, null, part, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			im.generate_lods(60, 25, [])
			r.set_meta(part, im.get_mesh())
		ResourceSaver.save(r, "res://chars/%s.res" % id, ResourceSaver.FLAG_COMPRESS)
	quit()
