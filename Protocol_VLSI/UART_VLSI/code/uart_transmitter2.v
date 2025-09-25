module uart_transmitter (
    input wire clk_baud,     // Xung baud (pulse cao 1 cycle clk_system, posedge)
    input wire rst,          // Reset đồng bộ mức cao
    input wire [7:0] tx_data,// Dữ liệu 8-bit để gửi
    input wire tx_valid,     // Trigger pulse để gửi frame
    output wire tx_out,      // Serial output (high idle/stop, low start, data bits)
    output reg tx_ready      // Cao khi idle, thấp khi transmitting
);

// Định nghĩa trạng thái FSM
// IDLE: Chờ tx_valid, tx_out=1
// START: Gửi bit start (tx_out=0)
// DATA: Gửi 8 bit qua PISO
// STOP: Gửi bit stop (tx_out=1), về IDLE
localparam IDLE  = 2'b00;
localparam START = 2'b01;
localparam DATA  = 2'b10;
localparam STOP  = 2'b11;

reg [1:0] state;          // Biến trạng thái FSM
reg [3:0] bit_cnt;        // Đếm 0-7 cho 8 bit data
reg load_en;              // Enable load cho PISO
reg shift_en;             // Enable shift cho PISO

// Instantiate PISO module
// Kết nối: clk_baud, rst, load_en/shift_en điều khiển bởi FSM, tx_data vào, tx_out ra
// Lý do: PISO xử lý shift logic, giảm code trong FSM, tăng modular
piso_shift u_piso (
    .clk(clk_baud),
    .rst(rst),
    .load_en(load_en),
    .shift_en(shift_en),
    .data_in(tx_data),
    .serial_out(tx_out)
);

// Logic FSM
// always @(posedge clk_baud or posedge rst): Đồng bộ với clk_baud
// Nếu rst=1: state=IDLE, tx_ready=1, bit_cnt=0, load_en/shift_en=0
// IDLE: Nếu tx_valid && tx_ready, load_en=1, vào START
// START: tx_out=0 (từ PISO), vào DATA
// DATA: shift_en=1, đếm bit_cnt, khi bit_cnt=7 vào STOP
// STOP: tx_out=1 (từ PISO), về IDLE, tx_ready=1
always @(posedge clk_baud or posedge rst) begin
    if (rst) begin
        state <= IDLE;
        tx_ready <= 1'b1;
        bit_cnt <= 4'd0;
        load_en <= 1'b0;
        shift_en <= 1'b0;
    end else begin
        load_en <= 1'b0;   // Default: không load
        shift_en <= 1'b0;  // Default: không shift
        case (state)
            IDLE: begin
                if (tx_valid && tx_ready) begin
                    load_en <= 1'b1;    // Load tx_data vào PISO
                    state <= START;
                    tx_ready <= 1'b0;
                end
            end
            START: begin
                state <= DATA;          // Chuyển sang DATA
                bit_cnt <= 4'd0;        // Reset đếm bit
            end
            DATA: begin
                shift_en <= 1'b1;       // Shift ra bit từ PISO
                if (bit_cnt == 4'd7) begin
                    state <= STOP;      // Bit cuối, vào STOP
                end else begin
                    bit_cnt <= bit_cnt + 1;
                end
            end
            STOP: begin
                state <= IDLE;          // Về IDLE
                tx_ready <= 1'b1;       // Sẵn sàng frame mới
            end
            default: begin
                state <= IDLE;
                tx_ready <= 1'b1;
            end
        endcase
    end
end

endmodule
