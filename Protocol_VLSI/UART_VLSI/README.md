# Thực hiện tự code giao thức UART bằng Verilog và thực hiện mô phỏng trên EDA Playground để xem waveform

![Cấu hình trong EDA Playground](img/cấu%20hình%20trong%20EDA%20Playground.png)

## Module 1: baud_rate_generator (Fractional Baud Clock Divider)

Mô tả: Tạo clk_baud như pulse tại baud rate chính xác bằng Bresenham accumulator (24-bit precision để error <0.01%). Pulse high mỗi baud cycle trên posedge clk_system. MODE select ratio: 0 cho 50e6/9600, 1 cho 50e6/115200. Reset sync để acc=0, output stable.

### Inputs

clk_system: wire (50MHz clock, posedge active).

rst: wire (active-high synchronous reset).

mode: wire (0: 9600 baud, 1: 115200 baud; static để tránh glitch).

### Outputs

clk_baud: reg (pulse high 1 cycle clk_system mỗi baud period, dùng làm enable cho tx/rx).

### Giải thích

Accumulator increment dựa trên fractional ratio. Khi overflow, pulse clk_baud. Đảm bảo average frequency chính xác, low jitter.

## Module 2: uart_transmitter (UART Transmitter)

Mô tả: Gửi frame: idle (tx high), start (low), 8 data LSB first, stop (high), rồi idle min 1 cycle. FSM (idle/start/data/stop) trigger bởi tx_valid khi ready, posedge clk_baud. Shift reg cho data, counter cho bits.

### Loại thanh ghi dịch là PISO

Chức năng giữ nguyên: PISO thay thế shift_reg trong uart_transmitter gốc. FSM điều khiển load_en (thay cho shift_reg <= tx_data) và shift_en (thay cho shift_reg <= {1'b0, shift_reg[7:1]}). Sequence vẫn là: idle (tx_out=1), start (tx_out=0), 8 data bits (LSB first từ PISO), stop (tx_out=1), idle min 1 cycle.

Timing: Mỗi trạng thái START/DATA/STOP kéo dài 1 chu kỳ clk_baud, đúng như yêu cầu. load_en ở IDLE latch tx_data, shift_en ở DATA shift ra 8 bit.

Handshake: tx_valid/tx_ready giữ nguyên, đảm bảo không gửi chồng frame.

### Inputs

clk_baud: wire (baud pulse từ module 1, posedge enable).

rst: wire (active-high reset).

tx_data: [7:0] wire (8-bit data input, latch khi tx_valid).

tx_valid: wire (pulse high để start frame nếu tx_ready high).

### Outputs

tx_out: reg (serial output: high idle/stop, low start, data bits).

tx_ready: reg (high khi idle, low khi transmitting).

### Giải thích

FSM transition mỗi clk_baud pulse: idle chờ valid → start (tx=0) → data (shift LSB) 8 cycles → stop (tx=1) → idle (min 1 cycle). Handshake ngăn sending overlap.

## Module 3: uart_receiver (UART Receiver)

Mô tả: Nhận frame: detect start falling (posedge clk_baud), delay 1T sync, rồi sample tại center (+0.5T approx bằng half-counter state). Thu thập 8 bits vào shift reg, check stop. Output valid pulse nếu no error. Synchronizer cho rx_in để safe async.

### Loại thanh ghi dịch là SIPO

Chức năng giữ nguyên: SIPO thay thế shift_reg và logic shift trong uart_receiver gốc. FSM điều khiển shift_en để nhận bit từ rx_in_d2. SIPO tự động xuất rx_data và rx_valid khi đủ 8 bit. Sequence vẫn là: detect start, delay 1T (START), ~0.5T (WAIT_HALF), sample 8 bits giữa bit, check stop.

Timing: Delay 1.5T (START + WAIT_HALF) đảm bảo sample giữa bit, chống nhiễu. SIPO shift 8 lần, xuất parallel khi bit_cnt=7.

Error handling: FSM kiểm tra stop bit (rx_in_d2), báo framing_error nếu sai.

### Inputs

clk_baud: wire (baud pulse từ module 1, posedge).
rst: wire (active-high reset).

rx_in: wire (serial async input; internal sync bằng 2 FF).

### Outputs

rx_data: [7:0] reg (8-bit received data, valid khi rx_valid).

rx_valid: reg (pulse high khi frame done và stop=1).

framing_error: reg (optional: high nếu stop!=1 hoặc sync fail).

### Giải thích 

FSM (idle/start/wait_half/data/stop). Edge detect cho start, wait 1.5T approx để sample center (chống nhiễu). Shift right cho LSB collect. Posedge sampling đảm bảo stability.

## Top Module: uart_top (Top-Level UART)

Mô tả: Instantiate và connect 3 modules. Full interface cho external: clock/reset/mode/tx control/rx in, outputs tx/rx data/status. Internal clk_baud wire. Optional error propagate.

### Inputs

clk_system: wire (50MHz input).

rst: wire (active-high global reset).

mode: wire (0:9600, 1:115200).

tx_data: [7:0] wire (data cho transmitter).

tx_valid: wire (trigger transmit).

rx_in: wire (serial receive).

### Outputs

tx_out: wire (serial transmit).

rx_data: [7:0] wire (received data).

rx_valid: wire (receive done pulse).

tx_ready: wire (transmit ready).

framing_error: wire (optional từ receiver).

clk_baud_out: wire (optional expose clk_baud cho test).

### Giải thích kết nối

baud_rate_generator(clk_system, rst, mode) → clk_baud wire đến transmitter và receiver.

uart_transmitter(clk_baud, rst, tx_data, tx_valid) → tx_out, tx_ready.

uart_receiver(clk_baud, rst, rx_in) → rx_data, rx_valid, framing_error.

Thêm internal synchronizer cho rx_in nếu cần.
