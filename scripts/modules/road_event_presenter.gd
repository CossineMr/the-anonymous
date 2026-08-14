class_name RoadEventPresenter
extends RefCounted

## Chuyển effect/action thuần dữ liệu thành chữ cho UI. Nội dung biến cố có thể
## đổi độc lập với bộ máy xác suất và thực thi.


static func _tr(source: String) -> String:
	return TranslationServer.translate(source)


## Mọi thẻ road event đều có cùng lối tạm đóng, bất kể dữ liệu của từng case có
## bao nhiêu hành động. Đây là lựa chọn UI nên không ghi vào JSON hay gửi tới
## máy chủ như một hành động gameplay.
static func with_decide_later(page: Dictionary, pick_id: String) -> Dictionary:
	var shown := page.duplicate(true)
	var choices: Array = (shown.get("choices", []) as Array).duplicate(true)
	choices.append({
		"id": pick_id,
		"label": "Quyết định sau",
		"desc": "Tạm đóng khung này; biến cố vẫn chờ bạn xử lý.",
	})
	shown["choices"] = choices
	return shown


static func effect_summary(effects: Array) -> String:
	var parts: PackedStringArray = []
	for effect: Dictionary in effects:
		var amount := int(effect.get("amount", 0))
		match String(effect.get("type", "")):
			"modify_hunger": parts.append(_tr("Đói %+d") % amount)
			"modify_thirst": parts.append(_tr("Khát %+d") % amount)
			"modify_vitals_with_overflow": parts.append(
				_tr("Đói %+d · Khát %+d; vượt 100 mất 1♥") % [amount, amount])
			"modify_money": parts.append(_tr("Tiền %+d $") % amount)
			"modify_money_percent": parts.append(_tr("Tiền %+d%%") % int(effect.get("percent", 0)))
			"modify_reputation": parts.append(_tr("Uy tín %+d") % amount)
			"random_status":
				var category: String = effect.get("category", "")
				parts.append(_tr("Một trạng thái bất lợi ngẫu nhiên%s") % (
					_tr(" thuộc nhóm %s") % _tr(Statuses.category_name(category))
					if not category.is_empty() else ""))
			"delay_event_statuses":
				parts.append(_tr("Lùi thời điểm trừ mạng của trạng thái tai nạn +%d lượt")
					% maxi(amount, 1))
			"temporary_effect":
				var effect_name: String = effect.get("effect", "hiệu ứng")
				match effect_name:
					"stun": effect_name = "Choáng, không thể di chuyển"
					"board_darkness": effect_name = "Bàn cờ tối"
					"building_interaction_restriction":
						effect_name = "Không tương tác được với công trình"
					"movement_restriction": effect_name = "Bị chặn một số hướng đi"
					"free_movement": effect_name = "Được đi thêm miễn phí"
					"money_modifier": effect_name = "Tiền thay đổi mỗi lượt"
				parts.append(_tr("%s: %d lượt") % [_tr(effect_name),
					int(effect.get("duration", 1))])
			"bubble_post": parts.append(_tr("Đăng 1 bài lên Bubble"))
			"create_task":
				var task: Dictionary = effect.get("task", {})
				var title: String = task.get("title", "")
				parts.append(_tr("Nhận một nhiệm vụ%s") % (
					_tr(": %s") % _tr(title) if not title.is_empty() else ""))
			"teleport":
				var building_id: String = effect.get("building_id", "")
				parts.append(_tr("Di chuyển tới %s") % _tr(Catalog.shared().building_name(building_id))
					if not building_id.is_empty() else _tr("Di chuyển tới một vị trí khác"))
			"set_profession":
				parts.append(_tr("Nghề nghiệp: %s") % _tr(Catalog.shared().job_name(
					String(effect.get("value", Player.NO_JOB)))))
			"add_flag": parts.append(_tr("Mở tiến triển mới cho biến cố"))
	return " · ".join(parts)


static func action_preview(actor: Player, action: Dictionary,
		conditions_met: Callable) -> String:
	var lines: PackedStringArray = []
	var description: String = action.get("description", "")
	if not description.is_empty():
		lines.append(_tr(description))
	var calls_sos := bool(action.get("calls_sos", false))

	var outcomes: Array = action.get("outcomes", [])
	if outcomes.is_empty():
		var summary := effect_summary(action.get("effects", []))
		if not summary.is_empty():
			lines.append(summary)
		elif not calls_sos:
			lines.append(_tr("Không thay đổi chỉ số hay trạng thái."))
	else:
		var total := 0.0
		for outcome: Dictionary in outcomes:
			total += maxf(float(outcome.get("weight", 1.0)), 0.0)
		for outcome: Dictionary in outcomes:
			var chance := 0
			if total > 0.0:
				chance = int(roundf(maxf(float(outcome.get("weight", 1.0)), 0.0)
					/ total * 100.0))
			var summary := effect_summary(outcome.get("effects", []))
			lines.append(_tr("%d%%: %s") % [chance, summary if not summary.is_empty()
				else _tr("Không thay đổi chỉ số hay trạng thái.")])

	var bonus: Dictionary = action.get("profession_bonus", {})
	if not bonus.is_empty() and actor != null \
			and conditions_met.call(bonus.get("conditions", []), actor, null, [], 0):
		var bonus_summary := effect_summary(bonus.get("effects", []))
		if not bonus_summary.is_empty():
			lines.append(_tr("Thưởng kỹ năng: %s") % bonus_summary)

	if bool(action.get("continue_event", false)):
		lines.append(_tr("Sau đó bạn vẫn có thể chọn một hành động khác."))
	return "\n".join(lines)
