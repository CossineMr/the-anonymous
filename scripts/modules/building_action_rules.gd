class_name BuildingActionRules
extends RefCounted

## Điều kiện mở hành động công trình. Module không biết GameState hay UI, nhờ đó
## nhánh thêm công trình có thể kiểm thử luật này mà không sửa file trung tâm.


static func is_open(action: Dictionary, actor: Player) -> bool:
	var allowed_jobs: Array = action.get("jobs", [])
	if not allowed_jobs.is_empty() and not allowed_jobs.has(actor.job):
		return false
	for flag: String in action.get("requires_flags", []):
		if not actor.has_flag(flag):
			return false
	for flag: String in action.get("forbids_flags", []):
		if actor.has_flag(flag):
			return false
	for status: String in action.get("requires_statuses", []):
		if status == Catalog.ANY_STATUS:
			if actor.statuses.is_empty():
				return false
		elif not actor.has_status(status):
			return false
	return true


static func blocking_reason(action: Dictionary, actor: Player, catalog: Catalog) -> String:
	var allowed_jobs: Array = action.get("jobs", [])
	if not allowed_jobs.is_empty() and not allowed_jobs.has(actor.job):
		var names: PackedStringArray = []
		for job_id: String in allowed_jobs:
			names.append(catalog.job_name(job_id))
		return "chỉ dành cho %s." % " hoặc ".join(names)
	for flag: String in action.get("requires_flags", []):
		if not actor.has_flag(flag):
			return "bạn chưa có thứ cần thiết để làm việc này."
	for flag: String in action.get("forbids_flags", []):
		if actor.has_flag(flag):
			return "cánh cửa này đã đóng lại với bạn."
	for status: String in action.get("requires_statuses", []):
		if status == Catalog.ANY_STATUS and actor.statuses.is_empty():
			return "bạn đang không mang trạng thái bất lợi nào."
		if status != Catalog.ANY_STATUS and not actor.has_status(status):
			return "bạn không ở trong trạng thái phù hợp."
	return "chưa đủ điều kiện."
