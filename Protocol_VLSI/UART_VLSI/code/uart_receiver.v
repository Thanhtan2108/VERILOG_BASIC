module uart_receiver (
    input wire clk_baud,      // Xung baud (pulse cao 1 cycle clk_system từ module 1, posedge active)
    input wire rst,           // Reset đồng bộ mức cao (active-high)
    input wire rx_in,         // Tín hiệu serial input, async, cần synchronizer
    output reg [7:0] rx_data, // Dữ liệu 8-bit nhận được, valid khi rx_valid cao
    output reg rx_valid,      // Pulse cao khi frame hoàn chỉnh và stop bit đúng
    output reg framing_error  // Cao nếu stop bit != 1 hoặc lỗi đồng bộ
);

    // Định nghĩa các trạng thái của FSM
    // IDLE: Chờ cạnh xuống của bit start, rx_valid=0, framing_error=0
    // START: Phát hiện bit start, delay 1T để đồng bộ
    // WAIT_HALF: Delay thêm ~0.5T (1 cycle clk_baud) để sample tại giữa bit
    // DATA: Nhận 8 bit dữ liệu, LSB first, mỗi bit sample tại giữa
    // STOP: Kiểm tra stop bit, xuất rx_data và rx_valid nếu đúng
    // Lý do: 5 trạng thái để xử lý timing chính xác, với WAIT_HALF mô phỏng 0.5T delay
    localparam IDLE      = 3'b000;
    localparam START     = 3'b001;
    localparam WAIT_HALF = 3'b010;
    localparam DATA      = 3'b011;
    localparam STOP      = 3'b100;

    reg [2:0] state;          // Biến trạng thái FSM, 3 bit cho 5 states
    reg [3:0] bit_cnt;        // Bộ đếm bit (0-7) để theo dõi 8 bit data
    reg [7:0] shift_reg;      // Shift register lưu dữ liệu nhận được, shift phải
    reg rx_in_d1, rx_in_d2;   // Synchronizer: 2 FF để đồng bộ rx_in async

    // Phát hiện cạnh xuống của rx_in
    // rx_in_d2 là phiên bản đồng bộ, so với rx_in_d1 để tìm falling edge
    // Lý do: rx_in async với clk_baud, cần synchronizer 2 FF để tránh metastability
    wire start_detect = rx_in_d1 && !rx_in_d2; // Cạnh xuống: trước cao, giờ thấp

    // Logic FSM đồng bộ với posedge clk_baud
    // always @(posedge clk_baud or posedge rst): Khối synchronous, kích hoạt tại cạnh lên clk_baud hoặc reset
    // Nếu rst=1: Đặt state=IDLE, rx_data=0, rx_valid=0, framing_error=0, bit_cnt=0, shift_reg=0, synchronizer=1
    // Nếu không, xử lý theo trạng thái:
    // - IDLE: Chờ start_detect, nếu có thì chuyển sang START
    // - START: Delay 1T sau start, chuyển sang WAIT_HALF
    // - WAIT_HALF: Delay thêm 1 cycle (~0.5T, vì mỗi clk_baud pulse là 1T), chuyển sang DATA
    // - DATA: Sample rx_in_d2 vào shift_reg, shift phải, tăng bit_cnt, khi bit_cnt=7 chuyển sang STOP
    // - STOP: Kiểm tra stop bit, nếu rx_in_d2=1 thì xuất rx_data và rx_valid, nếu không thì báo framing_error
    // Lý do: Timing 1.5T (START + WAIT_HALF) đảm bảo sample tại giữa bit, giảm lỗi nhiễu
    always @(posedge clk_baud or posedge rst) begin
        if (rst) begin
            state <= IDLE;           // Reset về trạng thái IDLE
            rx_data <= 8'd0;         // Reset dữ liệu đầu ra
            rx_valid <= 1'b0;        // Reset tín hiệu valid
            framing_error <= 1'b0;   // Reset tín hiệu lỗi
            bit_cnt <= 4'd0;         // Reset bộ đếm bit
            shift_reg <= 8'd0;       // Reset shift register
            rx_in_d1 <= 1'b1;        // Reset synchronizer (giả sử idle cao)
            rx_in_d2 <= 1'b1;
        end else begin
            // Đồng bộ rx_in qua 2 FF
            rx_in_d1 <= rx_in;       // FF1: Lấy mẫu rx_in
            rx_in_d2 <= rx_in_d1;    // FF2: Đồng bộ với clk_baud
            rx_valid <= 1'b0;        // Default: rx_valid thấp
            framing_error <= 1'b0;   // Default: không lỗi

            case (state)
                IDLE: begin
                    if (start_detect) begin
                        // Phát hiện cạnh xuống của bit start
                        state <= START;  // Chuyển sang START để delay 1T
                    end
                end
                START: begin
                    // Đã delay 1T sau cạnh xuống, chuẩn bị sample giữa bit
                    state <= WAIT_HALF; // Chuyển sang WAIT_HALF (~0.5T)
                    bit_cnt <= 4'd0;    // Reset bộ đếm bit
                end
                WAIT_HALF: begin
                    // Delay thêm 1 cycle (~0.5T), tổng cộng ~1.5T từ start edge
                    // Lý do: Sample giữa bit để chống nhiễu, vì clk_baud pulse mỗi T
                    state <= DATA;      // Chuyển sang DATA để bắt đầu nhận
                end
                DATA: begin
                    // Sample rx_in_d2 (đồng bộ) vào shift_reg
                    shift_reg <= {rx_in_d2, shift_reg[7:1]}; // Shift phải, thêm bit mới vào MSB
                    if (bit_cnt == 4'd7) begin
                        // Đã nhận bit cuối (bit 7)
                        state <= STOP;  // Chuyển sang STOP
                    end else begin
                        bit_cnt <= bit_cnt + 1; // Tăng bộ đếm bit
                    end
                end
                STOP: begin
                    // Kiểm tra stop bit
                    if (rx_in_d2 == 1'b1) begin
                        // Stop bit đúng, xuất dữ liệu
                        rx_data <= shift_reg; // Lưu shift_reg vào rx_data
                        rx_valid <= 1'b1;     // Pulse valid để báo dữ liệu sẵn sàng
                    end else begin
                        // Stop bit sai, báo lỗi
                        framing_error <= 1'b1;
                    end
                    state <= IDLE;           // Trở về IDLE
                end
                default: begin
                    state <= IDLE;           // An toàn nếu state không xác định
                    rx_valid <= 1'b0;
                    framing_error <= 1'b0;
                end
            endcase
        end
    end

endmodule
