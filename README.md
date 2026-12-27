# median_ip: Bộ lọc trung vị 5 mẫu trên FPGA

## Tổng quan đề tài

Đề tài thiết kế bộ lọc trung vị (median filter) cửa sổ trượt 5 mẫu bằng VHDL, đóng gói thành IP AXI4-Lite `median_ip`, tích hợp với soft-core MicroBlaze trên kit Arty A7-35T. Chương trình trên MicroBlaze đọc khoảng cách từ cảm biến siêu âm HY-SRF05, đưa vào `median_ip` để lọc nhiễu, rồi in kết quả ra UART.

## Các thư mục

- `tkhtn.srcs/`: mã nguồn của project Vivado `tkhtn`.
  - `sources_1/new/median_core.vhd`: lõi lọc trung vị.
  - `sources_1/bd/median_5_sample/`: block design (MicroBlaze, median_ip, AXI GPIO, AXI Timer, UARTLite, XADC Wizard, ...).
  - `constrs_1/new/pin.xdc`: gán chân cho cảm biến và XADC.
  - `sim_1/new/tb_median_core.vhd`: testbench kiểm tra lõi lọc.
  - `utils_1/`: file trung gian do Vivado sinh ra.
- `median_ip_1_0/`: IP tùy chỉnh `median_ip` đã đóng gói.
  - `hdl/median_ip_v1_0.vhd`: file top của IP.
  - `hdl/median_ip_v1_0_S00_AXI.vhd`: giao tiếp AXI4-Lite, có gắn `median_core`.
  - `drivers/`: driver cho Vitis.
  - `component.xml`, `xgui/`, `bd/`, `example_designs/`: file mô tả và file phụ do Vivado sinh khi đóng gói IP.
- `loc_5_mau_hcsr04/`: ứng dụng Vitis chạy trên MicroBlaze.
  - `src/helloworld.c`: chương trình chính (đọc cảm biến, ghi vào IP, đọc kết quả, in UART).
  - `src/platform*.c/.h`, `src/lscript.ld`: file hỗ trợ của Vitis.
  - `_ide/`: bitstream dùng để nạp board.
- `median_5_sample_wrapper.xsa`: file phần cứng xuất từ Vivado để tạo platform trong Vitis.

## median_ip hoạt động như thế nào

`median_ip` là một slave AXI4-Lite bọc quanh `median_core`. MicroBlaze truy cập nó như các thanh ghi:

| Offset | Thanh ghi | Chức năng |
|---|---|---|
| 0x00 | DATA_IN | Ghi mẫu mới (8 bit) |
| 0x04 | DATA_OUT | Đọc giá trị trung vị |
| 0x08 | STATUS | Bit 0 = 1 khi đã nhận đủ 5 mẫu |
| 0x0C | SAMPLE_COUNT | Số mẫu đã nhận |

Mỗi lần ghi vào `DATA_IN`, mẫu mới được đẩy vào cửa sổ 5 mẫu và mẫu cũ nhất bị đẩy ra (cửa sổ trượt). `median_core` sắp xếp 5 mẫu trong cửa sổ theo thứ tự tăng dần và lấy giá trị đứng giữa làm kết quả, nên mẫu nhiễu đột biến bị loại. Kết quả có ở `DATA_OUT` sau khoảng 2 chu kỳ clock.

## Ứng dụng với HY-SRF05

- MicroBlaze phát xung Trig (khoảng 15 µs) qua AXI GPIO, rồi đo độ rộng xung Echo bằng AXI Timer chạy 100 MHz.
- Khoảng cách tính bằng `thời gian Echo (µs) / 58` ra cm, giới hạn 0 đến 255 để vừa dữ liệu 8 bit. Nếu không có Echo thì trả về 255.
- Giá trị cm được ghi vào `DATA_IN` của `median_ip`, sau đó đọc `DATA_OUT` để lấy khoảng cách đã lọc.
- Terminal UART in 5 mẫu gần nhất cùng giá trị median. Nút BTN0 dùng để tạm dừng/tiếp tục in.
- Chân nối: Trig vào JA1, Echo vào JA2 (qua cầu chia áp hạ từ 5V xuống 3.3V), cảm biến cấp nguồn 5V0.

Video demo : https://drive.google.com/drive/folders/1zAjJ-S2uDyAhoyf1YlO5NhgFgDou68HE?usp=sharing
