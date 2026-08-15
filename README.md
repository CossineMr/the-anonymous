<div align="center">

<!-- ========================================================================= -->
<!-- [ẢNH BANNER TIÊU ĐỀ DỰ ÁN: THE ANONYMOUS]                                 -->
<!-- Lưu file ảnh bạn vừa gửi thành: art/title_banner.png                     -->
<!-- ========================================================================= -->
<img src="art/document/title_banner.png" alt="The Anonymous Title Banner" width="100%" />

# THE ANONYMOUS (KẺ ẨN DANH)
### *A Turn-based Social Deduction & Media Literacy Simulation Game*

**Dự án tham dự & Hồ sơ Đề xuất (Proposal Document) — UNESCO Youth Hackathon 2026**  
*Chủ đề: Nâng cao Năng lực Số, Kiểm chứng Thông tin & Xây dựng Lòng tin Cộng đồng trong Kỷ nguyên Thông tin số*

[![Engine](https://img.shields.io/badge/Engine-Godot_4.7+-478CBF?logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Language](https://img.shields.io/badge/Language-GDScript-355570?logo=godotengine&logoColor=white)](https://docs.godotengine.org/)
[![Architecture](https://img.shields.io/badge/Architecture-Clean_Data_Driven-success)](#7-tính-khả-thi--kiến-trúc-kỹ-thuật-feasibility--technical-architecture)
[![UNESCO Hackathon](https://img.shields.io/badge/UNESCO_Youth_Hackathon-2026_Proposal-blueviolet)](https://en.unesco.org/)
[![Platform](https://img.shields.io/badge/Platform-Windows_%7C_Linux_%7C_Web_Ready-informational)](#9-hướng-dẫn-cài-đặt--trải-nghiệm-installation--how-to-run)

</div>

---

## MỤC LỤC (TABLE OF CONTENTS)
1. [Thông tin Đội ngũ Dự án (Team Members)](#1-thông-tin-đội-ngũ-dự-án-team-members)
2. [Vấn đề Thực tiễn & Bối cảnh (Problem Statement)](#2-vấn-đề-thực-tiễn--bối-cảnh-problem-statement)
3. [Mục tiêu Dự án (Objectives)](#3-mục-tiêu-dự-án-objectives)
4. [Đối tượng Hướng đến (Target Audience)](#4-đối-tượng-hướng-đến-target-audience)
5. [Ý tưởng Thiết kế & Bản mẫu Game (Prototype & Game Concept)](#5-ý-tưởng-thiết-kế--bản-mẫu-game-prototype--game-concept)
   - [5.1. Bối cảnh & Cốt truyện](#51-bối-cảnh--cốt-truyện-narrative--worldbuilding)
   - [5.2. Vòng lặp Gameplay Cốt lõi](#52-vòng-lặp-gameplay-cốt-lõi-core-gameplay-loop)
   - [5.3. Hệ điều hành Điện thoại Ảo & Mạng Xã hội Bubble](#53-hệ-điều-hành-điện-thoại-ảo--mạng-xã-hội-bubble)
   - [5.4. Cơ chế Thao túng Thông tin của Thực thể "COS"](#54-cơ-chế-thao-túng-thông-tin-của-thực-thể-cos-the-manipulation-engine)
   - [5.5. Động lực Phe phái (Trắng – Xám – Đen) & Luật Thắng Thua](#55-động-lực-phe-phái-trắng--xám--đen--luật-thắng-thua)
   - [5.6. Uy tín Công dân & Rủi ro Tố cáo](#56-uy-tín-công-dân--rủi-ro-tố-cáo-civic-reputation--verification-dilemma)
6. [Tính Sáng tạo & Đột phá (Creativity & Innovation)](#6-tính-sáng-tạo--đột-phá-creativity--innovation)
7. [Tính Khả thi & Kiến trúc Kỹ thuật (Feasibility & Technical Architecture)](#7-tính-khả-thi--kiến-trúc-kỹ-thuật-feasibility--technical-architecture)
8. [Tính Bền vững & Lộ trình Phát triển (Sustainability & Future Roadmap)](#8-tính-bền-vững--lộ-trình-phát-triển-sustainability--future-roadmap)
9. [Hướng dẫn Cài đặt & Trải nghiệm (Installation & How to Run)](#9-hướng-dẫn-cài-đặt--trải-nghiệm-installation--how-to-run)
10. [Lời kết (Conclusion)](#10-lời-kết-conclusion)

---

## 1. THÔNG TIN ĐỘI NGŨ DỰ ÁN (TEAM MEMBERS)

| Họ và Tên | Vai trò chính | Nhiệm vụ đảm nhiệm | Liên hệ / Hồ sơ |
| :--- | :--- | :--- | :--- |
| **Trưởng nhóm / Core Dev** | Lead Game Designer & Systems Architect | Thiết kế hệ thống luật chơi, kiến trúc mô hình dữ liệu, cơ chế mạng xã hội Bubble & giải thuật lây nhiễm COS. | Team Lead |
| **Gameplay Engineer** | Engine & Logic Developer | Lập trình tương tác bàn cờ, minigame công trình, hệ thống sự kiện đường phố và cơ chế chuyển lượt trên Godot Engine. | Core Member |
| **UI/UX & Narrative Designer** | UI/UX & Creative Writer | Thiết kế giao diện smartphone (Phone UI), xây dựng lời thoại, hệ thống tin tức báo chí, kịch bản biến cố xã hội. | Core Member |
| **Research & Educational Lead** | Digital Literacy & Impact Analyst | Nghiên cứu tâm lý hành vi tin giả, đối sánh khung năng lực số của UNESCO và đánh giá tác động giáo dục của trò chơi. | Core Member |

---

## 2. VẤN ĐỀ THỰC TIỄN & BỐI CẢNH (PROBLEM STATEMENT)

Trong thời đại số hóa và bùng nổ thông tin hiện nay, con người đang phải đối mặt với một vấn nạn toàn cầu: **Ô nhiễm thông tin (Infodemic) và Thao túng tâm lý số**. 

* **Sự mong manh của niềm tin số**: Tin giả (fake news), tin sai lệch (disinformation) và các chiến dịch thao túng thông tin tinh vi không chỉ làm lệch lạc nhận thức của công chúng mà còn chia rẽ cộng đồng, xói mòn lòng tin xã hội và gây thiệt hại kinh tế - thể chất thực tế.
* **Hạn chế của các phương pháp giáo dục truyền thống**: Các bài giảng lý thuyết khô khan, những bài trắc nghiệm hay cẩm nang an toàn mạng thông thường thường **thiếu tính trải nghiệm thực tế**. Người dùng mạng—đặc biệt là thanh thiếu niên—thường có xu hướng tiếp nhận thông tin thụ động, hành động theo cảm tính, hoặc sẵn sàng thỏa hiệp với thông tin có lợi cho bản thân mà không kiểm chứng.
* **Lỗ hổng từ lòng tham và lợi ích cá nhân**: Trong thực tế, những kẻ xấu và các tổ chức ngầm luôn biết cách khai thác điểm yếu của con người (lòng tham tiền bạc, quyền lực, nỗi sợ hãi) để lôi kéo họ trở thành mắt xích phát tán tin giả và thực hiện hành vi phá hoại cộng đồng.

> **Câu hỏi cốt lõi**: *Làm thế nào để người trẻ không chỉ "biết" tin giả là xấu, mà thực sự "cảm nhận" được sự nguy hiểm của việc bị thao túng thông tin, từ đó tự hình thành phản xạ hoài nghi khoa học và chủ động xác minh đa nguồn trước mọi dữ liệu tiếp nhận?*

---

## 3. MỤC TIÊU DỰ ÁN (OBJECTIVES)

Dự án **The Anonymous** được xây dựng với các mục tiêu cụ thể hướng đến giải quyết trực tiếp thách thức trên:

1. **Giáo dục Thông qua Trải nghiệm (Experiential Learning)**: Đặt người chơi vào một môi trường xã hội giả lập phức tạp, nơi thông tin đúng - sai đan xen với lợi ích cá nhân, giúp họ tự mình trải nghiệm cảm giác bị đánh lừa và nhìn thấy hậu quả trực tiếp của việc tin tưởng mù quáng.
2. **Hình thành Phản xạ Kiểm chứng Đa nguồn (Cross-Verification Reflex)**: Buộc người chơi phải học cách so sánh thông tin giữa các nguồn: đối chiếu bài đăng trên mạng xã hội Bubble, kiểm tra thông tin thực tế tại hiện trường (bàn cờ đô thị), và thảo luận chéo với những người chơi khác trước khi ra quyết định.
3. **Giải mã Cơ chế Lôi kéo & Phá hoại Ngầm**: Giúp người học nhận diện cách thức các thế lực thao túng (trong game đại diện bởi thực thể ngầm **COS**) gieo rắc nghi ngờ, mua chuộc người dùng bằng đặc quyền tài chính và thúc đẩy họ thực hiện hành vi phá hoại xã hội.
4. **Phát triển Tinh thần Trách nhiệm Công dân Số (Digital Civic Responsibility)**: Khắc sâu ý thức về "Uy tín công dân" thông qua cơ chế thưởng - phạt nghiêm ngặt: việc tố cáo vô căn cứ, lan truyền tin đồn thất thiệt sẽ dẫn đến sự sụp đổ uy tín cá nhân.

```
<!-- ========================================================================= -->
<!-- [ẢNH CHỤP SCENE 2: TOÀN CẢNH BÀN CỜ ĐÔ THỊ (MATCH BOARD VIEW)]           -->
<!-- Vị trí chụp: res://scenes/match.tscn                                      -->
<!-- Mô tả: Khung cảnh bàn cờ đô thị đa giác/lưới ô, hiển thị các nhân vật    -->
<!-- người chơi đang đứng ở các vị trí khác nhau, các biểu tượng công trình   -->
<!-- (Bệnh viện, Tòa soạn, Trường học...) và hiệu ứng trạng thái (Cháy, Ngập)  -->
<!-- ========================================================================= -->
```
```markdown
*Placeholder: [Ảnh chụp Toàn cảnh Bàn cờ Đô thị & Sự kiện Di chuyển]*
```

---

## 4. ĐỐI TƯỢNG HƯỚNG ĐẾN (TARGET AUDIENCE)

* **Đối tượng Trọng tâm (Primary)**: Học sinh, sinh viên và thanh thiếu niên (14 – 25 tuổi) — nhóm đối tượng sử dụng mạng xã hội nhiều nhất, thường xuyên tiếp xúc với các luồng thông tin đa chiều và dễ bị tác động bởi các trào lưu số.
* **Tổ chức Giáo dục & Đào tạo (Secondary)**: Giáo viên, giảng viên môn Giáo dục Công dân / Kỹ năng số, các câu lạc bộ thanh niên của UNESCO, các tổ chức phi chính phủ (NGOs) cần một công cụ mô phỏng tương tác sinh động cho các buổi hội thảo về An toàn số & Năng lực truyền thông (Media & Information Literacy - MIL).
* **Cộng đồng Người chơi Game Chiến thuật / Ẩn vai (Tertiary)**: Game thủ yêu thích thể loại Board Game, Social Deduction (Ma Sói, Among Us) tìm kiếm trải nghiệm gameplay sâu sắc, kết hợp yếu tố kinh tế, sinh tồn đô thị và đấu trí tâm lý.

---

## 5. Ý TƯỞNG THIẾT KẾ & BẢN MẪU GAME (PROTOTYPE & GAME CONCEPT)

### 5.1. Bối cảnh & Cốt truyện (Narrative & Worldbuilding)
Trò chơi diễn ra tại một đô thị giả tưởng hiện đại. Mỗi người chơi khởi đầu là một công dân bình thường, vừa phải mưu sinh, duy trì chỉ số sinh tồn (Đói, Khát, Sức khỏe, Tiền bạc), vừa tương tác với đời sống xã hội thông qua chiếc điện thoại thông minh và mạng xã hội nội bộ **Bubble**.

Tuy nhiên, ẩn sâu trong lòng thành phố là sự hiện diện của **COS** — một tổ chức/thực thể công nghệ ngầm có khả năng ký sinh vào tài khoản và thiết bị cá nhân của người chơi nhằm bóp méo luồng thông tin họ nhìn thấy.

---

### 5.2. Vòng lặp Gameplay Cốt lõi (Core Gameplay Loop)

Một ván đấu tiêu chuẩn dành cho từ **4 người chơi trở lên**, vận hành theo cơ chế lượt (Turn-based):

```mermaid
graph TD
    A[Bắt đầu Lượt: Cập nhật Trạng thái & Sinh hoạt phí] --> B[Lập kế hoạch: Đi bộ hoặc Đặt xe Vivu]
    B --> C[Di chuyển trên Bàn cờ Đô thị]
    C --> D{Gặp Biến cố / Ô Đặc biệt?}
    D -- Có --> E[Xử lý Biến cố: Ngập, Cháy, Tai nạn, Cướp...]
    D -- Không --> F[Ghé thăm Công trình Đô thị]
    E --> G[Soạn thảo & Đăng tin cảnh báo lên Bubble]
    F --> H[Làm việc kiếm tiền / Chữa bệnh / Học tập / Nộp bài báo]
    G --> I[Sử dụng Điện thoại: Mua sắm, Chat, Quét COS, Tố cáo]
    H --> I
    I --> J[Kết thúc Lượt & Chuyển sang Người chơi tiếp theo]
```

```
<!-- ========================================================================= -->
<!-- [ẢNH CHỤP SCENE 3: GIAO DIỆN TƯƠNG TÁC TẠI CÔNG TRÌNH & MINIGAME LÀM VIỆC]-->
<!-- Vị trí chụp: res://scripts/newsroom_event.gd hoặc fastfood_work.gd        -->
<!-- Mô tả: Cửa sổ popup tương tác khi bước vào Tòa soạn Báo chí hoặc         -->
<!-- minigame pha chế tại Quán Cafe / Fast Food với các chỉ số công việc.     -->
<!-- ========================================================================= -->
```
```markdown
*Placeholder: [Ảnh chụp Tương tác Công trình & Minigame Nghề nghiệp]*
```

#### Hệ thống 9 Công trình Đô thị Đặc trưng:
1. **Tòa soạn Báo chí (Newsroom)**: Nơi nhà báo thẩm định nguồn tin, xuất bản tin tức chính thống, phản bác tin giả trên Bubble.
2. **Trường học (School)**: Nâng cao tri thức, rèn luyện kỹ năng tư duy phản biện và chuyên môn nghề nghiệp.
3. **Bệnh viện (Hospital)**: Nơi cấp cứu và điều trị các chấn thương, trạng thái bất lợi phát sinh do tai nạn hay sự cố.
4. **Nhà trọ (Rent House)**: Nơi nghỉ ngơi hồi phục thể lực, đóng tiền thuê phòng định kỳ để duy trì cuộc sống.
5. **Trung tâm Thể thao (Sports Center)**: Rèn luyện thể lực giúp gia tăng quãng đường di chuyển và độ bền bỉ.
6. **Chuỗi Dịch vụ F&B (Fast Food, Cafe, Quán ăn, Quán nước vỉa hè)**: Nơi người chơi làm việc kiếm sống hoặc mua thực phẩm để giải tỏa thanh đói/khát.

---

### 5.3. Hệ điều hành Điện thoại Ảo & Mạng Xã hội Bubble

Mỗi người chơi được trang bị một chiếc smartphone ảo tích hợp các ứng dụng tương tác đa chiều:

```
<!-- ========================================================================= -->
<!-- [ẢNH CHỤP SCENE 4: GIAO DIỆN ĐIỆN THOẠI THÔNG MINH & BUBBLE FEED]          -->
<!-- Vị trí chụp: res://scripts/phone_ui.gd & res://scripts/phone_social.gd    -->
<!-- Mô tả: Màn hình smartphone in-game mở ứng dụng mạng xã hội Bubble,       -->
<!-- hiển thị các bài post của người chơi khác, nút Tán thành / Phản bác,     -->
<!-- cảnh báo tin giả và chức năng quyên góp / hỗ trợ cộng đồng.               -->
<!-- ========================================================================= -->
```
```markdown
*Placeholder: [Ảnh chụp Giao diện Smartphone Ảo & Ứng dụng Bubble]*
```

* **Mạng xã hội BUBBLE**: Nơi người chơi chia sẻ biến cố, cảnh báo điểm ngập, kêu gọi quyên góp, hoặc phản đối những tin đăng sai sự thật.
* **Ứng dụng Gọi xe VIVU**: Giúp di chuyển nhanh chóng giữa các tọa độ trên bàn cờ nhưng có thể gặp rủi ro tắc đường hoặc bị COS can thiệp lộ trình.
* **Hộp thư Ẩn danh (Flow / Inbox)**: Kênh nhận thông báo hệ thống, lương bổng, và đặc biệt là những **thư mời chiêu mộ bí mật** từ tổ chức ngầm.
* **Ứng dụng ReportCOS**: Công cụ bảo mật cho phép người chơi quét kiểm tra thiết bị cá nhân xem có đang bị mã độc COS ký sinh hay không.

---

### 5.4. Cơ chế Thao túng Thông tin của Thực thể "COS" (The Manipulation Engine)

Khác với các tựa game ma sói thông thường chỉ dựa vào lời nói dối của người chơi, **The Anonymous mô phỏng cơ chế thao túng hệ thống thông tin thực tế**:

1. **Ký sinh & Làm lệch Dữ liệu Khách quan**: Khi một người chơi bị COS xâm nhập, màn hình của họ sẽ hiển thị sai lệch các dữ liệu định lượng quan trọng:
   - **Sai lệch Tọa độ**: Bệnh viện thực tế ở ô số `63`, nhưng người bị nhiễm lại nhìn thấy tọa độ `72` trên bài đăng Bubble, dẫn đến việc họ đi lạc hoặc báo tin sai cho cộng đồng.
   - **Sai lệch Giá cả Giao dịch**: Món hàng giá gốc `20$`, nhưng người bị nhiễm nhìn thấy `10$` và bị trừ tiền sai, gây ra tranh cãi và nghi kỵ về tính trung thực trong giao thương.
2. **Tính Xác suất Tinh vi**: COS không bóp méo 100% dữ liệu mà can thiệp theo xác suất ngẫu nhiên. Điều này tạo ra trạng thái **"Nghi ngờ chính bản thân"** — người chơi không thể biết chắc điều mình vừa thấy là sự thật hay là ảo giác do COS tạo ra.
3. **Chiêu mộ & Lôi kéo bằng Lợi ích Vật chất**:
   - COS âm thầm gửi thư mời qua Inbox với lời hứa hẹn chu cấp tài chính khổng lồ (**120$ – 150$/lượt**).
   - Đổi lại, người chơi bị tha hóa phải thực hiện các nhiệm vụ phá hoại ngầm: phóng hỏa, phá máy biến áp gây mất điện toàn thành phố, hoặc phát tán tin đồn độc hại.

```
<!-- ========================================================================= -->
<!-- [ẢNH CHỤP SCENE 5: THƯ MỜI CHIÊU MỘ ẨN DANH & NHIỆM VỤ PHÁ HOẠI]         -->
<!-- Vị trí chụp: res://scripts/inbox.gd & res://scripts/mission_board.gd      -->
<!-- Mô tả: Giao diện Hộp thư đến hiển thị bức thư bí mật từ tổ chức ngầm     -->
<!-- và bảng nhiệm vụ hắc ám giao việc cho thành viên phe Đen.                -->
<!-- ========================================================================= -->
```
```markdown
*Placeholder: [Ảnh chụp Thư mời Chiêu mộ & Nhiệm vụ Phá hoại của COS]*
```

---

### 5.5. Động lực Phe phái (Trắng – Xám – Đen) & Luật Thắng Thua

Trò chơi xây dựng một ma trận phe phái động đầy kịch tính:

| Trạng thái Phe | Bản chất Hành vi | Trạng thái Nhiễm & Quyền lợi | Điều kiện Chuyển trạng thái |
| :--- | :--- | :--- | :--- |
| ⚪ **Phe TRẮNG (White)** | Công dân lương thiện, xây dựng xã hội | Chưa bị nhiễm COS, nỗ lực làm việc và xác minh tin tức. | Bị COS lây nhiễm ngẫu nhiên hoặc nhận thư chiêu mộ. |
| 🔘 **Phe XÁM (Gray)** | Nạn nhân bị thao túng thông tin | Đã bị COS ký sinh vào máy nhưng **chưa hợp tác**. Nhìn thấy thông tin sai lệch mà không hay biết. | **Cách 1**: Dùng ReportCOS quét sạch -> Về Trắng.<br>**Cách 2**: Chấp nhận hợp tác -> Trở thành Đen ngay lập tức. |
| ⚫ **Phe ĐEN (Black)** | Đồng minh của thế lực phá hoại | Nhận trợ cấp 120$/lượt, sở hữu kênh chat bí mật giữa những người Đen, có quyền biểu quyết chọn người Trắng tiếp theo để lây nhiễm. | Đã ký cam kết hoặc hoàn thành chuỗi nhiệm vụ phá hoại. |

```
<!-- ========================================================================= -->
<!-- [ẢNH CHỤP SCENE 6: CỬA SỔ BIẾN CỐ TRÊN ĐƯỜNG & HÀNH ĐỘNG XỬ LÝ]          -->
<!-- Vị trí chụp: res://scripts/event_window.gd & road_events.json             -->
<!-- Mô tả: Popup khi người chơi gặp sự kiện Ngập lụt hoặc Tai nạn giao thông, -->
<!-- hiển thị các lựa chọn: Giúp người bị nạn, Tự xử lý, Đăng tin lên Bubble.  -->
<!-- ========================================================================= -->
```
```markdown
*Placeholder: [Ảnh chụp Sự kiện Biến cố Giao thông / Thảm họa Đô thị]*
```

#### Điều kiện Thắng cuộc (Win Conditions):
* 🏆 **Phe TRẮNG Chiến thắng khi**:
  1. Khám phá hoàn toàn bản đồ và phục hồi sự ổn định của hệ thống đô thị, **HOẶC**
  2. Dùng chứng cứ và quy trình điều tra để tố cáo, loại bỏ toàn bộ phe Đen và các cá nhân đang bị thao túng.
* 💀 **Phe ĐEN Chiến thắng khi**:
  1. Số lượng người phe Trắng bị suy giảm xuống **dưới 20%** tổng số người chơi (do bị tha hóa hoặc suy sụp kinh tế/sinh mạng).

---

### 5.6. Uy tín Công dân & Rủi ro Tố cáo (Civic Reputation & Verification Dilemma)

Để ngăn chặn tình trạng "săn phù thủy" hay tố cáo bừa bãi không căn cứ, trò chơi đưa ra cơ chế rủi ro Uy tín cực cao:

```
[Bắt đầu ván: Mỗi người chơi có 50 điểm Uy tín Công dân]
                      │
           Thực hiện Lệnh Tố Cáo
                      │
         ┌────────────┴────────────┐
         ▼                         ▼
   [TỐ CÁO ĐÚNG]             [TỐ CÁO SAI]
   - Phí tố cáo: -20         - Phí tố cáo: -20
   - Hoàn trả:   +20         - Phạt thêm:  -30
   ─────────────────         ─────────────────
   => Không mất uy tín       => Mất sạch 50 Uy tín
                             => Lập tức rơi vào khủng hoảng!
```

> **Bài học sâu sắc**: *Muốn vạch trần kẻ xấu hoặc nguồn tin độc hại, người chơi bắt buộc phải thu thập bằng chứng xác thực, đối chiếu lịch sử giao dịch và tọa độ thực tế. Tố cáo bằng cảm tính sẽ phải trả giá bằng toàn bộ danh dự và vị thế công dân của mình.*

---

## 6. TÍNH SÁNG TẠO & ĐỘT PHÁ (CREATIVITY & INNOVATION)

1. **Chuyển dịch từ "Học thụ động" sang "Trải nghiệm bị thao túng"**: Thay vì giáo điều về tác hại của tin giả, trò chơi biến tin giả thành một cơ chế vật lý trong game, buộc người chơi phải tự đặt câu hỏi: *"Điều mình đang nhìn thấy trên màn hình có thực sự đáng tin?"*.
2. **Mô phỏng Xung đột Lợi ích (Incentive vs. Ethics)**: Khắc họa chân thực lý do vì sao tin giả tồn tại — nó đem lại lợi ích kinh tế cho kẻ phát tán. Người chơi phải tự đấu tranh nội tâm giữa việc giữ gìn sự trung thực hay nhận tiền trợ cấp kếch xù của COS để phá hoại xã hội.
3. **Mạng Xã hội Tích hợp Đa tầng (Meta-Social Simulation)**: Mạng xã hội Bubble trong game không phải là tính năng trang trí mà gắn liền trực tiếp với nền kinh tế, công việc và sự an toàn của từng người chơi trên bàn cờ.

---

## 7. TÍNH KHẢ THI & KIẾN TRÚC KỸ THUẬT (FEASIBILITY & TECHNICAL ARCHITECTURE)

Dự án được xây dựng trên nền tảng công nghệ vững chắc, tuân thủ nghiêm ngặt các tiêu chuẩn kỹ nghệ phần mềm hiện đại:

```
the-anonymous/
├── data/                      # 1. Tầng Dữ liệu (JSON Content & Balance)
│   ├── buildings.json         # Danh mục công trình & hành động
│   ├── road_events.json       # Cơ sở dữ liệu biến cố & phân nhánh quyết định
│   └── translations_en.json   # Hệ thống đa ngôn ngữ (i18n)
├── scripts/
│   ├── modules/               # 2. Tầng Module Luật thuần (RefCounted Pure Logic)
│   │   ├── bubble_rules.gd    # Thuật toán đăng bài, phản bác tin giả
│   │   ├── commerce_system.gd # Quản lý đơn hàng & COS can thiệp giá
│   │   ├── shift_system.gd    # Chấm công & ca làm việc
│   │   └── life_rent_system.gd# Trừ tiền trọ, lây nhiễm COS & sinh tồn
│   ├── controllers/           # 3. Tầng Điều phối & Quản lý UI Sub-controllers
│   ├── game_state.gd          # 4. Facade Orchestrator trung tâm
│   └── match_ui.gd            # 5. Presentation Layer & Signal Connections
└── tests/                     # 6. Bộ Kiểm thử Tự động & Smoke Tests
```

* **Game Engine**: Godot Engine 4.7+ (Forward+ / Jolt Physics), tối ưu hóa hiệu năng vượt trội và dung lượng nhẹ.
* **Kiến trúc Tách biệt (Decoupled Modular Architecture)**: Các module nghiệp vụ (`scripts/modules/`) là các lớp logic thuần, không phụ thuộc UI, giúp dễ dàng viết Unit Test tự động và mở rộng tính năng mà không gây xung đột code.
* **Hệ thống Kiểm thử Mạnh mẽ**: Dự án tích hợp sẵn harness kiểm thử toàn diện (`_smoke.gd` và thư mục `tests/`) đảm bảo tính ổn định cao của toàn bộ luồng chơi.

---

## 8. TÍNH BỀN VỮNG & LỘ TRÌNH PHÁT TRIỂN (SUSTAINABILITY & FUTURE ROADMAP)

```mermaid
timeline
    title Lộ trình Phát triển Dự án The Anonymous
    2026 Q1 - Q2 : Hoàn thiện Prototype Core Loop : 9 Công trình Đô thị : Cơ chế Lây nhiễm COS & Mạng xã hội Bubble
    2026 Q3 (Hackathon) : Phát hành Bản Đề xuất UNESCO : Thử nghiệm diện hẹp tại các CLB Thanh niên : Bộ Scenario Tin giả Thực tế
    2026 Q4 : Triển khai Bản WebAssembly (HTML5) : Tích hợp Bảng Dashboard phân tích cho Giáo viên
    2027+ : Mở rộng Đa nền tảng (Mobile iOS/Android) : Khung Modding Scenario cộng đồng : Phổ biến đến các trường học toàn cầu
```

1. **Khả năng Nhân rộng Giáo dục (Educational Scalability)**: Thiết kế dựa trên dữ liệu JSON cho phép giáo viên, diễn giả dễ dàng tạo thêm các kịch bản tin giả mới sát với các sự kiện thời sự mà không cần sửa mã nguồn.
2. **Dashboard Phân tích cho Người hướng dẫn**: Trong tương lai, game sẽ cung cấp biểu đồ trực quan hóa hành vi: người chơi nào dễ bị tin giả đánh lừa nhất, tỷ lệ thỏa hiệp với cái xấu là bao nhiêu, từ đó giúp chuyên gia có căn cứ thảo luận sau buổi chơi.
3. **Mã nguồn Mở & Đóng góp Cộng đồng**: Dự án định hướng phát triển mã nguồn mở để các nhà phát triển trẻ trên toàn cầu có thể bản địa hóa ngôn ngữ và đóng góp nội dung giáo dục đặc thù cho từng quốc gia.

---

## 9. HƯỚNG DẪN CÀI ĐẶT & TRẢI NGHIỆM (INSTALLATION & HOW TO RUN)

### Yêu cầu Hệ thống
* **Godot Engine**: Phiên bản 4.3 trở lên (Khuyến nghị Godot 4.7+).
* **Hệ điều hành**: Windows 10/11, macOS, hoặc Linux.

### Các bước Khởi chạy Dự án
1. **Clone mã nguồn từ Repository**:
   ```bash
   git clone https://github.com/CossineMr/the-anonymous.git
   cd the-anonymous
   ```
2. **Mở dự án trên Godot Engine**:
   * Khởi động **Godot Engine**.
   * Chọn `Import` -> Trỏ đến thư mục chứa file `project.godot`.
   * Nhấn `Import & Edit`.
3. **Chạy Trò chơi**:
   * Nhấn phím `F5` (hoặc nút Play ở góc trên bên phải) để khởi động từ màn hình chính `res://scenes/menu.tscn`.
   * Để chạy thử nghiệm phòng chờ mạng thử nghiệm, mở scene `res://scenes/lobby.tscn` hoặc `res://scenes/_nettest.tscn`.

---

## 10. LỜI KẾT (CONCLUSION)

**The Anonymous** không chỉ đơn thuần là một trò chơi giải trí, mà là một **phòng thí nghiệm xã hội thu nhỏ** giúp thế hệ trẻ xây dựng "hệ miễn dịch số" trước các làn sóng thao túng thông tin tinh vi. Thông qua việc trực tiếp đối mặt với cạm bẫy của lòng tham, sự hoang mang trước những dữ liệu mâu thuẫn và trách nhiệm của từng lá phiếu tố cáo, người chơi sẽ bước ra thế giới thực với một lăng kính thận trọng hơn, sáng suốt hơn và đầy tinh thần trách nhiệm.

Dự án tự hào mang đến giải pháp công nghệ giáo dục sáng tạo, sẵn sàng đồng hành cùng **UNESCO Youth Hackathon 2026** trên hành trình xây dựng một không gian mạng an toàn, minh bạch và nhân văn cho tương lai.

---

*Bản quyền dự án thuộc về Đội ngũ Phát triển The Anonymous — 2026.*
