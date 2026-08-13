class_name Mission
extends RefCounted

## Một nhiệm vụ đang nằm trên Bảng Nhiệm Vụ của một người chơi.
##
## Đây là dữ liệu thuần, không biết gì về giao diện và cũng không tự đổi lấy
## chính mình: mọi phép chuyển trạng thái đều đi qua `Missions`. Nhờ vậy hai máy
## trong cùng một ván chạy cùng một chuỗi lời gọi thì dựng ra đúng một tấm bảng
## như nhau — điều bắt buộc trong ván đồng bộ theo lượt này, vì bảng nhiệm vụ
## không được gửi qua mạng mà mỗi máy tự dựng lại.
##
## Nhiệm vụ luôn thuộc về đúng một người: `player_id`. Việc của người này không
## bao giờ nhích tiến độ cho người kia.

## Đời của một nhiệm vụ.
enum Status {
	AVAILABLE,  ## đã được giao nhưng người chơi chưa nhận
	ACTIVE,     ## đang làm
	COMPLETED,  ## đã đủ điều kiện, chờ tới lấy thưởng
	FAILED,     ## quá hạn hoặc vi phạm điều kiện thất bại
	CLAIMED,    ## đã xong hẳn, thưởng đã trao
}

## Loại mục tiêu. Đây là cách phân loại việc phải làm, dùng cho lời văn và bộ
## lọc; còn thứ thật sự làm tiến độ nhích là `event`.
const KIND_COUNT := "count"    ## làm đủ số lần: ba đơn hàng, năm món đồ
const KIND_REACH := "reach"    ## có mặt ở một nơi
const KIND_ACTION := "action"  ## làm một việc cụ thể: đăng bài, giúp một người
const KIND_MONEY := "money"    ## trong ví có đủ tiền
const KIND_EVENT := "event"    ## giải quyết một biến cố
const KIND_JOB := "job"        ## một việc thuộc nghề đang làm

## Nguồn giao việc. Ai cũng đưa được nhiệm vụ lên bảng, và bảng nhớ ai đã đưa.
const SRC_SYSTEM := "system"      ## trò chơi giao thẳng
const SRC_JOB := "job"            ## nghề nghiệp đang làm
const SRC_NPC := "npc"            ## một người trong thành phố nhờ vả
const SRC_BUILDING := "building"  ## một công trình
const SRC_EVENT := "event"        ## một biến cố đang diễn ra
const SRC_SPECIAL := "special"    ## nhiệm vụ đặc biệt của cốt truyện

## Còn chừng này lượt trở xuống thì nhiệm vụ được coi là sắp hết hạn, và giao
## diện phải nói ra điều đó.
const URGENT_TURNS := 2

var id: String = ""
var player_id: String = ""

var title: String = ""
var description: String = ""

var source: String = SRC_SYSTEM
var source_id: String = ""
var source_event_id: String = ""
var source_action_id: String = ""

var status: Status = Status.AVAILABLE

## Loại mục tiêu, một trong các KIND_*.
var kind: String = KIND_COUNT

## Tên sự kiện gameplay làm tiến độ nhích, ví dụ "post" hay "order". Rỗng nghĩa
## là nhiệm vụ không nghe sự kiện nào mà được đo bằng trạng thái hiện tại của
## nhân vật (tiền trong ví, nghề đang làm) ở `Missions.settle()`.
var event: String = ""

## Chi tiết lọc của sự kiện: công trình phải tới, dấu ẩn danh của bài đăng, mã
## biến cố phải giải quyết. Rỗng thì sự kiện nào cùng tên cũng tính.
var tag: String = ""

var target: int = 1
var progress: int = 0

## Lượt nhiệm vụ được tạo ra, và lượt người chơi nhận lời.
var created_turn: int = 0
var accepted_turn: int = 0

## Hạn tính bằng lượt, 0 nghĩa là không có hạn. Đồng hồ chỉ chạy từ lúc nhận.
var duration: int = 0

## Lượt CUỐI CÙNG còn được làm, 0 khi chưa nhận hoặc khi việc không có hạn.
## Nhận ở lượt 10 với hạn 5 lượt thì làm được ở các lượt 10, 11, 12, 13, 14 —
## tức là `deadline_turn` bằng 14. Hết lượt 14 mà chưa xong là thất bại.
var deadline_turn: int = 0

## Phần thưởng và hình phạt, mỗi thứ một bảng { loại: giá trị }. Xem
## `Missions.grant()` để biết bảng này nhận những loại nào.
var reward: Dictionary = {}
var penalty: Dictionary = {}

## Hình phạt áp dụng ở đầu mỗi lượt nhiệm vụ vẫn còn ACTIVE. Dùng cho việc mà
## mỗi lượt chậm trễ đều gây hậu quả, khác với `penalty` chỉ áp dụng khi quá hạn.
var recurring_penalty: Dictionary = {}

## Việc bắt buộc hay không. Trò chơi không ép ai làm gì — cờ này để giao diện
## nói rõ mức hệ trọng, và để các hệ thống sau này tra hỏi.
var mandatory: bool = false

## Đã trao thưởng và đã phạt chưa. Hai cái chốt này giữ cho một nhiệm vụ không
## bao giờ trả công hai lần hay phạt hai lần.
var rewarded: bool = false
var penalized: bool = false

