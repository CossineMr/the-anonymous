extends Node

## Đổi ngôn ngữ lúc chạy, không cần tệp dịch nhập qua trình biên tập.
##
## Chuỗi gốc trong cảnh và mã nguồn là tiếng Việt, bảng dưới đây chỉ chép sang
## tiếng Anh. Nhờ vậy locale "vi" không cần bản dịch nào: TranslationServer
## không tìm thấy gì thì trả lại đúng chuỗi gốc.
##
## Godot tự dịch lại `text`/`tooltip_text` của mọi Control khi locale đổi, nên
## phần lớn cảnh không phải sửa gì. Chỉ chuỗi ghép trong mã mới cần gọi tr(),
## và phải dựng lại khi `language_changed` bắn ra.

signal language_changed(locale: String)

const SETTINGS_PATH := "user://settings.cfg"
const GENERATED_EN_PATH := "res://data/translations_en.json"

## Thứ tự ở đây cũng là thứ tự hiện trong ô chọn ngôn ngữ.
const LOCALES: Array[String] = ["vi", "en"]

## Tên ngôn ngữ luôn viết bằng chính ngôn ngữ đó nên không nằm trong bảng dịch.
const LOCALE_NAMES := {
	"vi": "Tiếng Việt",
	"en": "English",
}

