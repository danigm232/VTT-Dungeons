class_name QrCodeGenerator
extends RefCounted

## Pure-GDScript ISO/IEC 18004 Byte-mode QR Code generator (Versions 1..10, ECC-M).
## Produces crisp black-on-light Image/ImageTexture directly from live LAN URLs and tokens.

# [total_codewords, ecc_per_block, g1_blocks, g1_data, g2_blocks, g2_data] for ECC-M (ISO 18004 Table 9)
const VERSION_SPEC_M := {
	1: [26, 10, 1, 16, 0, 0],
	2: [44, 16, 1, 28, 0, 0],
	3: [70, 26, 1, 44, 0, 0],
	4: [100, 18, 2, 32, 0, 0],
	5: [134, 24, 2, 43, 0, 0],
	6: [172, 16, 4, 27, 0, 0],
	7: [196, 18, 4, 31, 0, 0],
	8: [242, 22, 2, 38, 2, 39],
	9: [292, 22, 3, 36, 2, 37],
	10: [346, 26, 4, 43, 1, 44],
}

const ALIGN_COORDS := {
	1: [],
	2: [6, 18],
	3: [6, 22],
	4: [6, 26],
	5: [6, 30],
	6: [6, 34],
	7: [6, 22, 38],
	8: [6, 24, 42],
	9: [6, 26, 46],
	10: [6, 28, 50],
}

const REMAINDER_BITS := {1: 0, 2: 7, 3: 7, 4: 7, 5: 7, 6: 7, 7: 0, 8: 0, 9: 0, 10: 0}

static var _gf_exp: PackedInt32Array
static var _gf_log: PackedInt32Array

static func _ensure_gf() -> void:
	if _gf_exp.size() == 512:
		return
	_gf_exp.resize(512)
	_gf_log.resize(256)
	var x := 1
	for i in range(255):
		_gf_exp[i] = x
		_gf_log[x] = i
		x <<= 1
		if (x & 0x100) != 0:
			x ^= 0x11D
	for i in range(255, 512):
		_gf_exp[i] = _gf_exp[i - 255]

static func _gf_mul(a: int, b: int) -> int:
	if a == 0 or b == 0:
		return 0
	return _gf_exp[_gf_log[a] + _gf_log[b]]

static func _rs_generator(degree: int) -> PackedInt32Array:
	_ensure_gf()
	var poly := PackedInt32Array([1])
	for i in range(degree):
		var next := PackedInt32Array()
		next.resize(poly.size() + 1)
		next.fill(0)
		var root := _gf_exp[i]
		for j in range(poly.size()):
			next[j] ^= poly[j]
			next[j + 1] ^= _gf_mul(poly[j], root)
		poly = next
	return poly

static func _rs_encode(data: PackedInt32Array, ecc_len: int) -> PackedInt32Array:
	var gen := _rs_generator(ecc_len)
	var work := PackedInt32Array()
	work.resize(data.size() + ecc_len)
	work.fill(0)
	for i in range(data.size()):
		work[i] = data[i]
	for i in range(data.size()):
		var coef := work[i]
		if coef != 0:
			for j in range(gen.size()):
				work[i + j] ^= _gf_mul(gen[j], coef)
	var out := PackedInt32Array()
	out.resize(ecc_len)
	for i in range(ecc_len):
		out[i] = work[data.size() + i]
	return out

static func _pick_version(byte_len: int) -> int:
	for v in range(1, 11):
		var spec: Array = VERSION_SPEC_M[v]
		var total_data: int = int(spec[2]) * int(spec[3]) + int(spec[4]) * int(spec[5])
		var count_bits := 8 if v <= 9 else 16
		var overhead_bits := 4 + count_bits
		var avail_bytes := int(floor(float(total_data * 8 - overhead_bits) / 8.0))
		if byte_len <= avail_bytes:
			return v
	return -1

static func _append_bits(bits: PackedInt32Array, val: int, count: int) -> void:
	for i in range(count - 1, -1, -1):
		bits.append((val >> i) & 1)

