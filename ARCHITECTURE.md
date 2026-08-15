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
| `BuildingActionDispatcher` | Điều phối thực thi và đóng gói kết quả hành động của 9 công trình |
| `CommerceSystem` | Quản lý menu, đơn hàng, giao hàng, settle đơn và COS can thiệp |
| `ShiftSystem` | Quản lý ca làm việc, chấm công, gia hạn và khép ca quá giờ |
| `LifeRentSystem` | Quản lý đói/khát, trừ tiền trọ, phát trợ cấp/lương và lây nhiễm COS |
| `RoadRoutePolicy` | Hiệu ứng di chuyển, cắt lộ trình bởi hiểm họa |
| `RoadEventPresenter` | Chuyển effect/action biến cố thành nội dung UI |
| `MatchDraftQueries` | Đọc bản nháp đơn hàng, bài đăng, thư và nhiệm vụ |
| `GameLoader` | Tải trước toàn bộ tài nguyên, sinh thế giới và đồng bộ tiến độ nạp game |

## Sub-Controllers & UI Helpers

| Controller / Helper | Trách nhiệm |
| --- | --- |
| `BuildingDialogController` | Điều phối hội thoại, lời dẫn và trang sự kiện của các công trình |
| `SocialDraftController` | Quản lý soạn thảo bài đăng, chia sẻ biên nhận/đơn hàng/nhiệm vụ lên Bubble |
| `RoadEventUIController` | Soạn thảo quyết định biến cố trên đường và đóng gói intent |
| `WorkTheme` | Bảng màu, font chữ và quy chuẩn giao diện dùng chung cho các minigame làm việc |

`Game` và `MatchUI` giữ vai trò Facade/Orchestrator tinh gọn: kết nối tín hiệu, điều phối vòng đời ván chơi và chuyển tiếp yêu cầu đến các module nghiệp vụ chuyên trách.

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
- Nhánh luật: sửa module feature (`scripts/modules/`) và test của module đó.
- Nhánh UI: sửa `*_ui.gd`, `scripts/controllers/`, `*_work.gd` hoặc scene của feature.
- Chỉ nhánh tích hợp mới nên sửa facade/orchestrator; nếu phải sửa, giữ thay đổi
  thành một wrapper/đăng ký ngắn và đặt implementation ở file riêng.
- Khi hợp nhất, ưu tiên thứ tự: dữ liệu → module luật → UI/Controllers → wrapper tích hợp.
