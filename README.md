# SPI Master / Slave (SystemVerilog)

Bộ SPI gồm 1 master và 4 slave, có FIFO ở hai phía, hỗ trợ đủ 4 mode và độ dài word từ 1 đến 64 bit.

## 1. Tính năng

- 4 mode SPI (CPOL, CPHA), truyền MSB hoặc LSB trước.
- Độ dài word 1–64 bit, cấu hình lúc chạy.
- Master điều khiển 4 đường `ss_n` (one-hot, tích cực mức thấp).
- Giữ `ss_n` thấp qua nhiều word (`cont`) để ghép thành một giao dịch dài.
- Chỉnh được tốc độ `sclk` và các khoảng setup, hold, turn của `ss_n`.
- TX FIFO và RX FIFO sâu 4 ở cả master lẫn slave.
- Slave báo tràn RX, thiếu dữ liệu TX và lỗi khung.
- Toàn bộ thiết kế chạy trên một clock `i_clk`, `sclk` không được dùng làm clock.

## 2. Kiến trúc

```
spi
├── spi_master_top
│   ├── fifo (TX: {cont, sel, data})
│   ├── fifo (RX)
│   └── spi_master
│       ├── master_fsm   FSM điều khiển, chốt cấu hình
│       ├── c_counter    bộ đếm thời gian 16 bit
│       ├── sclk_gen     tạo sclk (ra từ flip-flop, không glitch)
│       ├── tx_reg       thanh ghi dịch phát
│       └── rx_reg       thanh ghi dịch nhận + đồng bộ 2 FF
└── spi_slave_top  (x4)
    ├── fifo (TX)
    ├── fifo (RX)
    └── spi_slave
        ├── slave_fsm    đồng bộ sclk/ss_n, dò cạnh
        ├── tx_reg
        └── rx_reg
```

Trong `spi`, đường MISO của các slave được gộp bằng mux AND-OR theo `o_miso_oe` (không dùng tri-state).

## 3. Giao diện module `spi`

### 3.1 Hệ thống và cấu hình chung

| Cổng | Rộng | Hướng | Mô tả |
|---|---|---|---|
| `i_clk` | 1 | in | Clock hệ thống |
| `i_rst` | 1 | in | Reset bất đồng bộ, tích cực mức cao |
| `i_cpol` | 1 | in | Mức nghỉ của `sclk` |
| `i_cpha` | 1 | in | 0: lấy mẫu ở cạnh đầu, 1: ở cạnh sau |
| `i_lsb_first` | 1 | in | 1: truyền bit thấp trước |
| `i_nbits` | 6 | in | **Số bit − 1** (0 → 1 bit, 63 → 64 bit) |

### 3.2 Cấu hình master

| Cổng | Rộng | Mô tả |
|---|---|---|
| `i_dvsr` | 16 | Nửa chu kỳ `sclk` = `i_dvsr + 1` chu kỳ clock. **Phải ≥ 5** |
| `i_ss_setup` | 16 | Khoảng chờ sau khi `ss_n` xuống |
| `i_ss_hold` | 16 | Khoảng giữ `ss_n` sau bit cuối |
| `i_ss_turn` | 16 | Khoảng nghỉ sau khi `ss_n` lên |

`f_sclk = f_clk / (2 × (i_dvsr + 1))`. Ví dụ `f_clk` = 100 MHz và `i_dvsr = 5` cho `f_sclk` ≈ 8,33 MHz (nhanh nhất).

| Khoảng thời gian (chu kỳ clock) | CPHA = 0 | CPHA = 1 |
|---|---|---|
| `ss_n` xuống → cạnh `sclk` đầu | `ss_setup + 1 + dvsr + 1` | `ss_setup + 1` |
| Cạnh `sclk` cuối → `ss_n` lên | `ss_hold + 1` | `dvsr + 1 + ss_hold + 1` |

### 3.3 Host phía master

| Cổng | Rộng | Hướng | Mô tả |
|---|---|---|---|
| `i_m_wr` | 1 | in | Ghi một entry vào TX FIFO (bỏ qua nếu đầy) |
| `i_m_wr_data` | 64 | in | Dữ liệu gửi, căn phải |
| `i_m_wr_sel` | 2 | in | Chọn slave 0–3 |
| `i_m_wr_cont` | 1 | in | 1: giữ `ss_n` thấp sau word này |
| `o_m_tx_full` | 1 | out | TX FIFO đầy |
| `i_m_rd` | 1 | in | Bỏ word đầu RX FIFO |
| `o_m_rd_data` | 64 | out | Word đầu RX FIFO, có sẵn trước khi `rd` |
| `o_m_rx_empty` | 1 | out | RX FIFO rỗng |
| `o_m_busy` | 1 | out | Đang truyền hoặc còn word chờ |
| `o_m_overrun` | 1 | out | RX FIFO đầy, đã mất word (giữ đến khi xóa) |
| `i_m_clr_flags` | 1 | in | Xóa cờ |

### 3.4 Host phía slave (chỉ số `[i]` ứng với slave i)

