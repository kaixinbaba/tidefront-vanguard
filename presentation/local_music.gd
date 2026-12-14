extends RefCounted
## Installed audio is local to this profile. Nothing in a saved game or shared pack can request a path.
const LIMIT = 8388608
const EFFECT_LIMIT = 2097152
const FOLDER = "user://radio/"


## Only mono or stereo uncompressed PCM. Skip unrelated RIFF chunks and ignore sampler loop metadata.
static func _pcm(bytes: PackedByteArray):
	if bytes.slice(0, 4) != "RIFF".to_ascii_buffer() or bytes.slice(8, 12) != "WAVE".to_ascii_buffer():
		return null
	var stop = int(bytes.decode_u32(4)) + 8
	if stop > bytes.size():
		return null
	var rate = 0
	var channels = 0
	var bits = 0
	var pos = 12
	while pos + 8 <= stop:
		var chunk = bytes.slice(pos, pos + 4)
		var length = int(bytes.decode_u32(pos + 4))
		pos += 8
		if pos + length > stop:
			return null
		if chunk == "fmt ".to_ascii_buffer():
			if length < 16 or bytes.decode_u16(pos) != 1:
				return null
			channels = bytes.decode_u16(pos + 2)
			rate = bytes.decode_u32(pos + 4)
			bits = bytes.decode_u16(pos + 14)
			if channels not in [1, 2] or bits not in [8, 16] or rate < 8000 or rate > 96000:
				return null
		elif chunk == "data".to_ascii_buffer():
			if not channels or length < 1 or length % (channels * (bits >> 3)):
				return null
			var pcm = bytes.slice(pos, pos + length)
			if bits == 8:
				for i in pcm.size():
					pcm[i] ^= 128
			var sound = AudioStreamWAV.new()
			sound.format = AudioStreamWAV.FORMAT_16_BITS if bits == 16 else AudioStreamWAV.FORMAT_8_BITS
			sound.stereo = channels == 2
			sound.mix_rate = rate
			sound.loop_mode = AudioStreamWAV.LOOP_DISABLED
			sound.data = pcm
			return sound
		pos += length + (length & 1)
	return null


static func _decode(bytes, kind, effect = false):
	if bytes.size() < 128 or bytes.size() > (EFFECT_LIMIT if effect else LIMIT):
		return null
	var stream
	if kind == "wav" and effect:
		stream = _pcm(bytes)
	elif kind == "ogg":
		if bytes.slice(0, 4) != "OggS".to_ascii_buffer() or bytes.slice(29, 35) != "vorbis".to_ascii_buffer():
			return null
		stream = AudioStreamOggVorbis.load_from_buffer(bytes)
	elif kind == "mp3":
		if bytes.slice(0, 3) != "ID3".to_ascii_buffer() and not (bytes[0] == 255 and (bytes[1] & 224) == 224):
			return null
		stream = AudioStreamMP3.load_from_buffer(bytes)
	if (
		not stream
		or not is_finite(stream.get_length())
		or stream.get_length() < (0.015 if effect else 1.0)
		or stream.get_length() > (8.0 if effect else 720.0)
	):
		return null
	if kind != "wav":
		stream.loop = not effect
		stream.loop_offset = 0.0
	return stream


static func _digest(bytes):
	var ctx = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()


static func read(path):
	var f = FileAccess.open(path, FileAccess.READ)
	if not f or f.get_length() < 128 or f.get_length() > LIMIT:
		return PackedByteArray()
	return f.get_buffer(f.get_length())


static func metadata(meta, effect = false):
	if (
		not meta is Dictionary
		or not meta.get("name") is String
		or meta.name.length() > 60
		or meta.name.get_file() != meta.name
	):
		return {}
	if (
		meta.get("format") not in (["wav", "ogg", "mp3"] if effect else ["ogg", "mp3"])
		or not meta.get("hash") is String
		or meta.hash.length() != 64
		or not meta.hash.is_valid_hex_number(false)
	):
		return {}
	return {"name": meta.name, "format": meta.format, "hash": meta.hash}


static func recall(key, meta, effect = false):
	if not key.is_valid_ascii_identifier() or not metadata(meta, effect):
		return null
	var bytes = read(FOLDER + key + (".effect" if effect else ".music"))
	if bytes.is_empty() or _digest(bytes) != meta.hash:
		return null
	return _decode(bytes, meta.format, effect)


static func import_song(key, path, effect = false):
	var ext = path.get_extension().to_lower()
	if effect and (not key.is_valid_ascii_identifier() or ext not in ["wav", "ogg", "mp3"]):
		return {"error": "请选择 WAV、MP3 或 Ogg Vorbis 音效"}
	if not effect and (not key.is_valid_ascii_identifier() or ext not in ["ogg", "mp3"]):
		return {"error": "请选择 MP3 或 Ogg Vorbis 音乐"}
	var bytes = read(path)
	var stream = _decode(bytes, ext, effect)
	if effect and not stream:
		return {"error": "请选择 0.015 至 8 秒的 PCM WAV、MP3 或 Ogg 音效，最大 2 MiB"}
	if not stream:
		return {"error": "请选 1 秒至 12 分钟的 MP3 或 Ogg Vorbis，最大 8 MiB"}
	var digest = _digest(bytes)
	var folder = ProjectSettings.globalize_path(FOLDER)
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return {"error": "音频目录无法写入"}
	var target = folder.path_join(key + (".effect" if effect else ".music"))
	var scratch = target + ".%d-%d.tmp" % [OS.get_process_id(), Time.get_ticks_usec()]
	var file = FileAccess.open(scratch, FileAccess.WRITE)
	if not file:
		return {"error": "本机音频副本写入失败"}
	file.store_buffer(bytes)
	file.flush()
	var valid = file.get_error() == OK and file.get_length() == bytes.size()
	file.close()
	if (
		not valid
		or FileAccess.get_sha256(scratch) != digest
		or DirAccess.rename_absolute(scratch, target) != OK
	):
		DirAccess.remove_absolute(scratch)
		return {"error": "音频副本未通过校验，已保留原设置"}
	var meta = {"name": path.get_file().get_basename().left(60), "format": ext, "hash": digest}
	return {"error": "", "meta": meta, "stream": stream}
