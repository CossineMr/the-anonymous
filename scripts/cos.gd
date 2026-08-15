class_name Cos
extends RefCounted

## COS — thực thể trú trong thiết bị của người chơi.
##
## COS chen vào giữa DỮ LIỆU GỐC và THÔNG TIN HIỂN THỊ. Nó không ghi đè dữ liệu
## thật của ván bao giờ: giá thật của tô phở vẫn là 20 $ kể cả lúc người bị nhiễm
## đọc ra 10 $, và toạ độ thật của bài đăng vẫn là ô người viết đã chọn kể cả lúc
## người bị nhiễm đọc ra một ô khác.
##
## Mục tiêu không phải là "cho người chơi thấy số sai". Mục tiêu là mâu thuẫn giữa
## những người chơi: B trả 10 $ vì máy B ghi 10 $, A nhìn vào thấy khách trả thiếu
## và có quyền báo lỗi, và cả hai đều có lý do tin rằng mình đúng.
##
## BA ĐIỀU RÀNG BUỘC CÁCH DỰNG LỚP NÀY:
##
## 1. Ván chạy lockstep — mọi máy tự mô phỏng trọn ván từ một hạt giống, chỉ có
##    `TurnIntent` đi qua mạng. Nên COS không thể là "máy chủ nói dối một máy
##    khách": mức bẻ phải bốc TẤT ĐỊNH, để máy nào cũng tính ra đúng con số mà B
##    nhìn thấy. Máy của B đem nó ra vẽ, máy khác thì không, và Giai đoạn Thực thi
##    dựng lại được đúng cái B đã thấy lúc bấm — nhờ vậy không ai gửi lên một cái
##    giá bịa được.
##
## 2. CHỈ THIẾT BỊ NHIỄM MỚI BỊ BẺ. Máy sạch thì số nào cũng thật, không có ngoại
##    lệ nào. Nhờ vậy "bị COS" đúng nghĩa là "có nguy cơ nhận tin đã bị đổi", chứ
##    không phải một thứ nhiễu nền mà ai cũng chịu.
##
## 3. MỖI LƯỢT BỐC LẠI. B thấy 72 lượt này, lượt sau có thể thấy 63. Đây là chủ ý:
##    con số nhảy KHÔNG chứng minh được máy B nhiễm — có thể A mới là người nhiễm,
##    và COS vốn chỉ chặn một phần các luồng tin nên tin đúng xen tin sai là chuyện
##    thường. Trong cùng một lượt thì con số đứng yên, nếu không giao diện dựng lại
##    chục lần là nó nhấp nháy ngay trước mắt.
##
## Người bị nhiễm KHÔNG được báo gì cả: không dấu trên thanh trạng thái, không khoá
## nào trong `Game.observe()`. Đường duy nhất để biết là tự đối chiếu với người
## khác, hoặc dùng dịch vụ Tự kiểm tra COS trong ReportCOS.

## Thiết bị đã nhiễm thì COS chặn mọi luồng thông tin thuộc phạm vi của nó.
## Giữ hằng số thay vì trả thẳng `true` để luật 100% được kiểm thử rõ ràng.
const INTERCEPT_CHANCE := 1.0



## COS có tự đi tìm máy mới mỗi lượt không.
##
## Tắt cái này thì COS chỉ còn tới bằng đường người chơi tự bấm phải một đường
## dẫn, và bằng tay người dựng ván. Hai chỗ dùng tới:
##
##   * kiểm thử — một phép thử về ví tiền hay về nút phản đối mà lại vướng một
##     con COS gieo trúng giữa chừng thì nó không còn đo cái nó định đo nữa;
##   * chơi thử — muốn xem ván chạy ra sao khi chưa có COS thì tắt ở đây.
##
## Nó KHÔNG tắt bản thân cơ chế: máy đã nhiễm rồi thì vẫn bị bẻ như thường.
static var seeding_on: bool = true

