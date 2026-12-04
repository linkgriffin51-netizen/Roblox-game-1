extends RefCounted
# Reads the header of a GGUF model file: its settings (key -> value) and where each tensor's
# bytes are. Only the parts the game needs are kept as real values; long arrays other than the
# tokenizer's words, their scores and kinds are skipped.

const KEEP_ARRAYS := ["tokenizer.ggml.tokens", "tokenizer.ggml.scores", "tokenizer.ggml.token_type"]

var meta := {}
var tensors := {}      # name -> {type, dims, offset (from the start of the file), size}
var error := ""


static func type_size(type: int, count: int) -> int:
	match type:
		0: return count * 4                  # F32
		1: return count * 2                  # F16
		8: return count / 32 * 34            # Q8_0
		6: return count / 32 * 22            # Q5_0
		12: return count / 256 * 144         # Q4_K
		14: return count / 256 * 210         # Q6_K
	return -1


func read(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		error = "can't open " + path
		return false
	if f.get_32() != 0x46554747:   # "GGUF"
		error = "not a GGUF file"
		return false
	var version := f.get_32()
	if version < 2:
		error = "GGUF version %d is too old" % version
		return false
	var n_tensors := f.get_64()
	var n_kv := f.get_64()
	for i in n_kv:
		var key := _str(f)
		var t := f.get_32()
		meta[key] = _value(f, t, key)
	var infos := []
	for i in n_tensors:
		var name := _str(f)
		var nd := f.get_32()
		var dims := []
		var count := 1
		for k in nd:
			var d := f.get_64()
			dims.append(d)
			count *= d
		var type := f.get_32()
		var off := f.get_64()
		infos.append([name, type, dims, off, count])
	var align: int = meta.get("general.alignment", 32)
	var start := f.get_position()
	start = (start + align - 1) / align * align
	for e in infos:
		tensors[e[0]] = {"type": e[1], "dims": e[2], "offset": start + e[3], "size": type_size(e[1], e[4])}
	return true


func _str(f: FileAccess) -> String:
	var n := f.get_64()
	return f.get_buffer(n).get_string_from_utf8()


func _value(f: FileAccess, t: int, key: String) -> Variant:
	match t:
		0: return f.get_8()
		1: var v := f.get_8(); return v - 256 if v > 127 else v
		2: return f.get_16()
		3: var v := f.get_16(); return v - 65536 if v > 32767 else v
		4: return f.get_32()
		5: var v := f.get_32(); return v - 4294967296 if v > 2147483647 else v
		6: return f.get_float()
		7: return f.get_8() != 0
		8: return _str(f)
		10, 11: return f.get_64()
		12: return f.get_double()
		9:
			var et := f.get_32()
			var n := f.get_64()
			if et == 8:
				var keep := key in KEEP_ARRAYS
				var out := PackedStringArray()
				if keep:
					out.resize(n)
				for i in n:
					var len := f.get_64()
					if keep:
						out[i] = f.get_buffer(len).get_string_from_utf8()
					else:
						f.seek(f.get_position() + len)
				return out
			if key in KEEP_ARRAYS and (et == 6 or et == 5 or et == 4):
				var raw := f.get_buffer(n * 4)
				return raw.to_float32_array() if et == 6 else raw.to_int32_array()
			var sizes := {0: 1, 1: 1, 2: 2, 3: 2, 4: 4, 5: 4, 6: 4, 7: 1, 10: 8, 11: 8, 12: 8}
			f.seek(f.get_position() + n * sizes.get(et, 0))
			return null
	return null