static func _encode_codewords(bytes: PackedByteArray, version: int) -> PackedInt32Array:
	var spec: Array = VERSION_SPEC_M[version]
	var ecc_len: int = int(spec[1])
	var g1_cnt: int = int(spec[2])
	var g1_len: int = int(spec[3])
	var g2_cnt: int = int(spec[4])
	var g2_len: int = int(spec[5])
	var total_data := g1_cnt * g1_len + g2_cnt * g2_len

	var bits := PackedInt32Array()
	_append_bits(bits, 0b0100, 4) # Byte mode
	_append_bits(bits, bytes.size(), 8 if version <= 9 else 16)
	for b in bytes:
		_append_bits(bits, int(b), 8)

	var max_bits := total_data * 8
	var term := mini(4, max_bits - bits.size())
	for _i in range(term):
		bits.append(0)
	while bits.size() % 8 != 0:
		bits.append(0)
	var pad_idx := 0
	while bits.size() < max_bits:
		_append_bits(bits, 0xEC if (pad_idx % 2 == 0) else 0x11, 8)
		pad_idx += 1

	var data_cw := PackedInt32Array()
	data_cw.resize(total_data)
	for i in range(total_data):
		var v := 0
		for b in range(8):
			v = (v << 1) | bits[i * 8 + b]
		data_cw[i] = v

	var data_blocks: Array[PackedInt32Array] = []
	var ecc_blocks: Array[PackedInt32Array] = []
	var offset := 0
	for _i in range(g1_cnt):
		var blk := data_cw.slice(offset, offset + g1_len)
		data_blocks.append(blk)
		ecc_blocks.append(_rs_encode(blk, ecc_len))
		offset += g1_len
	for _i in range(g2_cnt):
		var blk := data_cw.slice(offset, offset + g2_len)
		data_blocks.append(blk)
		ecc_blocks.append(_rs_encode(blk, ecc_len))
		offset += g2_len

	var out := PackedInt32Array()
	var max_data_blk := maxi(g1_len, g2_len)
	for col in range(max_data_blk):
		for blk in data_blocks:
			if col < blk.size():
				out.append(blk[col])
	for col in range(ecc_len):
		for blk in ecc_blocks:
			out.append(blk[col])
	return out

static func _bch_format(data: int) -> int:
	var d := data << 10
	while _bit_len(d) >= 11:
		d ^= 0x537 << (_bit_len(d) - 11)
	return ((data << 10) | d) ^ 0x5412

static func _bch_version(version: int) -> int:
	var d := version << 12
	while _bit_len(d) >= 13:
		d ^= 0x1F25 << (_bit_len(d) - 13)
	return (version << 12) | d

static func _bit_len(n: int) -> int:
	var l := 0
	var v := n
	while v > 0:
		v >>= 1
		l += 1
	return l

static func _set_finder(modules: PackedInt32Array, reserved: PackedByteArray, size: int, r0: int, c0: int) -> void:
	for dr in range(-1, 8):
		for dc in range(-1, 8):
			var r := r0 + dr
			var c := c0 + dc
			if r < 0 or r >= size or c < 0 or c >= size:
				continue
			var dark := false
			if dr >= 0 and dr <= 6 and dc >= 0 and dc <= 6:
				dark = (dr == 0 or dr == 6 or dc == 0 or dc == 6) or (dr >= 2 and dr <= 4 and dc >= 2 and dc <= 4)
			var idx := r * size + c
			modules[idx] = 1 if dark else 0
			reserved[idx] = 1

static func _set_align(modules: PackedInt32Array, reserved: PackedByteArray, size: int, rc: int, cc: int) -> void:
	for dr in range(-2, 3):
		for dc in range(-2, 3):
			var r := rc + dr
			var c := cc + dc
			var idx := r * size + c
			var dark := (maxi(absi(dr), absi(dc)) != 1)
			modules[idx] = 1 if dark else 0
			reserved[idx] = 1