## Ba trạng thái công dân trong luật COS. Trạng thái Đen dùng một cờ riêng để
## luồng hợp tác với COS có thể được bổ sung độc lập về sau.
const STATE_WHITE := "white"
const STATE_GRAY := "gray"
const STATE_BLACK := "black"
const FLAG_COLLABORATOR := "cos_collaborator"

## Giá bị kéo lệch trong khoảng này, tính theo phần của giá thật. Không bao giờ
## quá nửa: một con số vô lý thì ai cũng nhận ra ngay.
const PRICE_SKEW_MIN := 0.2
const PRICE_SKEW_MAX := 0.6

## Số tiền khách đã trả trên một đơn hàng lệch trong khoảng này — hẹp hơn hẳn giá
## trên Ngon Go, vì đây là chỗ khách ĐÃ trả tiền thật rồi: lệch nhiều quá thì ai
## cầm đơn lên cũng nghi ngay, còn lệch một khoản nhỏ mới đúng kiểu "sai số ghi sổ"
## khiến người đứng quầy phân vân.
const PAID_SKEW_MIN := 0.0
const PAID_SKEW_MAX := 0.2

## Toạ độ bị đẩy đi bấy nhiêu ô theo mỗi trục. Đủ xa để đi nhầm chỗ, đủ gần để
## người đọc vẫn tin đó là một nơi có thật ở quanh đấy.
const COORD_SKEW_MIN := 1
const COORD_SKEW_MAX := 3

## Một trục đứng yên với khả năng này, để hai trục không phải lúc nào cũng cùng
## lệch — toạ độ sai một nửa trông thật hơn toạ độ sai cả hai bên.
const COORD_HOLD_CHANCE := 0.3

const ORDER_FIELD_ITEM := "mon"
const ORDER_FIELD_PRICE := "tien"


# --- Máy này có nhiễm không -------------------------------------------------

## Thiết bị của người này có COS không.
##
## Nhận cả `null` vì giao diện gọi hàm này ở những chỗ chưa chắc đã có nhân vật:
## lúc ván chưa mở, hoặc người xem đã bị loại.
static func infected(actor: Player) -> bool:
	return actor != null and actor.phone != null and actor.phone.cos_since > 0


static func state_of(actor: Player) -> String:
	if actor != null and actor.flags.has(FLAG_COLLABORATOR):
		return STATE_BLACK
	if infected(actor):
		return STATE_GRAY
	return STATE_WHITE


static func reportable(actor: Player) -> bool:
	var state := state_of(actor)
	return state == STATE_GRAY or state == STATE_BLACK


static func mark_collaborator(actor: Player) -> void:
	if actor == null:
		return
	# Đen là đã hợp tác với COS, do đó đương nhiên cũng đang mang COS.
	if not actor.flags.has(FLAG_COLLABORATOR):
		actor.flags.append(FLAG_COLLABORATOR)
	if actor.phone != null and actor.phone.cos_since <= 0:
		actor.phone.cos_since = maxi(Game.round_number, 1)


## Gieo COS vào máy của người này. Đã nhiễm rồi thì không ghi đè, để cái mốc lượt
## nhiễm vẫn là lần đầu tiên. Người đang trong quy trình tuyển dụng không bị nhiễm.
static func infect(actor: Player, round_number: int) -> void:
	if actor == null or actor.phone == null or actor.phone.cos_since > 0:
		return
	if CosRecruitment.is_in_recruitment(actor):
		return
	actor.phone.cos_since = maxi(round_number, 1)


## Gỡ COS khỏi máy nhưng không thay đổi việc nhân vật đã cộng tác hay chưa.
static func cleanse(actor: Player) -> void:
	if actor == null or actor.phone == null:
		return
	actor.phone.cos_since = 0


## Quy trình tự kiểm tra của ReportCOS đưa tài khoản hoàn toàn về trạng thái Trắng.
static func restore_white(actor: Player) -> void:
	cleanse(actor)
	if actor != null:
		actor.flags.erase(FLAG_COLLABORATOR)


