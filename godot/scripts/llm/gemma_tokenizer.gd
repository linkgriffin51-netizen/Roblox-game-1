extends RefCounted
# Gemma 3's tokenizer (SentencePiece-style, as llama.cpp does it): the text is cut at special
# words first (<start_of_turn>, runs of new lines or spaces...), then each piece has its spaces
# turned into "▁" and its letters glued together pair by pair, best-scoring pair first, as long
# as the glued text is a word of the vocabulary. Letters that aren't words become byte words
# (<0x41>...).

const BOS := 2
const EOS := 1
const START_OF_TURN := 105
const END_OF_TURN := 106

var words: PackedStringArray
var scores: PackedFloat32Array
var _ids := {}                 # word -> id
var _specials := {}            # first letter -> [[text, id], ...] longest first (control words: only when asked)
var _user_words := {}          # the same for the always-on ones (new lines, spaces, tags)
var _byte_id := PackedInt32Array()
var _word_bytes := {}          # id -> bytes (cache)


func _init(tokens: PackedStringArray, token_scores: PackedFloat32Array, types: PackedInt32Array) -> void:
	words = tokens
	scores = token_scores
	_byte_id.resize(256)
	for i in tokens.size():
		var t := tokens[i]
		match types[i]:
			1:
				_ids[t] = i
			3:
				if t.begins_with("<") and t.ends_with(">"):
					_add(_specials, t, i)
			4:
				_add(_user_words, t, i)
				_add(_specials, t, i)
			6:
				_byte_id[t.substr(3, 2).hex_to_int()] = i
	var longest_first := func(a: Array, b: Array) -> bool: return a[0].length() > b[0].length()
	for d in [_specials, _user_words]:
		for k in d:
			d[k].sort_custom(longest_first)


static func _add(d: Dictionary, t: String, id: int) -> void:
	if not d.has(t[0]):
		d[t[0]] = []
	d[t[0]].append([t, id])


# Text -> word ids. `specials`: also read <start_of_turn>, <bos>... written in the text as those
# words (for the game's own prompt text; never for what the player types).
func encode(text: String, specials := true) -> PackedInt32Array:
	var out := PackedInt32Array()
	var table: Dictionary = _specials if specials else _user_words
	var plain := ""
	var i := 0
	var n := text.length()
	while i < n:
		var hit := -1
		var hit_len := 0
		var c := text[i]
		if table.has(c):
			for e in table[c]:
				var w: String = e[0]
				if text.substr(i, w.length()) == w:
					hit = e[1]
					hit_len = w.length()
					break
		if hit >= 0:
			_spm(plain, out)
			plain = ""
			out.append(hit)
			i += hit_len
		else:
			plain += c
			i += 1
	_spm(plain, out)
	return out


func _spm(text: String, out: PackedInt32Array) -> void:
	if text == "":
		return
	text = text.replace(" ", "▁")
	var n := text.length()
	var sym: Array[String] = []
	var prev := PackedInt32Array()
	var nxt := PackedInt32Array()
	for k in n:
		sym.append(text[k])
		prev.append(k - 1)
		nxt.append(k + 1 if k + 1 < n else -1)
	# A max-heap of [score, -left, left, right, length].
	var heap: Array = []
	for k in range(1, n):
		_bigram(heap, sym, k - 1, k)
	while not heap.is_empty():
		var top: Array = _pop(heap)
		var l: int = top[2]
		var r: int = top[3]
		if sym[l] == "" or sym[r] == "" or sym[l].length() + sym[r].length() != top[4] or nxt[l] != r:
			continue
		sym[l] += sym[r]
		sym[r] = ""
		nxt[l] = nxt[r]
		if nxt[r] >= 0:
			prev[nxt[r]] = l
		if prev[l] >= 0:
			_bigram(heap, sym, prev[l], l)
		if nxt[l] >= 0:
			_bigram(heap, sym, l, nxt[l])
	var k := 0
	while k >= 0 and k < n:
		var s := sym[k]
		if _ids.has(s):
			out.append(_ids[s])
		else:
			for b in s.to_utf8_buffer():
				out.append(_byte_id[b])
		k = nxt[k]


func _bigram(heap: Array, sym: Array[String], l: int, r: int) -> void:
	var t: String = sym[l] + sym[r]
	if not _ids.has(t):
		return
	_push(heap, [scores[_ids[t]], -l, l, r, t.length()])


static func _better(a: Array, b: Array) -> bool:
	return a[0] > b[0] or (a[0] == b[0] and a[1] > b[1])


static func _push(heap: Array, e: Array) -> void:
	heap.append(e)
	var i := heap.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if not _better(heap[i], heap[p]):
			break
		var t = heap[i]
		heap[i] = heap[p]
		heap[p] = t
		i = p


static func _pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	if not heap.is_empty():
		heap[0] = last
		var i := 0
		var n := heap.size()
		while true:
			var a := i * 2 + 1
			var b := a + 1
			var m := i
			if a < n and _better(heap[a], heap[m]):
				m = a
			if b < n and _better(heap[b], heap[m]):
				m = b
			if m == i:
				break
			var t = heap[i]
			heap[i] = heap[m]
			heap[m] = t
			i = m
	return top


# The bytes a word stands for ("▁" is a space, <0x0A> is byte 10).
func word_bytes(id: int) -> PackedByteArray:
	if _word_bytes.has(id):
		return _word_bytes[id]
	var t := words[id]
	var b: PackedByteArray
	if t.length() == 6 and t.begins_with("<0x") and t.ends_with(">") and _byte_id[t.substr(3, 2).hex_to_int()] == id:
		b = PackedByteArray([t.substr(3, 2).hex_to_int()])
	else:
		b = t.replace("▁", " ").to_utf8_buffer()
	_word_bytes[id] = b
	return b


func decode(ids: PackedInt32Array) -> String:
	var b := PackedByteArray()
	for id in ids:
		b.append_array(word_bytes(id))
	return b.get_string_from_utf8()


# Turns word ids back into text as they come, holding back a half-finished letter.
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
