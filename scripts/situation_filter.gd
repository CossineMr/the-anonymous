class_name SituationFilter
extends RefCounted

## Bộ lọc tình huống dùng chung cho mọi công trình.
##
## Bước vào một công trình thì ô ấy bốc ra một tình huống. Bốc đều tay thì có
## người ghé mười lần vẫn chưa thấy bảng tuyển dụng, nên chỗ này nhớ lại những
## tình huống đã gặp và chỉ bốc trong phần còn lại: rổ vơi dần thì cơ hội gặp
## bảng tuyển dụng dâng lên, và chậm nhất tới lần ghé thứ N — N là số tình huống
## đang mở với người ấy — là chắc chắn gặp. Bảng tuyển dụng chưa gặp thì không
## bao giờ bị đá khỏi rổ, vì rổ chỉ gạt đi những cái ĐÃ gặp.
##
## Danh sách nhớ nằm trên chính người chơi (`Player.seen`), mỗi công trình một
## khoá riêng: bộ lọc của ô này không đụng gì tới ô kia, và người chơi này không
## đụng gì tới người chơi kia.
##
## Bốn lúc danh sách được nạp lại từ đầu:
##
##   * vừa gặp bảng tuyển dụng — chu kỳ khép lại, mở hẳn một chu kỳ mới;
##   * đã đi hết một vòng, mọi tình huống đang mở đều gặp qua;
##   * người chơi rời khỏi công việc của công trình ấy;
##   * người chơi lên Cấp nghề 2 tại đó — và từ lúc ấy ô thôi lọc hẳn.

## Giá trị `needs` của bảng tuyển dụng trong tệp dữ liệu.
const RECRUIT := "recruit"

## Cấp nghề mà tới đó thì công trình thôi lọc.
const LEVEL_DONE := 2


## Khai báo bộ lọc của một công trình.
##
## Dựng lại mỗi lần dùng chứ không giữ sẵn: mấy cái cổng phụ thuộc vào người chơi
## đang đứng trước cửa, mà mỗi người một cảnh.
class Rule extends RefCounted:
	## Khoá của danh sách nhớ trên `Player.seen`.
	var key: String

	## Danh sách tình huống gốc của công trình.
	var situations: Array

	## Điều kiện mở của từng loại tình huống: giá trị `needs` -> đang đúng hay
	## không. Tình huống không khai `needs` thì lúc nào cũng mở, còn `needs` nào
	## công trình quên khai ở đây thì coi như đang đóng — thiếu sót phải lộ ra
	## bằng cách tình huống không hiện, chứ không phải hiện sai lúc.
	var gates: Dictionary

	## Nghề mở ra từ công trình này, rỗng nếu ô không tuyển ai.
	var job: String

	## Ô này có dùng bộ lọc không. Khai `"filter": false` trong tệp dữ liệu của ô
	## là tắt hẳn: tình huống bốc đều tay theo cơ chế thường của ô.
	var on: bool


static func rule(key: String, situations: Array, gates: Dictionary = {},
		job: String = "", on: bool = true) -> Rule:
	var out := Rule.new()
	out.key = key
	out.situations = situations
	out.gates = gates
	out.job = job
	out.on = on
	return out


## Tình huống của lượt này.
static func pick(rule_: Rule, actor: Player, rng: RandomNumberGenerator) -> Dictionary:
	var open := open_list(rule_, actor)
	if open.is_empty():
		return {}
	if not filtering(rule_, actor):
		return _one(open, rng)
	var pool: Array = []
	for entry: Dictionary in open:
		if not actor.has_seen(rule_.key, entry.get("id", "")):
			pool.append(entry)
	return _one(pool if not pool.is_empty() else open, rng)


## Ghi nhận người chơi vừa trải qua một tình huống, rồi nạp lại danh sách nếu tới
## lúc. Gọi ở Giai đoạn Thực thi, sau khi cửa sổ đã đóng.
static func note(rule_: Rule, actor: Player, picked: Dictionary) -> void:
	if actor == null or not filtering(rule_, actor):
		return
	actor.mark_seen(rule_.key, picked.get("id", ""))
	if is_recruit(picked) or exhausted(rule_, actor):
		reset(actor, rule_.key)


## Nạp lại danh sách tình huống của một công trình. Gọi thẳng ở những lúc không
## do một lần ghé sinh ra: rời việc, lên chức, bị đuổi.
static func reset(actor: Player, key: String) -> void:
	if actor != null:
		actor.seen.erase(key)


## Bảng tuyển dụng: tình huống duy nhất mà gặp xong là khép luôn chu kỳ.
static func is_recruit(entry: Dictionary) -> bool:
	return entry.get("needs", "") == RECRUIT


## Ô này có đang lọc cho người chơi này không.
static func filtering(rule_: Rule, actor: Player) -> bool:
	if not rule_.on:
		return false
	# Lên Cấp nghề 2 tại đây rồi thì thôi: người chơi đã đi hết đoạn đường mà bộ
	# lọc sinh ra để dẫn tới, không việc gì phải ưu tiên bảng tuyển dụng nữa.
	if actor != null and not rule_.job.is_empty() \
			and actor.job == rule_.job and actor.job_level >= LEVEL_DONE:
		return false
	return true


## Những tình huống còn nghĩa lý với người chơi này.
static func open_list(rule_: Rule, actor: Player) -> Array:
	var out: Array = []
	for entry: Dictionary in rule_.situations:
		var needs: String = entry.get("needs", "")
		if needs.is_empty() or bool(rule_.gates.get(needs, false)):
			out.append(entry)
	return out


## Tình huống mang mã này có đang mở với người chơi không.
static func is_open(rule_: Rule, actor: Player, id: String) -> bool:
	for entry: Dictionary in open_list(rule_, actor):
		if entry.get("id", "") == id:
			return true
	return false


## Đã đi hết một vòng chưa: mọi tình huống đang mở đều đã gặp qua.
static func exhausted(rule_: Rule, actor: Player) -> bool:
	for entry: Dictionary in open_list(rule_, actor):
		if not actor.has_seen(rule_.key, entry.get("id", "")):
			return false
	return true


static func _one(list: Array, rng: RandomNumberGenerator) -> Dictionary:
	if list.is_empty():
		return {}
	var gen := rng
	if gen == null:
		gen = RandomNumberGenerator.new()
		gen.randomize()
	return list[gen.randi_range(0, list.size() - 1)]
