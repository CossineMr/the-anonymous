extends Node


func _ready() -> void:
	I18n.set_locale("vi")
	_test_cart_badge_empty()
	_test_cart_badge_with_items()
	_test_cart_badge_multi_items()
	_test_cart_badge_english_locale()

	print("ALL_CART_BADGE_TESTS_OK")
	get_tree().quit(0)


func _test_cart_badge_empty() -> void:
	var food := PhoneFood.new()
	add_child(food)
	food.cart = {}

	var tabs_row: HBoxContainer = food._tabs()
	assert(tabs_row.get_child_count() == 3, "Phải có đúng 3 tab trong PhoneFood")
	var cart_btn := tabs_row.get_child(1) as Button
	assert(cart_btn != null, "Nút tab thứ hai phải là nút giỏ hàng")
	assert(cart_btn.text == "Giỏ hàng", "Khi giỏ hàng trống, nút tab phải hiển thị 'Giỏ hàng'")
	var badge := cart_btn.find_child("CartCountBadge", true, false) as Label
	assert(badge == null, "Khi giỏ hàng trống, không được hiển thị badge đếm")

	tabs_row.free()
	food.free()


func _test_cart_badge_with_items() -> void:
	var food := PhoneFood.new()
	add_child(food)
	food.cart = {"bun_cha": 1}

	var tabs_row: HBoxContainer = food._tabs()
	var cart_btn := tabs_row.get_child(1) as Button
	assert(cart_btn.text == "", "Khi có badge, button.text phải để rỗng để tránh trùng lặp chữ")
	var badge := cart_btn.find_child("CartCountBadge", true, false) as Label
	assert(badge != null, "Khi có 1 món trong giỏ, phải có badge đếm số lượng")
	assert(badge.text == "1", "Badge phải hiển thị đúng số lượng 1")

	var style := badge.get_theme_stylebox("normal") as StyleBoxFlat
	assert(style != null and style.bg_color == Color("#e0574f"),
		"Badge giỏ hàng phải có nền đỏ #e0574f")

	tabs_row.free()
	food.free()


func _test_cart_badge_multi_items() -> void:
	var food := PhoneFood.new()
	add_child(food)
	food.cart = {"bun_cha": 2, "tra_da": 3}

	var tabs_row: HBoxContainer = food._tabs()
	var cart_btn := tabs_row.get_child(1) as Button
	var badge := cart_btn.find_child("CartCountBadge", true, false) as Label
	assert(badge != null, "Khi có nhiều món trong giỏ, phải có badge")
	assert(badge.text == "5", "Badge phải hiển thị tổng số lượng các món trong giỏ (2 + 3 = 5)")

	tabs_row.free()
	food.free()


func _test_cart_badge_english_locale() -> void:
	I18n.set_locale("en")
	var food := PhoneFood.new()
	add_child(food)
	food.cart = {"bun_cha": 1}

	var tabs_row: HBoxContainer = food._tabs()
	var cart_btn := tabs_row.get_child(1) as Button
	var hbox := cart_btn.get_child(0) as HBoxContainer
	assert(hbox != null, "Button phải chứa HBoxContainer")
	var title_lbl := hbox.get_child(0) as Label
	assert(title_lbl.text == "Shopping Cart", "Tiêu đề tiếng Anh phải là 'Shopping Cart'")
	var badge := cart_btn.find_child("CartCountBadge", true, false) as Label
	assert(badge != null and badge.text == "1", "Badge tiếng Anh vẫn phải hiển thị số lượng 1")

	tabs_row.free()
	food.free()
	I18n.set_locale("vi")
