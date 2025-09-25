module uart_transmitter (
    input wire clk_baud,     // Xung baud (pulse cao 1 cycle clk_system từ module 1, posedge active)
    input wire rst,          // Reset đồng bộ mức cao (active-high)
    input wire [7:0] tx_data,// Dữ liệu 8-bit để gửi, được latch khi tx_valid cao
    input wire tx_valid,     // Tín hiệu trigger: pulse cao để bắt đầu gửi frame nếu tx_ready cao
    output reg tx_out,       // Ngõ ra serial: cao (idle/stop), thấp (start), hoặc data bits
    output reg tx_ready      // Cao khi idle (sẵn sàng nhận data mới), thấp khi đang gửi
);

    // Định nghĩa các trạng thái của FSM
    // IDLE: Trạng thái chờ, tx_out=1, sẵn sàng nhận tx_valid
    // START: Gửi bit start (tx_out=0), kéo dài 1 chu kỳ baud
    // DATA: Gửi 8 bit dữ liệu, LSB first, mỗi bit 1 chu kỳ baud
    // STOP: Gửi bit stop (tx_out=1), kéo dài 1 chu kỳ baud, rồi về IDLE
    localparam IDLE  = 2'b00;
    localparam START = 2'b01;
    localparam DATA  = 2'b10;
    localparam STOP  = 2'b11;

    reg [1:0] state;          // Biến trạng thái FSM, 2 bit đủ cho 4 states
    reg [3:0] bit_cnt;        // Bộ đếm bit (0-7) để theo dõi 8 bit data
    reg [7:0] shift_reg;      // Shift register lưu data để gửi LSB first

    // Logic FSM đồng bộ với posedge clk_baud
    // always @(posedge clk_baud or posedge rst): Khối synchronous, kích hoạt tại cạnh lên clk_baud hoặc reset
    // Nếu rst=1: Đặt state=IDLE, tx_out=1 (idle), tx_ready=1 (sẵn sàng), bit_cnt=0, shift_reg=0
    // Nếu không, xử lý theo trạng thái hiện tại:
    // - IDLE: Chờ tx_valid, nếu cao thì latch tx_data vào shift_reg, chuyển sang START, đặt tx_ready=0
    // - START: Gửi bit start (tx_out=0), chuyển sang DATA, reset bit_cnt
    // - DATA: Gửi từng bit từ shift_reg[0] (LSB first), shift phải shift_reg, tăng bit_cnt
    //         Khi bit_cnt=7 (gửi bit cuối), chuyển sang STOP
    // - STOP: Gửi bit stop (tx_out=1), chuyển về IDLE, đặt tx_ready=1
    // Lý do: Mỗi trạng thái kéo dài đúng 1 chu kỳ baud (clk_baud pulse), đảm bảo timing chuẩn UART
    always @(posedge clk_baud or posedge rst) begin
        if (rst) begin
            state <= IDLE;          // Reset về trạng thái IDLE
            tx_out <= 1'b1;         // tx_out cao (idle state)
            tx_ready <= 1'b1;       // Sẵn sàng nhận data mới
            bit_cnt <= 4'd0;        // Reset bộ đếm bit
            shift_reg <= 8'd0;      // Reset shift register
        end else begin
            case (state)
                IDLE: begin
                    tx_out <= 1'b1;  // Giữ tx_out cao (idle)
                    if (tx_valid && tx_ready) begin
                        // Khi tx_valid cao và đang ready, bắt đầu frame mới
                        shift_reg <= tx_data;  // Latch dữ liệu vào shift register
                        state <= START;        // Chuyển sang trạng thái START
                        tx_ready <= 1'b0;      // Không sẵn sàng khi bắt đầu gửi
                    end
                end
                START: begin
                    tx_out <= 1'b0;        // Gửi bit start (thấp)
                    bit_cnt <= 4'd0;       // Reset bộ đếm bit để chuẩn bị gửi data
                    state <= DATA;         // Chuyển sang trạng thái DATA
                end
                DATA: begin
                    tx_out <= shift_reg[0]; // Gửi bit LSB từ shift register
                    shift_reg <= {1'b0, shift_reg[7:1]}; // Shift phải, thêm 0 vào MSB
                    if (bit_cnt == 4'd7) begin
                        // Đã gửi bit cuối (bit 7)
                        state <= STOP;      // Chuyển sang STOP
                    end else begin
                        bit_cnt <= bit_cnt + 1; // Tăng bộ đếm bit
                    end
                end
                STOP: begin
                    tx_out <= 1'b1;        // Gửi bit stop (cao)
                    state <= IDLE;         // Trở về IDLE
                    tx_ready <= 1'b1;      // Sẵn sàng nhận frame mới
                end
                default: begin
                    state <= IDLE;         // Đảm bảo an toàn nếu state không xác định
                    tx_out <= 1'b1;
                    tx_ready <= 1'b1;
                end
            endcase
        end
    end

endmodule