static func _mask_fn(mask_id: int, r: int, c: int) -> bool:
	match mask_id:
		0: return (r + c) % 2 == 0
		1: return r % 2 == 0
		2: return c % 3 == 0
		3: return (r + c) % 3 == 0
		4: return (int(floor(float(r) / 2.0)) + int(floor(float(c) / 3.0))) % 2 == 0
		5: return ((r * c) % 2) + ((r * c) % 3) == 0
		6: return (((r * c) % 2) + ((r * c) % 3)) % 2 == 0
		7: return (((r + c) % 2) + ((r * c) % 3)) % 2 == 0
	return false

static func _write_format_and_version(modules: PackedInt32Array, size: int, version: int, mask_id: int) -> void:
	# ECC-M format indicator is 0b00
	var fmt := _bch_format((0b00 << 3) | mask_id)
	for i in range(15):
		var bit := (fmt >> i) & 1
		if i < 6:
			modules[i * size + 8] = bit
		elif i < 8:
			modules[(i + 1) * size + 8] = bit
		else:
			modules[(size - 15 + i) * size + 8] = bit
		if i < 8:
			modules[8 * size + (size - 1 - i)] = bit
		elif i < 9:
			modules[8 * size + 7] = bit
		else:
			modules[8 * size + (14 - i)] = bit
	modules[(size - 8) * size + 8] = 1

	if version >= 7:
		var vbits := _bch_version(version)
		for i in range(18):
			var bit := (vbits >> i) & 1
			var a := int(floor(float(i) / 3.0))
			var b := i % 3
			modules[a * size + (size - 11 + b)] = bit
			modules[(size - 11 + b) * size + a] = bit

static func _penalty(modules: PackedInt32Array, size: int) -> int:
	var score := 0
	# N1: runs >= 5 in rows and cols
	for r in range(size):
		var run_col := modules[r * size]
		var run_len := 1
		for c in range(1, size):
			var v := modules[r * size + c]
			if v == run_col:
				run_len += 1
			else:
				if run_len >= 5:
					score += 3 + (run_len - 5)
				run_col = v
				run_len = 1
		if run_len >= 5:
			score += 3 + (run_len - 5)
	for c in range(size):
		var run_col := modules[c]
		var run_len := 1
		for r in range(1, size):
			var v := modules[r * size + c]
			if v == run_col:
				run_len += 1
			else:
				if run_len >= 5:
					score += 3 + (run_len - 5)
				run_col = v
				run_len = 1
		if run_len >= 5:
			score += 3 + (run_len - 5)
	# N2: 2x2 blocks
	for r in range(size - 1):
		for c in range(size - 1):
			var s := modules[r * size + c] + modules[r * size + c + 1] + modules[(r + 1) * size + c] + modules[(r + 1) * size + c + 1]
			if s == 0 or s == 4:
				score += 3
	# N3: finder-like 1:1:3:1:1 patterns
	for r in range(size):
		for c in range(size - 10):
			var ok1 := true
			var ok2 := true
			var pat1 := [1, 0, 1, 1, 1, 0, 1, 0, 0, 0, 0]
			var pat2 := [0, 0, 0, 0, 1, 0, 1, 1, 1, 0, 1]
			for k in range(11):
				if modules[r * size + c + k] != pat1[k]: ok1 = false
				if modules[r * size + c + k] != pat2[k]: ok2 = false
				if not ok1 and not ok2: break
			if ok1: score += 40
			if ok2: score += 40
	for c in range(size):
		for r in range(size - 10):
			var ok1 := true
			var ok2 := true
			var pat1 := [1, 0, 1, 1, 1, 0, 1, 0, 0, 0, 0]
			var pat2 := [0, 0, 0, 0, 1, 0, 1, 1, 1, 0, 1]
			for k in range(11):
				if modules[(r + k) * size + c] != pat1[k]: ok1 = false
				if modules[(r + k) * size + c] != pat2[k]: ok2 = false
				if not ok1 and not ok2: break
			if ok1: score += 40
			if ok2: score += 40
	# N4: dark module ratio
	var dark := 0
	for v in modules:
		dark += v
	var pct := float(dark) * 100.0 / float(size * size)
	var k5 := int(floor(absf(pct - 50.0) / 5.0))
	score += k5 * 10
	return score