const EN := {
	# Menu chính
	"Vào ván": "Play",
	"Hướng dẫn": "How to play",
	"Cài đặt": "Settings",
	"Thoát": "Quit",
	"Tạo hoặc vào phòng": "Create or join a room",
	"Hướng dẫn chơi": "How to play",
	"Thoát game": "Quit the game",
	"Đóng": "Close",
	"Tính sau": "Decide later",
	"Quyết định sau": "Decide later",
	"Tạm đóng khung này; biến cố vẫn chờ bạn xử lý.":
		"Close this window for now. The incident will remain pending.",

	# Bảng vào ván
	"Tạo phòng rồi gửi mã cho người cùng chơi.":
		"Create a room, then send the code to the people playing with you.",
	"Tên của bạn": "Your name",
	"Nhập tên hiển thị": "Enter a display name",
	"Ai cũng vào ván khi chưa có việc làm, nghề nghiệp phải tự đi xin trong thành phố.":
		"Everyone starts the match unemployed; you have to go find work in the city yourself.",
	"Tạo phòng mới": "Create a new room",
	"Bạn làm chủ phòng. Mã phòng hiện ra ở bước sau, gửi mã đó cho người cùng chơi.":
		"You host the room. The code shows up on the next screen — send it to the others.",
	"Tạo phòng": "Create room",
	"Vào phòng có sẵn": "Join an existing room",
	"Nhập mã mà chủ phòng đã gửi cho bạn.": "Enter the code the host sent you.",
	"Mã phòng": "Room code",
	"Vào phòng": "Join room",
	"Người chơi %d": "Player %d",
	"Ẩn danh": "Anonymous",
	"Hãy nhập mã phòng.": "Enter a room code.",
	"Đang kết nối...": "Connecting...",

	# Bảng hướng dẫn
	"Luật chơi và những pha diễn ra trong một vòng.":
		"The rules, and what happens over a round.",
	"Mục tiêu": "Goal",
	"# TODO: viết lời văn luật chơi thật.": "# TODO: write the real rules copy.",
	"Pha lập kế hoạch": "Planning phase",
	"Mỗi vòng bạn có %d giây để chọn hành động. Hết giờ mà chưa chốt thì lượt được tính là bỏ qua.":
		"Each round you get %d seconds to choose an action. If the timer runs out before you confirm, the turn counts as a pass.",
	"Pha thực thi": "Resolution phase",
	"Hành động của mọi người diễn ra cùng lúc, nên thứ tự không quan trọng bằng việc đoán xem người khác định làm gì.":
		"Everyone acts at the same time, so turn order matters less than guessing what the others are about to do.",
	"Nghề nghiệp": "Jobs",
	"Ai cũng vào ván khi chưa có việc làm. Tự đi xin việc trong thành phố mới có lương mỗi lượt và mở khoá những hành động của riêng nghề đó.":
		"Everyone starts the match unemployed. Go find work in the city to earn a wage each round and unlock the actions only that job can do.",

	# Bảng cài đặt
	"Tuỳ chỉnh hiển thị, âm thanh và ngôn ngữ.": "Display, sound and language options.",
	"Toàn màn hình": "Fullscreen",
	"Âm lượng tổng": "Master volume",
	"Ngôn ngữ": "Language",

	# Sảnh chờ
	"PHÒNG CHỜ": "WAITING ROOM",
	"Gửi mã phòng cho người cùng chơi, chờ họ vào đủ rồi bấm Bắt đầu. Ai cũng vào ván khi chưa có việc làm.":
		"Send the room code to the others, wait for everyone to join, then press Start. Everyone starts the match unemployed.",
	"Đang ở trong phòng. Chờ chủ phòng bấm Bắt đầu.":
		"You're in the room. Waiting for the host to press Start.",
	"Sao chép": "Copy",
	"Người chơi": "Players",
	"Người chơi (%d/%d)": "Players (%d/%d)",
	"Rời phòng": "Leave",
	"Bắt đầu": "Start",
	"Chưa có ai vào phòng.": "Nobody else has joined yet.",
	"Đã sao chép mã phòng.": "Room code copied.",
	"  · chủ phòng": "  · host",
	"  · bạn": "  · you",

	# Điểm mạng, thanh đói và thanh khát
	"Mạng": "Life",
	"Mạng %d/%d — mỗi trái tim đáng %d điểm, mất hết là hết.":
		"Life %d/%d — each heart is worth %d points, and running out ends it.",
	"Đói": "Hunger",
	"Khát": "Thirst",
	"Bạn đã bị loại khỏi ván.": "You are out of the match.",
	"Ván đã kết thúc": "The match is over",
	"Đói %d/%d — không hạ xuống dưới mức khát hiện tại (%d) được.":
		"Hunger %d/%d — it cannot go below your current thirst (%d).",
	"Khát %d/%d — hạ mức khát thì thanh đói mới hạ theo được.":
		"Thirst %d/%d — lower this before hunger can come down with it.",

	# Tiền và uy tín
	"Tiền mặt: %d $ — nhà nước trợ cấp %d $ mỗi %d lượt.":
		"Cash: %d $ — the state pays a %d $ subsidy every %d rounds.",
	"Uy tín công dân: %d/%d — mức ảnh hưởng của bạn với xã hội.":
		"Citizen standing: %d/%d — how much sway you hold over society.",

	# Hàng công việc
	"Thất nghiệp": "Unemployed",
	"Uy tín nghề": "Job standing",

	# Tên nghề, lấy từ data/buildings.json nên chỉ có bản tiếng Việt trong dữ liệu
	"Người dân": "Citizen",
	"Nhà báo": "Journalist",
	"Nhân viên điện lực": "Power worker",
	"Nhân viên ngành nước": "Water worker",
	"Giáo viên": "Teacher",
	"Học sinh": "Student",
	"Nhân viên bán hàng": "Shop clerk",

	"%d $ mỗi lượt": "%d $ per round",
	"· cựu %s": "· former %s",
	"Bạn chưa có việc làm — nhà nước trợ cấp %d $ mỗi %d lượt.":
		"You have no job — the state pays a %d $ subsidy every %d rounds.",
	"Tới ô Trường học để tìm một công việc.": "Head to the School tile to look for work.",
	"Bạn từng là %s nhưng đã bị cho thôi việc, và không bao giờ quay lại nghề đó được nữa.":
		"You used to be a %s but were dismissed, and can never return to that profession.",
	"Bạn từng là %s và đã đi trọn nhiệm kỳ của mình. Nơi cũ vẫn mở cửa đón bạn ghé thăm, nhưng chặng đường ấy thì đã khép lại.":
		"You served your full term as a %s. The old place still welcomes a visit, but that chapter is closed.",
	"%s — mỗi lượt bạn nhận %d $ tiền lương.": "%s — you earn %d $ in wages each round.",
	"Đã có việc thì thôi nhận trợ cấp thất nghiệp %d $ mỗi %d lượt.":
		"Once you have a job, the %d $ unemployment subsidy every %d rounds stops.",
	"Uy tín nghề đang ở mức cảnh báo nên lương bị cắt từ %d $ xuống %d $.":
		"Your professional standing is at the warning mark, so your wage is cut from %d $ to %d $.",
	"Bạn đang ở bậc chủ chốt của nghề này.": "You hold the senior rank of this profession.",
	"Uy tín nghề nghiệp: %d/%d — cách bạn cư xử trong những tình huống ở nơi làm việc.":
		"Professional standing: %d/%d — how you handle the situations that come up at work.",
	"Cư xử đúng cộng 1 điểm, hơi đúng thì giữ nguyên, cư xử sai trừ 1 điểm.":
		"Handling it well adds 1 point, a passable call changes nothing, a poor one costs 1 point.",
	"Còn %d điểm: lương bị cắt xuống %d $ mỗi lượt.":
		"At %d point: your wage is cut to %d $ per round.",
	"Hết điểm: lượt sau bạn bị cho thôi việc, mất %d điểm uy tín công dân và vĩnh viễn không quay lại nghề này được nữa.":
		"At zero: you are dismissed next round, lose %d citizen standing, and can never return to this profession.",
	"Đủ %d điểm: nơi làm việc sẽ mời bạn ứng cử thăng chức.":
		"At %d points: your workplace will invite you to stand for promotion.",

	# Điện thoại
	"Mở điện thoại. Bấm Esc để gập lại.": "Open your phone. Press Esc to put it away.",
	"Quay lại màn hình chính": "Back to the home screen",
	"Về màn hình chính, đang ở đó rồi thì gập máy lại":
		"Back to the home screen, or put the phone away if you are already there",
	"Chập chờn": "Weak",
	"· đã xác minh": "· verified",
	"%d lượt thích": "%d likes",
	"Đăng bài sẽ mở khi phần gửi tin lên mạng xã hội được nối vào lượt chơi.":
		"Posting will open once sending messages to social media is wired into the turn loop.",
	"Ví của bạn: %d $. Đặt món sẽ mở khi hệ thống giao đồ ăn theo lượt được nối vào.":
		"Your wallet: %d $. Ordering will open once turn-based food delivery is wired in.",
	"Đói −%d": "Hunger −%d",
	"Khát −%d": "Thirst −%d",
	"Màn hình": "Display",

	# Ứng dụng gọi xe
	"Tài xế online · có mặt khắp thành phố": "Online drivers · all across the city",
	"Giá cước": "Fare",
	"%d $ mỗi ô": "%d $ per tile",
	"Ví của bạn": "Your wallet",
	"Ví này đủ cho một chuyến dài nhất %d ô.":
		"This wallet covers a ride of up to %d tiles.",
	"Ngồi xe thì không tốn sức: quãng đường đi bằng xe không cộng đói và khát.":
		"Riding costs no effort: tiles covered by car add no hunger or thirst.",
	"Lượt này bạn còn đang dở việc nên chưa gọi xe được.":
		"You are in the middle of something this turn, so you cannot book a ride yet.",
	"Bấm gọi xe rồi vẽ lộ trình và điểm đến ngay trên bàn ô.":
		"Book a ride, then draw the route and destination right on the board.",
	"Mỗi ô nối thêm là thêm tiền, và bạn không vẽ được quá số tiền đang có.":
		"Every tile you add costs more, and you cannot draw past the money you have.",
	"Gọi xe · vẽ lộ trình": "Book a ride · draw the route",
	"Không đủ tiền cho dù chỉ một ô.": "Not enough money for even one tile.",
	"Huỷ chuyến": "Cancel the ride",
	"Chuyến xe: %d ô · %d $": "Ride: %d tiles · %d $",
	"Gọi xe · %d $": "Book the ride · %d $",
	"Kéo chuột từ ô bạn đang đứng để vẽ lộ trình và điểm đến. Bạn tiêu được %d $.":
		"Drag from the tile you are standing on to draw the route and destination. You can spend %d $.",
	"Còn lại %d $, không đủ cho thêm một ô nào nữa.":
		"%d $ left, not enough for even one more tile.",
	"Còn lại %d $ sau chuyến này, đi thêm được %d ô nữa.":
		"%d $ left after this ride, enough for %d more tiles.",

	# Đặt hàng và túi đồ
	"Còn tiêu được: %d $": "Left to spend: %d $",
	"Hàng đặt xong sẽ vào túi đồ ở cuối lượt, mở túi ra mới dùng được.":
		"What you order lands in your bag at the end of the turn; open the bag to use it.",
	"Đặt món": "Order",
	"Túi đồ": "Bag",
	"Dùng": "Use",
	"Túi đang rỗng. Đặt đồ ăn thức uống trong điện thoại, hàng mua xong sẽ nằm ở đây.":
		"The bag is empty. Order food and drinks on your phone and they will show up here.",
	"Đồ trong túi dùng được bất cứ lúc nào trong lượt, và có tác dụng ngay khi dùng.":
		"Anything in the bag can be used at any point in the turn, and takes effect right away.",

	# Thu phóng chiếc máy
	"Thu nhỏ chiếc máy. Giữ Ctrl rồi lăn chuột cũng được.":
		"Shrink the phone. Ctrl + mouse wheel does the same.",
	"Phóng to chiếc máy. Giữ Ctrl rồi lăn chuột cũng được.":
		"Enlarge the phone. Ctrl + mouse wheel does the same.",

	# FLOW và việc đăng bài
	"Kéo để dời cả chiếc máy. Lăn chuột để thu phóng, bấm đúp để đưa máy về góc.":
		"Drag to move the whole phone. Scroll to resize it, double-click to send it back to its corner.",
	"Chưa ai đăng gì lên BUBBLE. Bấm chuột phải vào một ô trên bàn ô để kể về nơi đó, hoặc mở nhật ký hoạt động rồi đăng lại một chuyện mình đã trải qua.":
		"Nobody has posted to BUBBLE yet. Right-click a tile on the board to tell people about that place, or open your activity log and share something you went through.",
	"Đăng lên BUBBLE": "Post to BUBBLE",
	"Đăng": "Share",
	"Đăng công khai": "Post publicly",
	"Đăng ẩn danh": "Post anonymously",
	"Công khai · kèm vị trí": "Public · with location",
	"Ẩn danh · kèm vị trí": "Anonymous · with location",
	"Công khai hiện vị trí": "Public · shows location",
	"Ẩn danh hiện vị trí": "Anonymous · shows location",
	"Thôi": "Never mind",
	"Lượt này bạn còn %d bài (mỗi lượt tối đa %d).":
		"You have %d post(s) left this round (maximum %d per round).",
	"Bạn là nhà truyền thông: tin lên mạng dưới tên bạn và kèm chỗ đã ghi, không đăng ẩn danh được. Bài lên vào cuối lượt. ":
		"You are a journalist: posts are published under your name and include the recorded location; anonymous posting is unavailable. The post goes live at the end of the round. ",
	"Bài lên mạng vào cuối lượt, cả bàn đều đọc được. Đăng công khai thì kèm tên bạn, đăng ẩn danh thì không ai biết ai viết. ":
		"The post goes live at the end of the round for everyone to read. Public posts include your name; anonymous posts hide the author. ",

	# Tóm tắt hậu quả của biến cố trên đường
	"Đói %+d": "Hunger %+d",
	"Khát %+d": "Thirst %+d",
	"Đói %+d · Khát %+d; vượt 100 mất 1♥": "Hunger %+d · Thirst %+d; above 100 loses 1♥",
	"Tiền %+d $": "Money %+d $",
	"Uy tín %+d": "Reputation %+d",
	"Một trạng thái bất lợi ngẫu nhiên%s": "A random adverse status%s",
	" thuộc nhóm %s": " in the %s category",
	"Lùi thời điểm trừ mạng của trạng thái tai nạn +%d lượt":
		"Delay the accident status's health loss by %d round(s)",
	"Choáng, không thể di chuyển": "Stunned; cannot move",
	"Bàn cờ tối": "Darkened board",
	"Không tương tác được với công trình": "Cannot interact with buildings",
	"Bị chặn một số hướng đi": "Some directions are blocked",
	"Được đi thêm miễn phí": "Extra free movement",
	"Tiền thay đổi mỗi lượt": "Money changes each round",
	"%s: %d lượt": "%s: %d rounds",
	"Đăng 1 bài lên Bubble": "Post 1 message to BUBBLE",
	"Nhận một nhiệm vụ%s": "Receive a mission%s",
	": %s": ": %s",
	"Di chuyển tới %s": "Move to %s",
	"Di chuyển tới một vị trí khác": "Move to another location",
	"Nghề nghiệp: %s": "Profession: %s",
	"Mở tiến triển mới cho biến cố": "Unlock new event progress",
	"Không thay đổi chỉ số hay trạng thái.": "Does not change stats or status.",
	"%d%%: %s": "%d%%: %s",
	"Thưởng kỹ năng: %s": "Skill bonus: %s",
	"Sau đó bạn vẫn có thể chọn một hành động khác.":
		"You can then choose another action.",
	"[color=#e0a85c]Hậu quả ban đầu: %s[/color]":
		"[color=#e0a85c]Initial consequences: %s[/color]",

	# Nhật ký hoạt động
	"Nhật ký hoạt động": "Activity log",
	"Chưa có gì để xem lại. Nhật ký ghi lại lộ trình mỗi lượt và những gì bạn gặp ở một ô, sau khi bạn đã rời khỏi ô đó.":
		"Nothing to look back on yet. The log records each turn's route and what you met on a tile, once you have left that tile.",
	"...và %d dòng cũ hơn.": "...and %d older entries.",
	"· cùng người khác": "· with someone else",

	# Bảng nhiệm vụ
	"BẢNG NHIỆM VỤ": "MISSION BOARD",
	"NHIỆM VỤ": "MISSION",
	"Bảng nhiệm vụ: những việc bạn đang được giao.":
		"Mission board: the work you have been handed.",
	"Tất cả": "All",
	"Đang làm": "In progress",
	"Sắp hết hạn": "Running out",
	"Hoàn thành": "Done",
	"Thất bại": "Failed",
	"Lúc này bạn không mắc việc nào.": "You are not on the hook for anything right now.",
	"Không có việc nào sắp hết hạn.": "Nothing is about to run out of time.",
	"Chưa có việc nào hoàn thành.": "Nothing finished yet.",
	"Chưa có việc nào thất bại.": "Nothing has failed yet.",
	"Bảng còn trống. Việc sẽ tới từ hộp thư, từ nghề nghiệp và từ những gì xảy ra trong thành phố.":
		"The board is empty. Work will come from your inbox, from your job, "
		+ "and from whatever happens in the city.",
	"BẮT BUỘC": "REQUIRED",
	"· bắt buộc": "· required",
	"Thưởng:": "Reward:",
	"Chi tiết": "Details",
	"← Về bảng": "← Back to the board",
	"Điều kiện hoàn thành": "What finishes it",
	"Thời hạn": "Deadline",
	"Phần thưởng": "Reward",
	"Nếu thất bại": "If it fails",
	"Nhận nhiệm vụ": "Take the job",
	"Bỏ qua": "Pass",
	"Nhận thưởng": "Collect",
	"Nhận thưởng · %s": "Collect · %s",
	"Đã nhận, chờ hết lượt": "Taken, waiting for the turn to end",
	"Đã bỏ qua, chờ hết lượt": "Passed, waiting for the turn to end",
	"Đang chờ nhận thưởng cuối lượt": "Collecting at the end of the turn",

	# Bảng điều khiển của bàn đấu
	"Đã chơi": "Played",
	"Đang thực thi lượt...": "Running the turn...",
	"Vòng %d · đã chốt, chờ %d người (%ds)": "Round %d · locked in, waiting for %d (%ds)",
	"Vòng %d · đang tổng hợp lượt...": "Round %d · gathering the turn...",
	"Vòng %d · còn %d giây để quyết định": "Round %d · %d seconds left to decide",
	"Đã chốt: %s": "Locked in: %s",
	"lượt này": "this turn",
	"Bạn thấy tâm trí mình như làn sương che phủ...":
		"Your mind feels like it is under a blanket of fog...",
	"Bạn nhớ về nơi này": "You remember this place",
	"Công trình tại đây:": "Building here:",
	"Cùng ô với bạn:": "On your tile:",
	"Đang diễn ra tại đây:": "Happening here:",
	"Nhiệm vụ tại đây:": "Quests here:",
	"Đang mang:": "Carrying:",
	"Vùng chưa khám phá": "Unexplored ground",
	"Bạn chưa từng đặt chân tới ô này nên chưa biết ở đó có gì.":
		"You have never set foot on this tile, so you do not know what is there.",
	"Bấm vào một ô chưa khám phá để mở hoặc đóng bộ chọn cờ ghi nhớ.":
		"Click an unexplored tile to open or close its memory flag picker.",
	"Công trình": "Building",
	"Sự kiện không nguy hiểm": "Neutral event",
	"Sự kiện nguy hiểm": "Hazard event",
	"Cờ ghi nhớ: %s": "Memory flag: %s",
	"Gắn cờ ghi nhớ cho ô %s": "Place a memory flag on tile %s",
	"Chọn một loại cờ, hoặc bấm lại ô này để đóng.":
		"Choose a flag, or click this tile again to close.",
	"Gỡ cờ khỏi ô này": "Remove this tile's flag",
	"Bạn gặp tai nạn trong lúc di chuyển và bị dính một trạng thái bất lợi. Hãy chọn cách xử lý.":
		"You are injured in an accident while travelling and gain an adverse status. Choose how to respond.",
	"Tự xử lí": "Treat it yourself",
	"Tương đương với việc nhấn nút Cấp cứu trong điện thoại: xe cấp cứu sẽ đưa bạn tới Bệnh viện.":
		"This is the same as pressing Emergency on the phone: an ambulance will take you to the Hospital.",
	"Bạn đã gọi cấp cứu và chờ xe tới.": "You called emergency services and waited for the ambulance.",
	"Tăng thêm 1 lượt trì hoãn trước khi trạng thái bất lợi do tai nạn này kích hoạt trừ mạng.":
		"Adds one more round before the adverse status from this accident causes health loss.",
	"Bạn đã tự xử lí vết thương trước mắt; thời điểm trạng thái bất lợi trừ mạng được lùi thêm 1 lượt.":
		"You treated the immediate injury; the adverse status's health loss is delayed by one round.",
	"Đã xác nhận: %s": "Confirmed: %s",
	"Đã chọn: %s": "Selected: %s",
	"Có một biến cố trên đường đang chờ bạn xử lý.":
		"A road incident is waiting for your decision.",
	"Chốt lựa chọn đã xác nhận và kết thúc lượt.":
		"Lock in the confirmed choice and end the turn.",
	"Xác nhận lựa chọn này. Bạn vẫn cần bấm Kết thúc lượt sau đó.":
		"Confirm this choice. You will still need to press End turn afterwards.",
	"Mở lại cửa sổ biến cố để xem hoặc đổi lựa chọn.":
		"Reopen the incident window to review or change your choice.",
	"Lựa chọn Gọi cấp cứu phải đi kèm đúng lệnh Cấp cứu trong điện thoại.":
		"The Call emergency choice must include the phone's Emergency command.",
	"Bạn chặn được tên cướp. Uy tín công dân +10.":
		"You stopped the robber. Citizen reputation +10.",
	"Bấm vào một ô đã đi qua để xem lại ảnh và lời dẫn của nơi đó.":
		"Click a tile you have visited to see its picture and description again.",
	"Giữ chuột trái từ ô mình đang đứng rồi kéo lần lượt qua các ô để vẽ đường đi.":
		"Hold the left button on the tile you are standing on and drag across tiles to draw a route.",
	"Hoặc bấm đúp vào ô liền kề để nối thêm từng ô một.":
		"Or double-click an adjacent tile to add one tile at a time.",
	"Bấm đúp lại ô đã chọn để cắt bớt, bấm đúp ô mình đang đứng để bỏ hết.":
		"Double-click a chosen tile to cut the route back, or your own tile to clear it.",
	"Cài đặt ở đây dùng chung với bảng Cài đặt ngoài menu chính.":
		"These settings are shared with the Settings panel in the main menu.",
	"Rời ván và quay lại màn hình chính.": "Leave the match and go back to the main screen.",
	"Rời ván?": "Leave the match?",
	"Ván đang chơi sẽ kết thúc với bạn và không quay lại được. Mọi thứ bạn đã làm trong ván này sẽ mất.":
		"The match ends here for you, and there is no coming back. Everything you did in it will be lost.",
	"Rời ván": "Leave",
	"Ở lại": "Stay",

	# Trò chơi trong điện thoại
	"Điểm %d · Kỷ lục %d · Mạng %d": "Score %d · Best %d · Lives %d",
	"Dùng phím mũi tên hoặc W A S D để đi.": "Use the arrow keys or W A S D to move.",
	"Ăn hạt lớn ở bốn góc để đuổi ngược lại lũ ma.":
		"Eat a big pellet in a corner to turn the tables on the ghosts.",
	"Lũ ma đang sợ — đuổi đi!": "The ghosts are scared — chase them!",
	"Sạch bàn! Bạn thắng ván này.": "Board cleared! You win this one.",
	"Hết mạng rồi.": "Out of lives.",
	"Chơi lại": "Play again",

	# Lỗi mạng
	"Không mở được phòng (cổng %d có thể đang bận).":
		"Could not open the room (port %d may already be in use).",
	"Không tìm thấy địa chỉ mạng của máy này.": "Could not find this machine's network address.",
	"Mã phòng không hợp lệ.": "That room code is not valid.",
	"Không kết nối được tới %s.": "Could not connect to %s.",
	"Không tìm thấy phòng với mã này.": "No room found with that code.",
	"Bạn đã chốt lượt rồi, không đổi được nữa.":
		"You have already locked in this turn, it cannot be changed.",
}