## Nhiệm vụ đã được người chơi chia sẻ lên BUBBLE chưa. Đây là chốt vĩnh viễn:
## một nhiệm vụ chỉ được đăng đúng một lần, bất kể công khai hay ẩn danh.
var bubble_shared: bool = false

## Người chơi đã mở bảng nhìn thấy việc này chưa. Việc vừa được giao thì chưa,
## và chấm báo trên biểu tượng bảng nhiệm vụ đếm đúng những cái chưa ấy — nhận
## được việc mới mà bảng thì nằm im một chỗ, không có cái chấm thì chẳng ai biết
## mà mở ra xem.
var seen: bool = false


## Còn mấy lượt nữa để làm, tính cả lượt đang chơi. Không bao giờ âm: quá hạn
## rồi thì còn 0 lượt.
##
## Việc chưa nhận thì cái trả về là trọn vẹn thời hạn của nó, vì đồng hồ chỉ bắt
## đầu chạy từ lúc nhận lời.
func remaining_turns(round_number: int) -> int:
	if duration <= 0:
		return 0
	if status == Status.AVAILABLE:
		return duration
	return maxi(deadline_turn - round_number + 1, 0)


func has_deadline() -> bool:
	return duration > 0


## Đã tới lúc phải khép lại vì quá hạn chưa.
func is_overdue(round_number: int) -> bool:
	return status == Status.ACTIVE and has_deadline() and round_number > deadline_turn


## Sắp hết hạn tới nơi: còn ít lượt quá mà việc thì chưa xong.
func is_urgent(round_number: int) -> bool:
	if status != Status.ACTIVE or not has_deadline():
		return false
	return remaining_turns(round_number) <= URGENT_TURNS


## Nhiệm vụ còn đang sống trên bảng: chưa lấy thưởng và cũng chưa hỏng.
func is_open() -> bool:
	return status != Status.CLAIMED and status != Status.FAILED


## Đã khép lại hẳn, chỉ còn nằm trong phần lịch sử của bảng.
func is_closed() -> bool:
	return not is_open()


## Việc này còn chờ người chơi động tay không: chưa nhận, hoặc xong rồi mà chưa
## đi lấy thưởng.
func needs_attention() -> bool:
	return status == Status.AVAILABLE or status == Status.COMPLETED


## Tiến độ đã đủ chưa. Việc đo bằng trạng thái hiện tại cũng dùng chung phép so
## này, vì `Missions.settle()` chép trạng thái ấy vào `progress` trước.
func is_fulfilled() -> bool:
	return progress >= maxi(target, 1)


## Dạng thuần dữ liệu, để cất vào bản lưu ván hoặc gửi qua mạng khi nào trò chơi
## có hai thứ đó. Giữ đủ mọi cái chốt: nhiệm vụ dựng lại từ đây không được trao
## thưởng thêm lần nào hay phạt thêm lần nào.
func to_dict() -> Dictionary:
	return {
		"id": id,
		"player": player_id,
		"title": title,
		"description": description,
		"source": source,
		"source_id": source_id,
		"source_event_id": source_event_id,
		"source_action_id": source_action_id,
		"status": int(status),
		"kind": kind,
		"event": event,
		"tag": tag,
		"target": target,
		"progress": progress,
		"created_turn": created_turn,
		"accepted_turn": accepted_turn,
		"duration": duration,
		"deadline_turn": deadline_turn,
		"reward": reward.duplicate(true),
		"penalty": penalty.duplicate(true),
		"recurring_penalty": recurring_penalty.duplicate(true),
		"mandatory": mandatory,
		"rewarded": rewarded,
		"penalized": penalized,
		"bubble_shared": bubble_shared,
		"seen": seen,
	}


static func from_dict(data: Dictionary) -> Mission:
	var mission := Mission.new()
	mission.id = data.get("id", "")
	mission.player_id = data.get("player", "")
	mission.title = data.get("title", "")
	mission.description = data.get("description", "")
	mission.source = data.get("source", SRC_SYSTEM)
	mission.source_id = data.get("source_id", "")
	mission.source_event_id = data.get("source_event_id", "")
	mission.source_action_id = data.get("source_action_id", "")
	mission.status = int(data.get("status", Status.AVAILABLE)) as Status
	mission.kind = data.get("kind", KIND_COUNT)
	mission.event = data.get("event", "")
	mission.tag = data.get("tag", "")
	mission.target = maxi(int(data.get("target", 1)), 1)
	mission.progress = maxi(int(data.get("progress", 0)), 0)
	mission.created_turn = int(data.get("created_turn", 0))
	mission.accepted_turn = int(data.get("accepted_turn", 0))
	mission.duration = int(data.get("duration", 0))
	mission.deadline_turn = int(data.get("deadline_turn", 0))
	mission.reward = (data.get("reward", {}) as Dictionary).duplicate(true)
	mission.penalty = (data.get("penalty", {}) as Dictionary).duplicate(true)
	mission.recurring_penalty = (data.get("recurring_penalty", {}) as Dictionary).duplicate(true)
	mission.mandatory = bool(data.get("mandatory", false))
	mission.rewarded = bool(data.get("rewarded", false))
	mission.penalized = bool(data.get("penalized", false))
	mission.bubble_shared = bool(data.get("bubble_shared", false))
	mission.seen = bool(data.get("seen", false))
	return mission
