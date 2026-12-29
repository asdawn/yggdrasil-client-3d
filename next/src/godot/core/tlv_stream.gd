# core/tlv_stream.gd — TCP 粘包/半包切帧器
class_name FrameStream
extends RefCounted
var _acc := PackedByteArray()


func feed(data: PackedByteArray) -> void:
	_acc.append_array(data)


# try_next() -> [] 或 [{"id","flags","seq","body"}]
func try_next() -> Array:
	if _acc.size() < TLVFrame.HEADER_SIZE:
		return []
	var body_len := _acc.decode_u16(5)
	var total := TLVFrame.HEADER_SIZE + body_len
	if _acc.size() < total:
		return []
	var out := {
		"id": _acc.decode_u16(0),
		"flags": _acc[2],
		"seq": _acc.decode_u16(3),
		"body": _acc.slice(TLVFrame.HEADER_SIZE, total),
	}
	_acc = _acc.slice(total)
	return [out]
