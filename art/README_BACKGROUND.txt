NỀN VIDEO CỦA MÀN HÌNH CHÍNH
============================

Godot chỉ chạy được Ogg Theora (.ogv). Engine không kèm bộ giải mã H.264 nên
BACKGROUND.mp4 không nhập vào dự án được — thả vào art/ cũng không sinh ra tệp
.import nào. Tệp mp4 vẫn được giữ lại ở đây làm bản gốc để dựng lại khi cần.


VÌ SAO PHẢI NUNG ĐOẠN LÙI VÀO TỆP
---------------------------------

VideoStreamPlayer của Godot 4.7 không chạy ngược được. Đã đo trên chính máy này:

  * `speed_scale` CHẶN THẲNG số âm — đặt -1.0 thì engine báo lỗi
    "Condition p_speed_scale < 0.0 is true" rồi giữ nguyên 1.0.
  * Tua lùi bằng `stream_position` thì chạy được nhưng tốn ~67 ms một lần, vì
    Theora phải giải mã lại từ khung khoá gần nhất. Muốn lùi từng khung ở 24 hình
    một giây thì mỗi khung chỉ có 41,7 ms — chậm hơn mức cần tới hơn một lần rưỡi,
    và đó là lúc máy chưa phải vẽ gì khác.

Nên cách duy nhất chạy được là NUNG SẴN đoạn lùi vào chính tệp video: nối đoạn
xuôi với đoạn ngược thành một đoạn đối xứng rồi cho lặp. Lặp một đoạn như thế thì
không có mối nối nào lộ ra, người xem không biết đâu là đầu đâu là cuối.


HAI KHUNG HÌNH PHẢI BỎ ĐI
-------------------------

Chỗ này dễ làm sai. Nối thẳng đoạn xuôi với đoạn ngược thì hình BỊ KHỰNG hai lần
mỗi vòng, vì có hai khung bị lặp:

  * chỗ quay đầu — khung cuối của đoạn xuôi lại là khung đầu của đoạn ngược;
  * chỗ nối vòng — khung cuối của đoạn ngược lại là khung đầu của lượt lặp sau.

Một khung đứng yên giữa dòng chuyển động là nhìn ra được ngay. Vì vậy đoạn ngược
phải BỎ CẢ KHUNG ĐẦU LẪN KHUNG CUỐI của nó.

Clip gốc có N khung thì đoạn hoàn chỉnh có 2N-2 khung:

  xuôi   : khung 0 .. N-1        (N khung)
  ngược  : khung N-2 .. 1        (N-2 khung)

BACKGROUND.mp4 hiện có 240 khung ở 24 hình/giây, nên đoạn đối xứng là 478 khung,
tức 19,92 giây.


CÂU LỆNH DỰNG (cần ffmpeg có libtheora chạy được)
-------------------------------------------------

Làm ba bước chứ đừng gộp một dòng: bộ lọc `reverse` phải ôm cả clip trong bộ nhớ,
gộp chung với `split` thì ffmpeg hay đổ. Chạy trong thư mục art/.

  1. Giải mã bản gốc ra dạng không mất dữ liệu:

     ffmpeg -y -i BACKGROUND.mp4 -c:v ffv1 -an fwd.mkv

  2. Đảo ngược rồi bỏ khung đầu và khung cuối (sửa 239 thành N-1 nếu clip khác):

     ffmpeg -y -i fwd.mkv -vf "reverse,trim=start_frame=1:end_frame=239,setpts=PTS-STARTPTS" -c:v ffv1 -an rev.mkv

  3. Nối hai đoạn rồi mã hoá Theora:

     (echo file 'fwd.mkv' & echo file 'rev.mkv') > list.txt
     ffmpeg -y -f concat -safe 0 -i list.txt -c:v libtheora -q:v 8 -r 24 -an BACKGROUND.ogv

  Xong thì xoá fwd.mkv, rev.mkv và list.txt — chúng nặng hàng chục MB.

-q:v 8 là mức nén vừa phải. Tệp nặng quá thì hạ xuống 6; nét chưa đủ thì lên 10.


KIỂM TRA LẠI
------------

Đếm khung là soát được ngay, phải ra đúng 2N-2:

  ffprobe -v error -select_streams v:0 -count_frames -show_entries stream=nb_read_frames -of csv=p=0 BACKGROUND.ogv

Đừng soát hai mối nối bằng cách so khung trên chính tệp .ogv: clip này chuyển
động chậm tới mức hai khung liền nhau còn giống nhau hơn cả sai lệch do nén, nên
đo PSNR trên bản Theora không phân biệt được gì. Muốn chắc thì so ở bước 2, lúc
dữ liệu còn nguyên vẹn — hai cặp này phải TRÙNG KHỚP TỪNG BYTE:

  rev.mkv khung 0      ==  fwd.mkv khung N-2   (chỗ quay đầu)
  rev.mkv khung cuối   ==  fwd.mkv khung 1     (chỗ nối vòng)

TỆP ĐANG NẰM Ở ĐÂY đã nung đoạn lùi rồi: 478 khung, 19,917 giây, hai mối nối đã
được soát từng byte đúng theo hai dòng trên.


LƯU Ý VỀ FFMPEG TRÊN MÁY NÀY
----------------------------

Bản ffmpeg đi kèm Krita (D:\Krita (x64)\bin\ffmpeg.exe) có libtheora HỎNG: mã hoá
Theora kiểu gì cũng đổ (segmentation fault), kể cả một khung. Các bước 1 và 2 thì
nó chạy tốt. Muốn làm bước 3 phải có một bản ffmpeg khác.

Xong là màn hình chính tự nhận: scripts/menu_background.gd đi tìm
res://art/BACKGROUND.ogv, thấy thì chạy và ẩn main_menu.png đi, không thấy thì
giữ nguyên tấm ảnh cũ.
