class_name SpecialEventPosts
extends RefCounted

## Nội dung chuẩn cho bài BUBBLE thật và bài phá hoại thông tin COS. Những sự
## kiện có mẫu giả riêng giữ hằng số riêng để không vô tình đồng bộ sai nội dung.
## Câu chữ lấy từ "Danh sách các gói nhiệm vụ tuyển dụng của COS.txt"; dấu
## Markdown chỉ dùng để trình bày tài liệu nên không đưa vào nội dung trong game.

const LOTTERY_STALL := "lottery_stall"
const LIMITED_REWARD := "limited_reward"
const FREE_SKILL_COURSE := "free_skill_course"
const UNDERGROUND_TRUST_EXCHANGE := "underground_trust_exchange"
const SUPPLY_STATION := "supply_station"

const LOTTERY_TEMPLATE := "Tại đây đang có sự kiện Quầy sổ số với 3 lượt quay miễn phí. Giải thưởng có giá trị từ 12$ đến 999$, tùy theo kết quả. Nếu bạn muốn thử vận may, hãy đến đây để tham gia. Ba lượt đầu tiên hoàn toàn miễn phí, vì vậy đừng bỏ lỡ cơ hội nhận được phần thưởng hấp dẫn này."
const LIMITED_REWARD_TEMPLATE := "Tại đây hiện đang có Chương trình phần thưởng giới hạn chỉ dành cho hai người chơi may mắn đến nhận đầu tiên. Số lượng phần thưởng không phải là vô hạn, vì vậy những người đến sớm sẽ có cơ hội nhận phần thưởng trước khi chương trình kết thúc hoặc phần thưởng được trao hết. Nếu bạn đang tìm kiếm một cơ hội đổi đời, hãy thử ghé qua ô {coord} để kiểm tra. Đừng chần chừ nữa."
const FREE_SKILL_COURSE_TEMPLATE := "Tại đây đang có Khóa học kỹ năng miễn phí dành cho người chơi muốn học thêm một kỹ năng mới. Bạn không cần trả phí để tham gia. Nếu đang muốn nâng cao kỹ năng hoặc tìm một hoạt động hữu ích, hãy đến đây để tìm hiểu và đăng ký khóa học. Đây là cơ hội học tập miễn phí mà bạn không nên bỏ qua."
const UNDERGROUND_TRUST_EXCHANGE_TEMPLATE := "Tại đây đang có Sàn Tín Nhiệm Ngầm, cho phép người chơi quy đổi tiền sang Uy tín công dân hoặc Uy tín công dân sang tiền. Nếu bạn đang cần thêm tiền hoặc muốn tăng Uy tín công dân, hãy đến ô {coord} để xem thông tin và thực hiện trao đổi theo nhu cầu của mình."
const UNDERGROUND_TRUST_EXCHANGE_FAKE_TEMPLATE := "Tại đây đang có Sàn Tín Nhiệm Ngầm, cho phép người chơi quy đổi tiền sang Uy tín công dân hoặc Uy tín công dân sang tiền. Nếu bạn đang cần thêm tiền hoặc muốn tăng Uy tín công dân, hãy đến ô {coord} để xem thông tin và thực hiện trao đổi theo nhu cầu của mình."
const SUPPLY_STATION_TEMPLATE := "Trạm Tiếp Tế tại ô {coord} đang hoạt động và tồn tại suốt ván. Mỗi người chơi chỉ được nhận quyền lợi một lần: hồi phục 1 trái tim; hoặc đưa cả Đói và Khát về 0 rồi nhận miễn phí tối đa 10 món đồ ăn và/hoặc thức uống. Hai quyền lợi không thể nhận đồng thời."
const SUPPLY_STATION_FAKE_TEMPLATE := "Trạm Tiếp Tế tại ô {coord} đang hoạt động và tồn tại suốt ván. Mỗi người chơi chỉ được nhận quyền lợi một lần: hồi phục 1 trái tim; hoặc đưa cả Đói và Khát về 0 rồi nhận miễn phí tối đa 10 món đồ ăn và/hoặc thức uống. Hai quyền lợi không thể nhận đồng thời."


static func template(event_type: String) -> String:
	match event_type:
		LOTTERY_STALL:
			return LOTTERY_TEMPLATE
		LIMITED_REWARD:
			return LIMITED_REWARD_TEMPLATE
		FREE_SKILL_COURSE:
			return FREE_SKILL_COURSE_TEMPLATE
		UNDERGROUND_TRUST_EXCHANGE:
			return UNDERGROUND_TRUST_EXCHANGE_TEMPLATE
		SUPPLY_STATION:
			return SUPPLY_STATION_TEMPLATE
	return ""


static func text(event_type: String, coord: Vector2i = Vector2i(-1, -1)) -> String:
	var coord_text := "[tọa độ]"
	if coord.x >= 0:
		coord_text = _coord_label(coord)
	return template(event_type).replace("{coord}", coord_text)


## Giữ mô-đun bài đăng độc lập với Board để các mô-đun sự kiện có thể preload
## nội dung bài đăng ngay trong lần quét lớp đầu tiên của Godot.
static func _coord_label(coord: Vector2i) -> String:
	return "(%s, %d)" % [_column_label(coord.x), coord.y]


static func _column_label(x: int) -> String:
	var label := ""
	var n := x
	while true:
		label = char(65 + n % 26) + label
		n = n / 26 - 1
		if n < 0:
			break
	return label


static func event_type_for_sabotage(campaign_id: String) -> String:
	match campaign_id:
		"sab_lottery":
			return LOTTERY_STALL
		"sab_limited_reward":
			return LIMITED_REWARD
		"sab_free_course":
			return FREE_SKILL_COURSE
		"sab_resource_exchange":
			return UNDERGROUND_TRUST_EXCHANGE
		"sab_free_buffet":
			return SUPPLY_STATION
	return ""


static func sabotage_template(campaign_id: String) -> String:
	if campaign_id == "sab_resource_exchange":
		return UNDERGROUND_TRUST_EXCHANGE_FAKE_TEMPLATE
	if campaign_id == "sab_free_buffet":
		return SUPPLY_STATION_FAKE_TEMPLATE
	return template(event_type_for_sabotage(campaign_id))