## Ngôn ngữ đang dùng. Giữ riêng chứ không hỏi TranslationServer: nó chuẩn hoá
## mã locale theo cách của nó ("vi" có thể thành "vi_VN") nên so sánh không chắc.
var _locale := LOCALES[0]

## Chuỗi trong dữ liệu và kết quả gameplay thường đã được chèn số/tên trước khi
## tới UI. Giữ các mẫu có placeholder để vẫn dịch được những chuỗi đã format.
var _format_messages: Array[Dictionary] = []


func _ready() -> void:
	var english := Translation.new()
	english.locale = "en"
	var generated := _generated_english()
	for source: String in generated:
		english.add_message(source, generated[source])
	for source: String in EN:
		english.add_message(source, EN[source])
	_build_format_messages(generated)
	_build_format_messages(EN)
	# Mẫu có tiền tố rõ nhất phải thử trước; mẫu bắt đầu bằng %s có thể khớp gần
	# như mọi chuỗi và chỉ được dùng như phương án cuối.
	_format_messages.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if String(a["prefix"]).length() != String(b["prefix"]).length():
			return String(a["prefix"]).length() > String(b["prefix"]).length()
		return int(a["source_length"]) > int(b["source_length"])
	)
	TranslationServer.add_translation(english)

	# Phải ép locale ngay cả khi trùng mặc định: TranslationServer khởi động
	# theo ngôn ngữ của hệ điều hành, máy chạy tiếng Anh sẽ ra tiếng Anh dù cài
	# đặt đang để tiếng Việt.
	_locale = _saved_locale()
	TranslationServer.set_locale(_locale)


