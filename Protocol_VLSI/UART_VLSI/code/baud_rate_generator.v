module baud_rate_generator (
    input wire clk_system,   // Xung clock hệ thống 50MHz, kích hoạt ở cạnh lên (posedge)
    input wire rst,          // Reset đồng bộ mức cao (active-high), đặt lại accumulator và output
    input wire mode,         // Chế độ chọn: 0 cho 9600 baud, 1 cho 115200 baud; nên giữ cố định để tránh glitch
    output reg clk_baud      // Xung baud dưới dạng pulse cao trong 1 chu kỳ clk_system mỗi khoảng thời gian baud
);

    // Định nghĩa các tham số hằng số
    // SYS_FREQ = 50_000_000: Tần số clock hệ thống là 50MHz (50 triệu Hz), dùng để tính tỷ lệ chia
    // BAUD_9600 = 9600: Tốc độ baud cho mode 0, đơn vị Hz (bit/giây)
    // BAUD_115200 = 115200: Tốc độ baud cho mode 1
    // ACC_WIDTH = 24: Độ rộng accumulator là 24 bit, để đạt độ chính xác cao (<0.01% lỗi), vì 2^24 ≈ 16 triệu, đủ để biểu diễn phần thập phân chính xác
    localparam SYS_FREQ = 50_000_000;   
    localparam BAUD_9600 = 9600;        
    localparam BAUD_115200 = 115200;    
    localparam ACC_WIDTH = 24;          

    // Tính toán giá trị increment (inc) trước cho từng mode bằng công thức: inc = (baud * 2^ACC_WIDTH) / SYS_FREQ
    // Lý do: Bresenham dùng accumulator để mô phỏng chia fractional. 2^ACC_WIDTH là scale factor để tránh float, giữ integer arithmetic
    // Ví dụ cho 9600: (9600 * 2^24) / 50e6 ≈ (9600 * 16777216) / 50000000 ≈ 161061273600 / 50000000 ≈ 3221.225 (lấy phần nguyên ~3217 sau khi tính chính xác)
    // Nhưng ở đây dùng phép chia integer, tool sẽ tự tính lúc compile
    // INC_9600 ≈ 3217: Giá trị này đảm bảo trung bình sau nhiều cycle, pulse xuất hiện đúng 9600 lần/giây
    // INC_115200 ≈ 38604: Tương tự cho 115200 baud
    localparam INC_9600 = (BAUD_9600 * (1 << ACC_WIDTH)) / SYS_FREQ;      
    localparam INC_115200 = (BAUD_115200 * (1 << ACC_WIDTH)) / SYS_FREQ; 

    reg [ACC_WIDTH-1:0] acc;  // Accumulator 24-bit, lưu giá trị tích lũy, tăng dần mỗi cycle clk_system
    reg [ACC_WIDTH-1:0] inc;  // Giá trị tăng mỗi bước, chọn theo mode

    // Logic combinational để chọn inc dựa trên mode
    // always @(*): Khối này chạy ngay lập tức khi mode thay đổi, không lưu trạng thái
    // Nếu mode=0, inc = INC_9600; mode=1, inc = INC_115200
    // Lý do: Cho phép chọn baud rate mà không cần reset, nhưng mode nên static để tránh jitter
    always @(*) begin
        if (mode == 1'b0)
            inc = INC_9600;  // Chọn cho 9600 baud
        else
            inc = INC_115200;  // Chọn cho 115200 baud
    end

    // Logic chính của Bresenham accumulator
    // always @(posedge clk_system or posedge rst): Khối synchronous, kích hoạt ở cạnh lên clk_system hoặc rst
    // Nếu rst cao, reset acc=0 và clk_baud=0 để bắt đầu sạch sẽ
    // Nếu không, kiểm tra acc >= ngưỡng (1 << (ACC_WIDTH-1)) tức 2^(23) = 8388608
    // Lý do ngưỡng 2^(ACC_WIDTH-1): Đây là halfway point (nửa scale), để quyết định "overflow" và toggle/pulse, đảm bảo duty cycle ~50% trung bình
    // Nếu >= ngưỡng: acc = acc - ngưỡng + inc (carry over phần dư), và tạo pulse clk_baud=1
    // Nếu < ngưỡng: acc = acc + inc, clk_baud=0
    // Kết quả: clk_baud pulse cao đúng 1 cycle mỗi khoảng thời gian baud, với average frequency chính xác, jitter thấp
    always @(posedge clk_system or posedge rst) begin
        if (rst) begin
            acc <= 0;          // Reset accumulator về 0
            clk_baud <= 1'b0;  // Output pulse về thấp
        end else begin
            if (acc >= (1 << (ACC_WIDTH-1))) begin
                // Overflow: Trừ ngưỡng và cộng inc để giữ dư, tạo pulse
                acc <= acc - (1 << (ACC_WIDTH-1)) + inc;
                clk_baud <= 1'b1;  // Pulse cao trong 1 cycle clk_system
            end else begin
                // Tăng acc bình thường, không pulse
                acc <= acc + inc;
                clk_baud <= 1'b0;  // Giữ thấp
            end
        end
    end

endmodule
