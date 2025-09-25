module uart_receiver (
    input wire clk_baud,      // Xung baud (pulse cao 1 cycle clk_system, posedge)
    input wire rst,           // Reset đồng bộ mức cao
    input wire rx_in,         // Serial input async
    output wire [7:0] rx_data,// Dữ liệu 8-bit nhận được
    output wire rx_valid,     // Pulse cao khi frame hoàn chỉnh
    output reg framing_error  // Cao nếu stop bit sai
);

// Định nghĩa trạng thái FSM
// IDLE: Chờ start bit
// START: Delay 1T sau cạnh xuống
// WAIT_HALF: Delay ~0.5T để sample giữa bit
// DATA: Nhận 8 bit qua SIPO
// STOP: Kiểm tra stop bit, xuất data
localparam IDLE      = 3'b000;
localparam START     = 3'b001;
localparam WAIT_HALF = 3'b010;
localparam DATA      = 3'b011;
localparam STOP      = 3'b100;

reg [2:0] state;          // Biến trạng thái FSM
reg shift_en;             // Enable shift cho SIPO
reg rx_in_d1, rx_in_d2;   // Synchronizer cho rx_in
wire start_detect = rx_in_d1 && !rx_in_d2; // Phát hiện cạnh xuống

// Instantiate SIPO module
// Kết nối: clk_baud, rst, shift_en từ FSM, rx_in_d2 vào, rx_data/valid ra
// Lý do: SIPO xử lý shift và xuất parallel, giảm code trong FSM
sipo_shift u_sipo (
    .clk(clk_baud),
    .rst(rst),
    .shift_en(shift_en),
    .serial_in(rx_in_d2),
    .data_out(rx_data),
    .valid(rx_valid)
);

// Logic FSM
// always @(posedge clk_baud or posedge rst): Đồng bộ với clk_baud
// Nếu rst=1: state=IDLE, framing_error=0, shift_en=0, synchronizer=1
// IDLE: Chờ start_detect, vào START
// START: Delay 1T, vào WAIT_HALF
// WAIT_HALF: Delay ~0.5T, vào DATA
// DATA: shift_en=1, chờ rx_valid từ SIPO, vào STOP
// STOP: Kiểm tra stop bit, báo framing_error nếu sai, về IDLE
always @(posedge clk_baud or posedge rst) begin
    if (rst) begin
        state <= IDLE;
        framing_error <= 1'b0;
        shift_en <= 1'b0;
        rx_in_d1 <= 1'b1;
        rx_in_d2 <= 1'b1;
    end else begin
        rx_in_d1 <= rx_in;      // Synchronizer FF1
        rx_in_d2 <= rx_in_d1;   // Synchronizer FF2
        framing_error <= 1'b0;  // Default: không lỗi
        shift_en <= 1'b0;       // Default: không shift
        case (state)
            IDLE: begin
                if (start_detect) begin
                    state <= START; // Phát hiện start bit
                end
            end
            START: begin
                state <= WAIT_HALF; // Delay 1T, vào WAIT_HALF
            end
            WAIT_HALF: begin
                state <= DATA;      // Delay ~0.5T, vào DATA
                shift_en <= 1'b1;   // Bắt đầu shift vào SIPO
            end
            DATA: begin
                shift_en <= 1'b1;   // Tiếp tục shift
                if (rx_valid) begin
                    state <= STOP;  // SIPO báo đủ 8 bit
                end
            end
            STOP: begin
                if (rx_in_d2 != 1'b1) begin
                    framing_error <= 1'b1; // Stop bit sai
                end
                state <= IDLE;        // Về IDLE
            end
            default: begin
                state <= IDLE;
                framing_error <= 1'b0;
            end
        endcase
    end
end

endmodule
