# core/tlv_frame.gd — 帧封装：msg_id(u16)|flags(u8)|seq(u16)|len(u16) + body
class_name TLVFrame
extends RefCounted
const HEADER_SIZE := 7


static func pack(msg_id: int, flags: int, seq: int, body: PackedByteArray) -> PackedByteArray:
	var f := PackedByteArray()
	f.resize(HEADER_SIZE)
	f.encode_u16(0, msg_id)
	f[2] = flags
	f.encode_u16(3, seq)
	f.encode_u16(5, body.size())
	f.append_array(body)
	return f
