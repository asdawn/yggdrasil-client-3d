# core/tlv_writer.gd — TLV 写（与 server/internal/tlv Writer 语义一致：小端、单字段≤255 截断）
class_name TLVWriter
extends RefCounted
var buf := PackedByteArray()


func _field(tag: int, payload: PackedByteArray) -> void:
	if payload.size() > 255:
		payload = payload.slice(0, 255)
	buf.append(tag)
	buf.append(payload.size())
	buf.append_array(payload)


func u8(tag: int, v: int) -> void:
	_field(tag, PackedByteArray([v & 0xFF]))


func u16(tag: int, v: int) -> void:
	var p := PackedByteArray()
	p.resize(2)
	p.encode_u16(0, v)
	_field(tag, p)


func u32(tag: int, v: int) -> void:
	var p := PackedByteArray()
	p.resize(4)
	p.encode_u32(0, v)
	_field(tag, p)


func str(tag: int, v: String) -> void:
	_field(tag, v.to_utf8_buffer())
