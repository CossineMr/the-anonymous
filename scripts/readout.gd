class_name Readout
extends RefCounted

## Cửa duy nhất mà TÊN MÓN và SỐ TIỀN đi qua trước khi hiện lên màn hình.
##
## Mọi chỗ trong ván vẽ ra một cái tên món ăn / đồ uống, hay một con số tiền, đều
## phải hỏi lớp này chứ không lấy thẳng từ dữ liệu. Bốn màn hình làm việc (Quán
## ăn, Fast Food, Quán nước, Quán Cà phê) và ứng dụng Ngon Go đều đi lối này.
##
## Vì sao phải gom về một chỗ: COS là cơ chế BẺ CONG NHỮNG GÌ NGƯỜI CHƠI ĐỌC ĐƯỢC
## chứ không đổi sự thật bên dưới. Rải chỗ hiển thị ra khắp nơi thì mỗi lần COS ra
## tay lại phải nhớ sửa đủ mười mấy chỗ, mà sót một chỗ là người chơi đối chiếu hai
## màn hình liền lộ ngay. Gom về một cửa thì COS chỉ cần ghi lệnh bẻ vào đây, còn
## chuyện "chỗ nào trên màn hình đổi theo" là tự đúng.
##
## LÚC NÀY LỚP NÀY LÀ MỘT ĐƯỜNG ỐNG THẲNG: chưa ai ghi lệnh bẻ nào, nên hỏi gì trả
## về nấy, y hệt như đọc thẳng dữ liệu. Cơ chế COS quyết định bẻ cái gì, lúc nào,
## bao nhiêu thì chưa dựng — đó là phần sẽ bàn sau.
##
## Một chỗ hiển thị được gọi tên bằng ba phần:
##
##   scope   — màn hình nào đang vẽ: SCOPE_RESTAURANT, SCOPE_NGON_GO…
##   subject — nó đang nói về cái gì: mã đơn hàng, hoặc mã món.
##   field   — nó là loại số nào: FIELD_NAME, FIELD_PRICE, FIELD_TOTAL, FIELD_PAID.
##
## Ba phần ấy đủ để chỉ đúng MỘT ô chữ trên màn hình. Nhờ vậy COS bẻ được đúng con
## số của đúng một đơn ở đúng một màn hình, chứ không phải bẻ cả bảng.

## Màn hình nào đang hỏi.
const SCOPE_RESTAURANT := "restaurant"
const SCOPE_FASTFOOD := "fastfood"
const SCOPE_TEA_STALL := "tea_stall"
const SCOPE_CAFE := "cafe"
const SCOPE_NGON_GO := "ngon_go"

## Loại ô chữ.
const FIELD_NAME := "name"      ## tên món ăn / đồ uống
const FIELD_PRICE := "price"    ## giá một đơn vị
const FIELD_TOTAL := "total"    ## thành tiền của cả đơn
const FIELD_PAID := "paid"      ## số tiền khách đã trả

## Đuôi của mọi con số tiền trong ván.
const MONEY_SUFFIX := "$"

## Những lệnh bẻ đang có hiệu lực: "scope|subject|field" -> thứ hiện ra thay.
##
## Rỗng suốt từ đầu ván tới giờ, vì chưa cơ chế nào ghi vào. Để static ở đây chứ
## không nhét vào `Player`: cái bị bẻ là MÀN HÌNH của một máy, không phải một tính
## chất của nhân vật — hai người chơi cùng nhìn một đơn vẫn có thể đọc ra hai con
## số khác nhau, và đó chính là chỗ COS sống.
static var _bends: Dictionary = {}


static func _key(scope: String, subject: String, field: String) -> String:
	return "%s|%s|%s" % [scope, subject, field]


# --- Đọc ra màn hình --------------------------------------------------------

## Tên món hiện trên màn hình. `truth` là tên thật lấy từ dữ liệu.
static func name_of(scope: String, subject: String, truth: String) -> String:
	var key := _key(scope, subject, FIELD_NAME)
	return String(_bends[key]) if _bends.has(key) else truth


## Con số tiền hiện trên màn hình, vẫn là số để bên gọi còn cộng trừ được.
static func amount(scope: String, subject: String, field: String, truth: int) -> int:
	var key := _key(scope, subject, field)
	return int(_bends[key]) if _bends.has(key) else truth


## Con số tiền đã kèm đuôi, dạng "35 $". Đây là dạng dùng ở hầu hết chỗ vẽ.
static func money(scope: String, subject: String, field: String, truth: int) -> String:
	return "%d %s" % [amount(scope, subject, field, truth), MONEY_SUFFIX]


## Số tiền không gắn với đơn nào — tổng giỏ hàng, số dư còn lại. Không bẻ được vì
## không có chỗ nào để chỉ tới, nhưng vẫn đi lối này để đuôi tiền chỉ viết một chỗ.
static func plain_money(value: int) -> String:
	return "%d %s" % [value, MONEY_SUFFIX]


# --- Ghi lệnh bẻ ------------------------------------------------------------
#
# Chưa ai gọi mấy hàm dưới đây. Chúng là chỗ cơ chế COS sẽ nối vào.

## Bắt một ô chữ hiện ra thứ khác với sự thật.
static func bend(scope: String, subject: String, field: String, shown: Variant) -> void:
	_bends[_key(scope, subject, field)] = shown


## Trả một ô chữ về đúng sự thật.
static func unbend(scope: String, subject: String, field: String) -> void:
	_bends.erase(_key(scope, subject, field))


## Ô chữ này có đang bị bẻ không. Dùng để soát, không dùng để vẽ.
static func is_bent(scope: String, subject: String, field: String) -> bool:
	return _bends.has(_key(scope, subject, field))


## Gỡ mọi lệnh bẻ, hoặc chỉ những lệnh của một màn hình. Ván mới phải gọi hàm này:
## `_bends` là static nên nó sống qua cả lần chơi.
static func clear(scope: String = "") -> void:
	if scope.is_empty():
		_bends.clear()
		return
	for key: String in _bends.keys():
		if key.begins_with("%s|" % scope):
			_bends.erase(key)
