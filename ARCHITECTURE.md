# Kiến trúc code

Mục tiêu của cấu trúc này là để một nhánh tính năng chủ yếu sửa file thuộc tính
năng đó, thay vì cùng chạm vào `game_state.gd` hoặc `match_ui.gd`.

## Các lớp chính

1. **Dữ liệu (`data/`)**
   Chứa nội dung và thông số cân bằng. Không đặt luật thực thi trong JSON.
2. **Mô hình miền (`scripts/*.gd`)**
   `Player`, `Board`, `Tile`, `Mission`, `WorldState` giữ trạng thái và bất biến
   của từng đối tượng.
3. **Module luật (`scripts/modules/`)**
   Là các lớp `RefCounted` thuần, không phụ thuộc autoload `Game`, không dựng UI
   và không tự phát signal. Mọi trạng thái cần dùng phải đi qua tham số.
4. **Feature (`*_event.gd`, `*_work.gd`, `phone_*.gd`)**
   Mỗi công trình hoặc ứng dụng sở hữu nội dung, luật và màn hình chuyên biệt.
5. **Facade/orchestrator**
   `game_state.gd` điều phối lượt và giữ API `Game.*`; `match_ui.gd` nối signal và
   điều phối màn hình. Hai file này không phải nơi đặt thêm luật tính năng.

## Module hiện có

| Module | Trách nhiệm |
| --- | --- |
| `TurnOrderKinds` | Mã giao thức của thao tác đi kèm lượt |
| `EconomyRules` | Lương, uy tín nghề và giá/giới hạn chuyến xe |
| `BubbleRules` | Kiểm tra, đăng, tán thành và phản đối bài BUBBLE |
| `BuildingActionRules` | Điều kiện mở và lý do khóa hành động công trình |
| `RoadRoutePolicy` | Hiệu ứng di chuyển, cắt lộ trình bởi hiểm họa |
| `RoadEventPresenter` | Chuyển effect/action biến cố thành nội dung UI |
| `MatchDraftQueries` | Đọc bản nháp đơn hàng, bài đăng, thư và nhiệm vụ |

`Game` và `RoadEventEngine` hiện giữ các hàm wrapper mỏng để code cũ không phải
đổi API cùng lúc. Wrapper chỉ được chuyển tiếp tham số; luật thật nằm trong module.

## Quy tắc khi thêm tính năng

- Thêm luật mới vào module của feature; chỉ thêm wrapper ở facade nếu API công
  khai thực sự cần thiết.
- Không thêm phép tính, chuỗi mã giao thức hoặc truy vấn bản nháp vào UI.
- Không đọc autoload `Game` từ `scripts/modules/`; truyền dữ liệu qua tham số.
- Một module không được dựng `Control`, đổi scene hay phát signal toàn cục.
- Nội dung cân bằng ở JSON; module diễn giải dữ liệu, không sao chép con số từ JSON.
- Mỗi thay đổi luật phải có test gọi trực tiếp module hoặc đi qua facade công khai.

## Cách chia nhánh để giảm xung đột

- Nhánh nội dung: chỉ sửa `data/` và tài nguyên tương ứng.
- Nhánh luật: sửa module feature và test của module đó.
- Nhánh UI: sửa `*_ui.gd`, `*_work.gd` hoặc scene của feature.
- Chỉ nhánh tích hợp mới nên sửa facade/orchestrator; nếu phải sửa, giữ thay đổi
  thành một wrapper/đăng ký ngắn và đặt implementation ở file riêng.
- Khi hợp nhất, ưu tiên thứ tự: dữ liệu → module luật → UI → wrapper tích hợp.

## Hướng tách tiếp

Hai file trung tâm vẫn lớn vì còn giữ orchestration lịch sử. Các lần phát triển
tiếp theo nên tách dần theo lát dọc, không di chuyển hàng loạt trong một commit:

1. Tách xử lý giao hàng/quầy ăn khỏi `game_state.gd` thành module commerce.
2. Tách controller BUBBLE/INBOX khỏi `match_ui.gd`; giữ UI chính chỉ nối signal.
3. Tạo controller riêng cho từng công trình để bỏ chuỗi dispatch dài trong UI.
4. Tách phần vẽ khỏi `board_view.gd`, giữ hit-test/path input ở controller bản đồ.

Mỗi bước phải giữ facade tương thích và chạy toàn bộ test trước khi xóa wrapper.
