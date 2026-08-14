extends Node


func _ready() -> void:
	var original := I18n.current_locale()

	I18n.set_locale("en")
	assert(I18n.text("Ngôn ngữ") == "Language")
	assert(I18n.text("Tính sau") == "Decide later")
	assert(I18n.text("Quyết định sau") == "Decide later")
	assert(I18n.text("Tạm đóng khung này; biến cố vẫn chờ bạn xử lý.")
		== "Close this window for now. The incident will remain pending.")
	assert(I18n.text("Kết thúc lượt") == "End turn")
	assert(I18n.text("Đang chờ kết quả · trả vào lượt 4")
		== "Awaiting result · arrives in round 4")
	assert(I18n.text("Minh — đang còn suy nghĩ.") == "Minh — still thinking.")
	assert(I18n.text("Việc \"Ca trực\" — Nghề nghiệp · Đang làm.")
		== "Mission \"Ca trực\" — Jobs · In progress.")
	assert(I18n.text("Vòng 7 · còn 12 giây để quyết định")
		== "Round 7 · 12 seconds left to decide")
	assert(I18n.text("Phí tự kiểm tra: 140 $") == "Self-scan fee: 140 $")
	assert(I18n.text("Cờ ghi nhớ: Sự kiện nguy hiểm") == "Memory flag: Hazard event")
	assert(I18n.text("Gắn cờ ghi nhớ cho ô (B, 4)")
		== "Place a memory flag on tile (B, 4)")
	assert(I18n.text("Tương đương với việc nhấn nút Cấp cứu trong điện thoại: xe cấp cứu sẽ đưa bạn tới Bệnh viện.")
		== "This is the same as pressing Emergency on the phone: an ambulance will take you to the Hospital.")
	assert(I18n.text("Đã xác nhận: Tự xử lí") == "Confirmed: Treat it yourself")
	assert(I18n.text("Bạn chặn được tên cướp. Uy tín công dân +10.")
		== "You stopped the robber. Citizen reputation +10.")
	assert(I18n.text("Chỉ đơn giao sai món và chưa chia sẻ mới có thể đăng lên BUBBLE.")
		== "Only an unshared order containing the wrong item can be posted to BUBBLE.")
	assert(I18n.text("Nhiệm vụ này đã được chia sẻ lên BUBBLE.")
		== "This mission has already been shared on BUBBLE.")
	assert(I18n.text("Nhiệm vụ này đã được xếp chia sẻ trong lượt.")
		== "This mission is already queued to be shared this turn.")
	assert(I18n.text("Cuối lượt bài sẽ lên BUBBLE công khai dưới tên bạn; khách hàng vẫn ẩn danh.")
		== "At the end of the round, the post will go live publicly under your name; the customer remains anonymous.")
	# Chuỗi lấy từ dữ liệu, không nằm trong bảng dịch UI viết tay.
	assert(I18n.text("Trà đá") == "Iced tea")
	assert(I18n.text("Trạm xe buýt") == "Bus station")
	assert(I18n.text("Trạm dừng chân bình yên nơi miền quê yên ả, dưới bóng cây xanh và mái che cũ kỹ, vài người lặng lẽ đợi chuyến xe buýt đang chầm chậm tiến vào.")
		== "A peaceful stop in the quiet countryside, under the shade of green trees and old roofs, a few people quietly waited for the bus that was slowly approaching.")
	assert(I18n.text_block("Trà đá\nNgôn ngữ") == "Iced tea\nLanguage")
	assert(RoadEventPresenter.effect_summary([
		{"type": "modify_hunger", "amount": 1},
		{"type": "modify_thirst", "amount": 1},
	]) == "Hunger +1 · Thirst +1")

	I18n.set_locale("vi")
	assert(I18n.text("Trà đá") == "Trà đá")
	assert(I18n.text("Vòng 7 · còn 12 giây để quyết định")
		== "Vòng 7 · còn 12 giây để quyết định")

	I18n.set_locale(original)
	print("I18N_TESTS_OK")
