extends Node


func _ready() -> void:
	var original := I18n.current_locale()

	I18n.set_locale("en")
	assert(I18n.text("Ngôn ngữ") == "Language")
	assert(I18n.text("Tính sau") == "Decide later")
	assert(I18n.text("Tạm đóng khung này; biến cố vẫn chờ bạn xử lý.")
		== "Close this window for now. The incident will remain pending.")
	assert(I18n.text("Vòng 7 · còn 12 giây để quyết định")
		== "Round 7 · 12 seconds left to decide")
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
