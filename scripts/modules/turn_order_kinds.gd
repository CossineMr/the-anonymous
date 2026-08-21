class_name TurnOrderKinds
extends RefCounted

## Giao thức của các thao tác đi kèm một lượt. Đặt mã ở một module trung lập để
## GameState, UI và từng feature không phải khai lại chuỗi giống nhau.

const BUY := "buy"
const POST := "post"
const MAIL := "mail"
const DISLIKE := "dislike"
const MISSION := "mission"
const LIKE := "like"
const SOS := "sos"
const LINK := "link"
const COS_INFECT := "cos_infect"
const COS_CLEANSE := "cos_cleanse"

## Bài phá hoại ở nhiệm vụ tuyển dụng COS vẫn là một bài BUBBLE, nhưng cần mã
## riêng trong payload POST để mọi máy cùng dựng bài và cùng chuyển tiến độ nhiệm
## vụ. Không dùng một `kind` mới để nó vẫn bị tính vào giới hạn bài đăng mỗi lượt.
const COS_SABOTAGE_POST := "cos_sabotage_post"

const MISSION_ACCEPT := "accept"
const MISSION_CLAIM := "claim"
const MISSION_ABANDON := "abandon"
## Hành động riêng của nhiệm vụ cuối quy trình tuyển dụng COS. Dùng chung cho
## FLOW và Bảng nhiệm vụ để hai nút cùng khóa trên một đơn lệnh của lượt.
const MISSION_LOYALTY := "cos_loyalty"