## Dịch một chuỗi được dựng bằng code hoặc lấy từ JSON. Với chuỗi đã chèn tham
## số (ví dụ "Vòng 3"), thử khớp lại mẫu "Vòng %d" rồi giữ nguyên tham số.
func text(source: String) -> String:
	if _locale != "en" or source.is_empty():
		return source
	var exact := TranslationServer.translate(source)
	if exact != source:
		return exact
	for message: Dictionary in _format_messages:
		var prefix: String = message["prefix"]
		if not prefix.is_empty() and not source.begins_with(prefix):
			continue
		var matched: RegExMatch = (message["regex"] as RegEx).search(source)
		if matched == null:
			continue
		var translated: String = message["translation"]
		for index in range(1, matched.get_group_count() + 1):
			var replacement := matched.get_string(index)
			# Giá trị điền vào %s thường cũng là nội dung game lấy từ dữ liệu, như
			# tên món, tên nhiệm vụ hoặc trạng thái. Dịch tiếp phần lồng này để câu
			# ngoài không giữ lại một mẩu tiếng Việt khi đang dùng tiếng Anh.
			if replacement != source:
				replacement = text(replacement)
			translated = _replace_first_placeholder(translated, replacement)
		return translated.replace("%%", "%")
	return source


## Dành cho vùng thông báo có thể ghép nhiều câu độc lập bằng xuống dòng. Trước
## hết vẫn thử cả khối để không làm vỡ các đoạn văn vốn có xuống dòng sẵn.
func text_block(source: String) -> String:
	var whole := text(source)
	if whole != source or not source.contains("\n"):
		return whole
	var translated := PackedStringArray()
	for line in source.split("\n"):
		translated.append(text(line))
	return "\n".join(translated)


