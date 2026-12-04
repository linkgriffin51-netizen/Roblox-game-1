extends RefCounted
# Byte-level BPE tokenizer for Qwen 2.5, built from the words and merges stored in the model file.
# Text -> word ids (encode) and ids -> text a piece at a time (Decoder).

const IM_START := 151644
const IM_END := 151645
const END_OF_TEXT := 151643
# Qwen2's pre-tokenizer: splits text into words, numbers, punctuation and spaces before BPE.
const SPLIT := "(?i:'s|'t|'re|'ve|'m|'ll|'d)|[^\\r\\n\\p{L}\\p{N}]?\\p{L}+|\\p{N}| ?[^\\s\\p{L}\\p{N}]+[\\r\\n]*|\\s*[\\r\\n]+|\\s+(?!\\S)|\\s+"

var _vocab := {}          # word string -> id
var _words: PackedStringArray
var _ranks := {}          # "a b" -> merge rank
var _byte_char := []      # byte -> its stand-in character
var _char_byte := {}      # stand-in character -> byte
var _split := RegEx.new()
var _cache := {}


func _init(words: PackedStringArray, merges: PackedStringArray) -> void:
	_words = words
	for i in words.size():
		_vocab[words[i]] = i
	for i in merges.size():
		_ranks[merges[i]] = i
	var bs := []
	for b in range(33, 127):
		bs.append(b)
	for b in range(161, 173):
		bs.append(b)
	for b in range(174, 256):
		bs.append(b)
	_byte_char.resize(256)
	var n := 0
	for b in 256:
		var c: int
		if b in bs:
			c = b
		else:
			c = 256 + n
			n += 1
		_byte_char[b] = String.chr(c)
		_char_byte[String.chr(c)] = b
	_split.compile(SPLIT)


func encode(text: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	var pos := 0
	while pos < text.length():
		var a := text.find("<|im_start|>", pos)
		var b := text.find("<|im_end|>", pos)
		var next := a if a >= 0 and (b < 0 or a < b) else b
		if next < 0:
			_encode_plain(text.substr(pos), out)
			break
		_encode_plain(text.substr(pos, next - pos), out)
		if next == a:
			out.append(IM_START)
			pos = next + 12
		else:
			out.append(IM_END)
			pos = next + 10
	return out


func _encode_plain(text: String, out: PackedInt32Array) -> void:
	if text.is_empty():
		return
	for m in _split.search_all(text):
		var word := m.get_string()
		if not _cache.has(word):
			_cache[word] = _bpe(word)
		out.append_array(_cache[word])


func _bpe(word: String) -> PackedInt32Array:
	var parts := []
	for b in word.to_utf8_buffer():
		parts.append(_byte_char[b])
	while parts.size() > 1:
		var best := -1
		var best_rank := 1 << 30
		for i in parts.size() - 1:
			var r: int = _ranks.get(parts[i] + " " + parts[i + 1], -1)
			if r >= 0 and r < best_rank:
				best_rank = r
				best = i
		if best < 0:
			break
		var a: String = parts[best]
		var b: String = parts[best + 1]
		var merged := []
		var i := 0
		while i < parts.size():
			if i < parts.size() - 1 and parts[i] == a and parts[i + 1] == b:
				merged.append(a + b)
				i += 2
			else:
				merged.append(parts[i])
				i += 1
		parts = merged
	var ids := PackedInt32Array()
	for p in parts:
		ids.append(_vocab.get(p, 0))
	return ids


func word_bytes(id: int) -> PackedByteArray:
	var out := PackedByteArray()
	if id >= _words.size() or id >= END_OF_TEXT:
		return out
	for c in _words[id]:
		out.append(_char_byte.get(c, 63))
	return out


func decode(ids: PackedInt32Array) -> String:
	var d := Decoder.new(self)
	for id in ids:
		d.push(id)
	return d.text + d.flush()


# Turns ids into text as they arrive, holding back a half-finished UTF-8 letter.
class Decoder:
	var tok
	var text := ""
	var _pending := PackedByteArray()

	func _init(t) -> void:
		tok = t

	func push(id: int) -> String:
		_pending.append_array(tok.word_bytes(id))
		var keep := _incomplete_tail(_pending)
		var ready := _pending.slice(0, _pending.size() - keep)
		_pending = _pending.slice(_pending.size() - keep)
		var s := ready.get_string_from_utf8()
		text += s
		return s

	func flush() -> String:
		var s := _pending.get_string_from_utf8()
		_pending = PackedByteArray()
		return s

	static func _incomplete_tail(b: PackedByteArray) -> int:
		var n := b.size()
		for back in range(1, mini(4, n + 1)):
			var c := b[n - back]
			if c & 0xC0 == 0x80:
				continue
			var need := 1
			if c & 0xE0 == 0xC0:
				need = 2
			elif c & 0xF0 == 0xE0:
				need = 3
			elif c & 0xF8 == 0xF0:
				need = 4
			return back if need > back else 0
		return 0