static func build_matrix(text: String) -> Dictionary:
	var bytes := text.to_utf8_buffer()
	var version := _pick_version(bytes.size())
	if version < 1:
		return {"ok": false, "size": 0, "modules": PackedInt32Array()}
	var size := 17 + 4 * version
	var cw := _encode_codewords(bytes, version)
	var base := PackedInt32Array()
	base.resize(size * size)
	base.fill(0)
	var reserved := PackedByteArray()
	reserved.resize(size * size)
	reserved.fill(0)

	_set_finder(base, reserved, size, 0, 0)
	_set_finder(base, reserved, size, 0, size - 7)
	_set_finder(base, reserved, size, size - 7, 0)

	var coords: Array = ALIGN_COORDS[version]
	for r_val in coords:
		var r_a: int = int(r_val)
		for c_val in coords:
			var c_a: int = int(c_val)
			if reserved[r_a * size + c_a] == 0:
				_set_align(base, reserved, size, r_a, c_a)

	for i in range(8, size - 8):
		var bit := 1 if (i % 2 == 0) else 0
		if reserved[6 * size + i] == 0:
			base[6 * size + i] = bit
			reserved[6 * size + i] = 1
		if reserved[i * size + 6] == 0:
			base[i * size + 6] = bit
			reserved[i * size + 6] = 1

	# Reserve format areas
	for i in range(9):
		if i != 6:
			reserved[8 * size + i] = 1
			reserved[i * size + 8] = 1
	for i in range(size - 8, size):
		reserved[8 * size + i] = 1
		reserved[i * size + 8] = 1
	reserved[(size - 8) * size + 8] = 1
	base[(size - 8) * size + 8] = 1

	if version >= 7:
		for a in range(6):
			for b in range(3):
				reserved[a * size + (size - 11 + b)] = 1
				reserved[(size - 11 + b) * size + a] = 1

	# Build bit stream (codewords + remainder bits)
	var data_bits := PackedInt32Array()
	for w in cw:
		for b in range(7, -1, -1):
			data_bits.append((w >> b) & 1)
	for _i in range(int(REMAINDER_BITS[version])):
		data_bits.append(0)

	# Zigzag placement
	var bit_idx := 0
	var dir_up := true
	var col := size - 1
	while col > 0:
		if col == 6:
			col -= 1
		var r := size - 1 if dir_up else 0
		while r >= 0 and r < size:
			for dc: int in [0, -1]:
				var c: int = col + dc
				var idx: int = r * size + c
				if reserved[idx] == 0:
					var val := data_bits[bit_idx] if bit_idx < data_bits.size() else 0
					base[idx] = val
					bit_idx += 1
			r += -1 if dir_up else 1
		dir_up = not dir_up
		col -= 2

	var best_mask := 0
	var best_score := 1 << 30
	var best_modules := PackedInt32Array()
	for m in range(8):
		var cand := base.duplicate()
		for r in range(size):
			for c in range(size):
				var idx := r * size + c
				if reserved[idx] == 0 and _mask_fn(m, r, c):
					cand[idx] ^= 1
		_write_format_and_version(cand, size, version, m)
		var sc := _penalty(cand, size)
		if sc < best_score:
			best_score = sc
			best_mask = m
			best_modules = cand

	return {"ok": true, "version": version, "mask": best_mask, "size": size, "modules": best_modules}

static func to_image(text: String, scale: int = 5, margin: int = 2, fg: Color = Color(0.06, 0.08, 0.10, 1.0), bg: Color = Color(0.98, 0.97, 0.95, 1.0)) -> Image:
	var res := build_matrix(text)
	if not bool(res.get("ok", false)):
		return null
	var size: int = int(res["size"])
	var modules: PackedInt32Array = res["modules"]
	var px := (size + margin * 2) * scale
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	img.fill(bg)
	for r in range(size):
		for c in range(size):
			if modules[r * size + c] == 1:
				img.fill_rect(Rect2i((c + margin) * scale, (r + margin) * scale, scale, scale), fg)
	return img

static func to_texture(text: String, scale: int = 5, margin: int = 2) -> Texture2D:
	var img := to_image(text, scale, margin)
	if img == null:
		return null
	return ImageTexture.create_from_image(img)