func _generated_english() -> Dictionary:
	var raw := FileAccess.get_file_as_string(GENERATED_EN_PATH)
	if raw.is_empty():
		push_warning("Không đọc được bảng dịch bổ sung: %s" % GENERATED_EN_PATH)
		return {}
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Bảng dịch bổ sung không phải JSON object: %s" % GENERATED_EN_PATH)
		return {}
	return parsed


func _build_format_messages(messages: Dictionary) -> void:
	var placeholder := RegEx.new()
	placeholder.compile("%(?:\\+?\\d*(?:\\.\\d+)?[dfs])")
	for source: String in messages:
		var hits := placeholder.search_all(source)
		if hits.is_empty():
			continue
		var pattern := "^"
		var cursor := 0
		var prefix := ""
		for hit: RegExMatch in hits:
			var literal := source.substr(cursor, hit.get_start() - cursor)
			if cursor == 0:
				prefix = literal
			# Trong mẫu format, %% sinh ra một dấu % thật ở chuỗi đã hoàn chỉnh.
			pattern += _regex_escape(literal.replace("%%", "%"))
			pattern += "(.*?)" if hit.get_string().ends_with("s") else "([+-]?[0-9]+(?:\\.[0-9]+)?)"
			cursor = hit.get_end()
		pattern += _regex_escape(source.substr(cursor).replace("%%", "%")) + "$"
		var regex := RegEx.new()
		if regex.compile(pattern) == OK:
			_format_messages.append({
				"prefix": prefix,
				"regex": regex,
				"translation": String(messages[source]),
				"source_length": source.length(),
			})