## Đã nhiễm được mấy lượt rồi, 0 khi máy sạch.
static func age(actor: Player, round_number: int) -> int:
	if not infected(actor):
		return 0
	return maxi(round_number - actor.phone.cos_since + 1, 1)


# --- Bốc tất định -----------------------------------------------------------

## Bộ sinh ngẫu nhiên của một luồng tin tới máy một người.
##
## Hạt giống gồm cả `Game.round_number`, nên mỗi lượt là một lần truyền tin mới —
## xem điều 3 ở đầu tệp. Trong một lượt thì nó đứng yên.
static func _rng(actor: Player, key: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("cos:%d:%s:%s:%d" % [
		Game.match_seed, actor.id, key, Game.round_number])
	return rng


## Luồng tin này có bị chặn không. Máy sạch thì không bao giờ.
##
## Phép thử đứng tách khỏi phép bốc giá trị mới, và mang khoá riêng: có vậy đổi
## biên lệch mới không kéo theo đổi luôn danh sách những luồng bị chặn.
static func intercepts(actor: Player, key: String) -> bool:
	if not infected(actor):
		return false
	return _rng(actor, "chan:%s" % key).randf() < INTERCEPT_CHANCE


## Một phần lệch có dấu, nằm trong [low, high] rồi ngẫu nhiên âm hay dương.
static func _skew(rng: RandomNumberGenerator, low: float, high: float) -> float:
	var amount := rng.randf_range(low, high)
	return -amount if rng.randf() < 0.5 else amount


# --- Những giá trị bị bẻ ----------------------------------------------------

## Một khoản tiền như người này nhìn thấy: giá món trên ứng dụng, tiền thưởng
## trong thư, con số trên một đơn hàng.
##
## Trả về đúng `real` khi máy sạch. Máy nhiễm luôn bị chặn; số đã bẻ luôn từ
## 1 $ trở lên — một món 0 $ không lừa được ai.
static func price_seen(actor: Player, key: String, real: int) -> int:
	if real <= 0 or not intercepts(actor, key):
		return real
	var rng := _rng(actor, key)
	var shown := int(round(float(real) * (1.0 + _skew(rng, PRICE_SKEW_MIN, PRICE_SKEW_MAX))))
	shown = maxi(shown, 1)
	# Giá nhỏ có thể bị làm tròn về đúng giá gốc. COS đã chặn thì thông tin phải
	# thật sự khác, không chỉ “trúng xác suất” trên giấy.
	return shown if shown != real else real + 1


## Số tiền khách đã trả, như nó đọc được trên một đơn hàng.
##
## Khác `price_seen()` ở biên lệch — dùng PAID_SKEW chứ không PRICE_SKEW — và ở
## chỗ hàm này gọi được NHIỀU LẦN NỐI TIẾP cho cùng một đơn: một lần cho thiết bị
## khách mua (nếu có khách thật), một lần nữa cho thiết bị người đứng quầy. Mỗi
## lần chỉ đổi con số nếu chính thiết bị ấy đang nhiễm, nên hai lớp không giẫm lên
## nhau — chỉ cộng dồn khi cả hai bên cùng nhiễm.
static func order_paid_seen(actor: Player, key: String, real: int) -> int:
	if real <= 0 or not intercepts(actor, key):
		return real
	var rng := _rng(actor, key)
	var shown := int(round(float(real) * (1.0 + _skew(rng, PAID_SKEW_MIN, PAID_SKEW_MAX))))
	shown = maxi(shown, 1)
	return shown if shown != real else real + 1


## Món/đồ uống mà một đơn hàng ghi, như nó đọc được trên màn hình của `actor`.
##
## Đổi sang một món KHÁC hẳn trong `pool`, không phải đổi tên gọi của đúng món cũ
## — món trên đơn literally là một món khác, để người đứng quầy pha/nấu đúng thứ
## đang ghi mà vẫn giao nhầm. Cùng một lẽ với `order_paid_seen()`: gọi nối tiếp
## được cho cả hai phía, khách mua rồi tới người đứng quầy.
static func order_dish_seen(actor: Player, key: String, real_id: String, pool: Array) -> String:
	if pool.size() <= 1 or not intercepts(actor, key):
		return real_id
	var choices: Array = []
	for id: Variant in pool:
		if String(id) != real_id:
			choices.append(id)
	if choices.is_empty():
		return real_id
	var rng := _rng(actor, key)
	return String(choices[rng.randi_range(0, choices.size() - 1)])


## Hai thiết bị nhiễm nối tiếp có thể cùng đổi một trường và lần thứ hai vô tình
## đưa nó về giá trị ban đầu. Chọn lại theo khóa chung để kết quả cuối của luồng
## vẫn chắc chắn khác dữ liệu gốc.
static func ensure_different_order_item(shown_id: String, original_id: String,
		pool: Array, key: String) -> String:
	if shown_id != original_id:
		return shown_id
	var choices: Array = []
	for id: Variant in pool:
		if String(id) != original_id:
			choices.append(id)
	if choices.is_empty():
		return shown_id
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("cos:chot:%d:%s:%d" % [Game.match_seed, key, Game.round_number])
	return String(choices[rng.randi_range(0, choices.size() - 1)])


## Toạ độ mà một mẩu tin nhắc tới, như người này nhìn thấy.
##
## Toạ độ giả vẫn được cuộn về một ô CÓ THẬT trên bản đồ: người bị nhiễm phải tới
## được chỗ mình đọc ra thì mới vỡ lẽ là nó không khớp với bài viết. Bản đồ thì
## không bao giờ bị đụng tới — bẻ bàn ô là di chuyển vỡ.
static func coord_seen(actor: Player, key: String, real: Vector2i) -> Vector2i:
	if Game.board == null or not intercepts(actor, key):
		return real
	var rng := _rng(actor, key)
	var shown := Game.board.wrapped(real + Vector2i(_step(rng), _step(rng)))
	if shown == real:
		shown = Game.board.wrapped(real + Vector2i(COORD_SKEW_MIN, 0))
	return shown


## Một bước đẩy trên một trục.
static func _step(rng: RandomNumberGenerator) -> int:
	if rng.randf() < COORD_HOLD_CHANCE:
		return 0
	var amount := rng.randi_range(COORD_SKEW_MIN, COORD_SKEW_MAX)
	return -amount if rng.randf() < 0.5 else amount


# --- Khoá của từng luồng tin ------------------------------------------------
#
# Gom về một chỗ vì cùng một khoá phải được dựng y hệt nhau ở hai nơi: chỗ giao
# diện vẽ ra, và chỗ Giai đoạn Thực thi dựng lại xem người ấy đã thấy gì. Lệch một
# ký tự là hai bên bốc ra hai con số khác nhau.

## Giá một món trên ứng dụng Ngon Go.
static func goods_key(goods_id: String) -> String:
	return "gia:%s" % goods_id


## Toạ độ một bài trên BUBBLE nhắc tới.
static func post_key(post_id: String) -> String:
	return "oo:%s" % post_id


## Tiền thưởng của một bức thư trong hộp thư.
static func reward_key(letter_id: String) -> String:
	return "thu:%s" % letter_id


## Khoá của MỘT Ô CHỮ trên một đơn hàng, tách riêng theo bốn chiều:
##
##   đơn nào    — mã đơn, để đơn này không ăn theo đơn khác;
##   phía nào   — thiết bị khách mua hay thiết bị người đứng quầy, hai thiết bị
##                khác nhau nên phải bốc độc lập, không thì dùng chung một khoá
##                sẽ khiến hai phía luôn thấy TRÙNG NHAU, mất hẳn cái mâu thuẫn
##                COS muốn tạo ra;
##   ô chữ nào  — tiền hay tên món, để bẻ tiền không kéo theo bẻ luôn tên món.
static func order_field_key(order_id: String, side: String, field: String) -> String:
	return "don:%s:%s:%s" % [order_id, side, field]


## Một đơn chỉ được COS đụng vào MỘT loại thông tin. Lựa chọn này dùng chung cho
## cả phía người mua và người đứng quầy, nên hai thiết bị nhiễm cũng không thể làm
## tên món lẫn số tiền cùng đổi trên một đơn.
static func order_mutation_field(order_id: String) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("cos:don:truong:%d:%s:%d" % [Game.match_seed, order_id, Game.round_number])
	return ORDER_FIELD_ITEM if rng.randi_range(0, 1) == 0 else ORDER_FIELD_PRICE


## Thẻ đơn có khác dữ liệu gốc hay không. Chỉ các đơn đã đi qua lớp dựng COS mới
## có trường `_cos_original_*`; hàm này dùng chung cho cả bốn cửa sổ làm việc và
## cho bước kiểm tra bài đăng ở GameState.
static func order_has_error(order: Dictionary) -> bool:
	if order.has("_cos_original_items"):
		if (order.get("items", []) as Array) != (order.get("_cos_original_items", []) as Array):
			return true
	elif order.has("_cos_original_item"):
		var shown: String = order.get("dish", order.get("drink", ""))
		if shown != String(order.get("_cos_original_item", shown)):
			return true
	if order.has("_cos_original_paid"):
		return int(order.get("paid", 0)) != int(order.get("_cos_original_paid", 0))
	return false


# --- Đường dẫn đáng ngờ -----------------------------------------------------

## Đường dẫn trong một bức thư có mang COS không.
##
## Bốc theo mã thư và hạt giống ván, KHÔNG theo người đọc: cùng một lá thư thì với
## ai nó cũng độc hoặc cũng sạch như nhau, nên hai người chơi so thư với nhau là
## ra. Đây là chỗ duy nhất trong lớp này không dính tới ai đang nhiễm — nó nói về
## bức thư, không nói về cái máy.
static func link_is_hostile(letter_id: String) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("cos:link:%d:%s" % [Game.match_seed, letter_id])
	return rng.randf() < 0.5


# --- Ghi lệnh bẻ vào Readout ------------------------------------------------

## Dựng lại toàn bộ lệnh bẻ màn hình cho người xem CỤC BỘ.
##
## `Readout` là cửa duy nhất mọi tên món và số tiền đi qua trước khi lên màn hình,
## và `_bends` của nó là static — tức là trạng thái của MỘT MÁY, không phải một
## tính chất của nhân vật. Đó đúng là chỗ COS sống: hai người cùng nhìn một đơn
## vẫn đọc ra hai con số khác nhau.
##
## Gọi ở đầu mỗi lượt (xem `MatchUI._on_round_started`). Dọn sạch trước rồi ghi
## lại, vì mỗi lượt là một lần truyền tin mới.
##
## Máy sạch thì hàm này chỉ dọn chứ không ghi gì — và đó chính là điều phải đúng.
##
## Đơn hàng của bốn quán KHÔNG đi qua đây: mức bẻ của chúng được nướng thẳng vào
## dữ liệu ngay lúc đơn dựng lên (`RestaurantEvent.dress_order()` và tương tự),
## vì mỗi hàng đợi chỉ có đúng MỘT người xem — người đứng quầy — nên không cần
## một lớp hiển thị riêng cho từng máy như Ngon Go, nơi ai cũng đọc chung một
## thực đơn.
static func rebend(viewer: Player) -> void:
	Readout.clear()
	if not infected(viewer):
		return
	_bend_goods(viewer)


## Giá từng món trên Ngon Go. Chỉ bẻ giá một đơn vị; mọi con số dẫn xuất — thành
## tiền một dòng giỏ, tổng giỏ, tiền đã trả — đều phải nhân lên từ đây, nếu không
## người mua cộng nhẩm là lộ ngay.
static func _bend_goods(viewer: Player) -> void:
	for item: Dictionary in PhoneData.listing():
		var id: String = item.get("id", "")
		var real := int(item.get("price", 0))
		var shown := price_seen(viewer, goods_key(id), real)
		if shown != real:
			Readout.bend(Readout.SCOPE_NGON_GO, id, Readout.FIELD_PRICE, shown)
