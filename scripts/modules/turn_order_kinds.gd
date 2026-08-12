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

const MISSION_ACCEPT := "accept"
const MISSION_CLAIM := "claim"
const MISSION_ABANDON := "abandon"