func _regex_escape(value: String) -> String:
	var escaped := value
	for character in ["\\", ".", "+", "*", "?", "^", "$", "(", ")", "[", "]", "{", "}", "|"]:
		escaped = escaped.replace(character, "\\" + character)
	return escaped


func _replace_first_placeholder(template: String, value: String) -> String:
	var placeholder := RegEx.new()
	placeholder.compile("%(?:\\+?\\d*(?:\\.\\d+)?[dfs])")
	var hit := placeholder.search(template)
	if hit == null:
		return template
	return template.substr(0, hit.get_start()) + value + template.substr(hit.get_end())


## Tên ngôn ngữ để hiện trong ô chọn.
static func locale_name(locale: String) -> String:
	return LOCALE_NAMES.get(locale, locale)


func current_locale() -> String:
	return _locale


func set_locale(locale: String) -> void:
	if not locale in LOCALES:
		locale = LOCALES[0]
	if locale == _locale:
		return
	_locale = locale
	# Godot tự gửi NOTIFICATION_TRANSLATION_CHANGED cho cả cây cảnh ở đây; tín
	# hiệu bên dưới chỉ dành cho những chỗ tự ghép chuỗi trong mã.
	TranslationServer.set_locale(locale)
	_save_locale(locale)
	language_changed.emit(locale)


func _saved_locale() -> String:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return LOCALES[0]
	var locale: String = config.get_value("general", "locale", LOCALES[0])
	return locale if locale in LOCALES else LOCALES[0]


## Đọc lại tệp trước khi ghi: cài đặt hiển thị và âm thanh dùng chung tệp này,
## ghi đè thẳng sẽ xoá mất phần của nhau.
func _save_locale(locale: String) -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("general", "locale", locale)
	config.save(SETTINGS_PATH)
