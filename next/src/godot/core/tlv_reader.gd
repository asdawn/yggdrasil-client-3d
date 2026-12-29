# core/tlv_reader.gd — TLV 读（未知 tag 由调用方 match 默认分支跳过，前向兼容）
class_name TLVReader
extends RefCounted
var _data: PackedByteArray
var _pos := 0
var tag := 0
var value := PackedByteArray()


func _init(data: PackedByteArray) -> void:
	_data = data


func next() -> bool:
	if _pos + 2 > _data.size():
		return false
	var l := _data[_pos + 1]
	var end := _pos + 2 + l
	if end > _data.size():
		return false
	tag = _data[_pos]
	value = _data.slice(_pos + 2, end)
	_pos = end
	return true


func u8() -> int:
	return value[0] if value.size() >= 1 else 0


func u16() -> int:
	return value.decode_u16(0) if value.size() >= 2 else 0


func u32() -> int:
	return value.decode_u32(0) if value.size() >= 4 else 0


func str() -> String:
	return value.get_string_from_utf8()