| Cổng | Rộng | Hướng | Mô tả |
|---|---|---|---|
| `i_s_default_tx` | 4×64 | in | Dữ liệu gửi khi TX FIFO rỗng |
| `i_s_wr`, `i_s_wr_data` | 4, 4×64 | in | Ghi TX FIFO |
| `o_s_tx_full` | 4 | out | TX FIFO đầy |
| `i_s_rd` | 4 | in | Bỏ word đầu RX FIFO |
| `o_s_rd_data`, `o_s_rx_empty` | 4×64, 4 | out | Dữ liệu nhận, cờ rỗng |
| `o_s_busy` | 4 | out | Slave đang được chọn |
| `o_s_rx_overrun` | 4 | out | RX FIFO đầy, đã mất word |
| `o_s_tx_underrun` | 4 | out | Đã gửi dữ liệu mặc định |
| `o_s_frame_err` | 4 | out | `ss_n` lên giữa chừng một word |
| `i_s_clr_flags` | 4 | in | Xóa cờ |

Dữ liệu nhận được căn phải, các bit cao bằng 0.

## 4. Cách dùng

1. Giữ `i_rst = 1` vài chu kỳ rồi nhả.
2. Đặt cấu hình, chờ ít nhất 1 chu kỳ.
3. Nạp dữ liệu trả lời vào TX FIFO của slave (nếu có).
4. Ghi các word vào TX FIFO của master. Master tự truyền ngay khi FIFO có dữ liệu.
5. Đọc `o_m_rd_data` khi `o_m_rx_empty = 0`, sau đó pulse `i_m_rd`.

Ví dụ một giao dịch đọc thanh ghi 3 byte trong cùng một lần `ss_n` thấp (`i_nbits = 7`):

| Lần ghi | `data` | `cont` |
|---|---|---|
| 1 | `0x0B` (lệnh đọc) | 1 |
| 2 | địa chỉ | 1 |
| 3 | dummy `0x00` | 0 |

## 5. Lưu ý khi sử dụng

- **`i_dvsr ≥ 5`**: do độ trễ đồng bộ `sclk` và MISO. Giá trị 2, 3, 4 cho dữ liệu sai.
- **Slave nối với master ngoài** cần `f_clk / f_sclk ≥ 6`.
- **Chỉ đổi `cpol`, `cpha`, `lsb_first`, `nbits` khi `ss_n` đã lên cao** (`o_m_busy = 0` và `o_s_busy = 0`). `o_m_busy = 0` chưa đủ: nếu word cuối có `cont = 1` thì `ss_n` vẫn thấp.
- `i_dvsr` và `i_ss_*` được master chốt ở đầu mỗi word, nên đổi giữa word không ảnh hưởng word đang gửi.
- Trong một chuỗi `cont`, slave đã chọn ở word đầu được giữ nguyên; `i_m_wr_sel` của các word sau bị bỏ qua.
- Word cuối của chuỗi phải có `cont = 0`, nếu không `ss_n` không được nhả.

## 6. FSM

**Master**

| Trạng thái | Mã | Chuyển tiếp |
|---|---|---|
| idle | 000 | có dữ liệu: → setup, hoặc → p0 nếu `ss_n` đang thấp |
| setup | 001 | đủ `ss_setup` → p0 |
| p0 | 010 | đủ `dvsr` → p1 (lấy mẫu MISO) |
| p1 | 011 | chưa đủ bit → p0; đủ bit → hold (`cont=0`) hoặc idle (`cont=1`) |
| hold | 100 | đủ `ss_hold` → turn |
| turn | 101 | đủ `ss_turn` → idle |

**Slave**: idle → (`ss_n` xuống) p0 → (cạnh lấy mẫu) p1 → (cạnh đẩy bit) p0; `ss_n` lên → idle.

Chi tiết bảng chân trị và phương trình nằm trong phần chú thích của `master_fsm.sv` và `slave_fsm.sv`.

## 7. Kiểm thử

Thư mục `01_tb/`:

| File | Nội dung |
|---|---|
| `tb_all.sv` | Chạy cả 5 testbench trong một lần mô phỏng |
| `tb_spi.sv` | Toàn hệ thống, ngẫu nhiên; giám sát chân SPI và timing |
| `tb_slave_async.sv` | Slave với master giả lập lệch pha clock; underrun, overrun, frame error |
| `tb_stress.sv` | Burst dài, FIFO cạn giữa burst, đổi timing giữa word, reset ngẫu nhiên |
| `tb_fifo.sv` | Đọc/ghi FIFO ngẫu nhiên, so với mô hình tham chiếu |
| `tb_master_latch.sv` | Chốt cấu hình của master, giá trị timing 16 bit lớn |

Testbench được chạy với VCS, kết quả: **TAT CA PASS**.

## 8. Giới hạn

- Mới kiểm tra ở mức mô phỏng RTL; chưa tổng hợp, chưa phân tích timing, chưa chạy trên FPGA.
- Mô phỏng RTL không kiểm chứng được metastability.
- Chưa có lớp giao tiếp bus (APB, AXI-Lite) cho CPU.
- Số slave (4) và độ sâu FIFO (4) đang cố định.
