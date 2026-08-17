class_name BubbleRules
extends RefCounted

## Toàn bộ luật của bảng tin BUBBLE. Module chỉ nhận trạng thái cần thiết qua đối
## số, không phụ thuộc autoload Game nên có thể sửa và kiểm thử độc lập.

const LIKE_WEIGHT := 5
const DISLIKE_WEIGHT := 5
const DISLIKE_WEIGHT_COMMUNICATOR := 15
const POST_TILE := "tile"
const POST_LOG := "log"
const POST_LIMIT := 2
const ANONYMOUS_NAME := "Người ẩn danh"
const FEED_LIMIT := 200

const ORDER_POST := TurnOrderKinds.POST
const ORDER_DISLIKE := TurnOrderKinds.DISLIKE
const ORDER_LIKE := TurnOrderKinds.LIKE
const LOG_POST := "post"


static func check_post(actor: Player, entry: Dictionary, board: Board) -> Dictionary:
	match entry.get("post", ""):
		POST_TILE:
			var at := Vector2i(int(entry.get("x", -1)), int(entry.get("y", -1)))
			if not board.in_bounds(at):
				return {"ok": false, "reason": "Ô này không nằm trong thành phố."}
			if not actor.has_discovered(at):
				return {"ok": false, "reason":
					"Bạn chưa từng thấy ô đó nên không kể được gì về nó."}
		POST_LOG:
			if String(entry.get("text", "")).strip_edges().is_empty():
				return {"ok": false, "reason": "Bài đăng không có nội dung."}
		_:
			return {"ok": false, "reason": "Kiểu bài đăng không hợp lệ."}
	return {"ok": true, "reason": ""}


static func find_post(feed: Array, post_id: String) -> Dictionary:
	for post: Dictionary in feed:
		if post.get("id", "") == post_id:
			return post
	return {}


static func dislike_weight(actor: Player) -> int:
	return DISLIKE_WEIGHT_COMMUNICATOR if NewsroomEvent.is_communicator(actor) \
		else DISLIKE_WEIGHT


static func has_voted(actor: Player, post: Dictionary) -> bool:
	return (post.get("dislikes", []) as Array).has(actor.id) \
		or (post.get("likes", []) as Array).has(actor.id)


static func may_vote(actor: Player, post: Dictionary) -> Dictionary:
	if post.is_empty():
		return {"ok": false, "reason": "Bài này không còn trên bảng tin."}
	if post.get("author_id", "") == actor.id or actor.authored.has(post.get("id", "")):
		return {"ok": false, "reason": "Bài của chính bạn thì bấm làm gì."}
	if has_voted(actor, post):
		return {"ok": false, "reason": "Bạn đã bấm cho bài này rồi."}
	var at: Variant = post.get("coord", null)
	if at is Vector2i:
		var seen := Cos.coord_seen(actor, Cos.post_key(post.get("id", "")), at)
		if not actor.has_discovered(seen):
			return {"ok": false,
				"reason": "Bạn chưa thấy ô %s nên chưa biết bài này đúng hay sai." % [seen]}
	return {"ok": true, "reason": ""}


static func apply_dislike(player_id: String, post_id: String, players: Dictionary,
		feed: Array, catalog: Catalog) -> Array:
	var actor: Player = players[player_id]
	var post := find_post(feed, post_id)
	if post.is_empty():
		return []
	(post["dislikes"] as Array).append(player_id)
	var professional := NewsroomEvent.is_communicator(actor)
	if professional:
		post["flagged_by_communicator"] = true

	var done: Array = [{
		"player": player_id,
		"kind": "bubble",
		"ok": true,
		"order": ORDER_DISLIKE,
		"text": "Bạn đã phản đối một bài trên BUBBLE.",
	}]
	var author_id: String = post.get("author_id", "")
	if author_id.is_empty() or not players.has(author_id):
		return done

	var author: Player = players[author_id]
	var weight := dislike_weight(actor)
	author.change_reputation(-weight)
	done.append({
		"player": author_id,
		"kind": "bubble",
		"ok": true,
		"text": "%s %s đã phản đối bài của bạn trên BUBBLE (−%d uy tín)." % [
			catalog.job_name(actor.job) if professional else "Người chơi",
			actor.display_name, weight],
	})
	return done


static func apply_like(player_id: String, post_id: String, players: Dictionary,
		feed: Array) -> Array:
	var actor: Player = players[player_id]
	var post := find_post(feed, post_id)
	if post.is_empty():
		return []
	if not post.has("likes"):
		post["likes"] = []
	(post["likes"] as Array).append(player_id)

	var done: Array = [{
		"player": player_id,
		"kind": "bubble",
		"ok": true,
		"order": ORDER_LIKE,
		"text": "Bạn đã tán thành một bài trên BUBBLE.",
	}]
	var author_id: String = post.get("author_id", "")
	if author_id.is_empty() or not players.has(author_id):
		return done

	var author: Player = players[author_id]
	author.change_reputation(LIKE_WEIGHT)
	done.append({
		"player": author_id,
		"kind": "bubble",
		"ok": true,
		"text": "Người chơi %s đã tán thành bài của bạn trên BUBBLE (+%d uy tín)." % [
			actor.display_name, LIKE_WEIGHT],
	})
	return done


static func publish(player_id: String, entry: Dictionary, _index: int, actor: Player,
		board: Board, world: WorldState, feed: Array, post_serial: int,
		posted_time: String) -> Dictionary:
	var anonymous: bool = entry.get("anon", false) \
		and not NewsroomEvent.is_communicator(actor)
	var post := {
		"id": "bot%d" % post_serial,
		"author": ANONYMOUS_NAME if anonymous else actor.display_name,
		"author_id": "" if anonymous else player_id,
		"anonymous": anonymous,
		"fake": false,
		"dislikes": [],
		"likes": [],
		"credibility": actor.reputation,
		"date": world.date_text(),
		"time": posted_time,
		"coord": null,
		"place": "",
		"text": "",
	}

	if entry.get("post", "") == POST_TILE:
		var at := Vector2i(int(entry.get("x", 0)), int(entry.get("y", 0)))
		var tile := board.tile_at(at)
		post["coord"] = at
		post["place"] = "" if tile.is_empty_place() else tile.display_name
		post["text"] = tile.description
	else:
		post["text"] = String(entry.get("text", ""))
		if entry.get("where", false):
			var at := Vector2i(int(entry.get("x", 0)), int(entry.get("y", 0)))
			if board.in_bounds(at):
				post["coord"] = at
				post["place"] = board.tile_at(at).display_name

	actor.authored[post["id"]] = true
	actor.mark_bubble_post_seen(post["id"])
	feed.push_front(post)
	if feed.size() > FEED_LIMIT:
		feed.resize(FEED_LIMIT)
	actor.remember({
		"date": post["date"],
		"time": post["time"],
		"coord": post["coord"],
		"kind": LOG_POST,
		"text": "Đăng lên BUBBLE %s: %s" % [
			"ẩn danh" if anonymous else "công khai", post["text"]],
	})
	return {
		"player": player_id,
		"kind": "phone",
		"ok": true,
		"order": ORDER_POST,
		"anon": anonymous,
		"text": "Bài của bạn đã lên BUBBLE.",
	}
