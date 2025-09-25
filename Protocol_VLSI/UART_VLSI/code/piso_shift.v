module piso_shift (
    input wire clk,          // Clock đồng bộ (clk_baud từ baud generator, posedge)
    input wire rst,          // Reset đồng bộ mức cao
    input wire load_en,      // Tín hiệu load parallel data vào shift register
    input wire shift_en,     // Tín hiệu cho phép shift ra serial
    input wire [7:0] data_in,// Dữ liệu parallel 8-bit để load
    output reg serial_out    // Bit serial output (LSB first)
);

// Thanh ghi dịch 8-bit
// Lý do: Lưu 8 bit dữ liệu, shift phải để xuất LSB first
reg [7:0] shift_reg;

// Logic đồng bộ cho PISO
// always @(posedge clk or posedge rst): Kích hoạt tại cạnh lên clk hoặc reset
// Nếu rst=1: Đặt shift_reg=0, serial_out=0 để khởi tạo an toàn
// Nếu load_en=1: Load data_in vào shift_reg
// Nếu shift_en=1: Shift phải shift_reg, xuất shift_reg[0] ra serial_out
// Lý do: load_en và shift_en điều khiển bởi FSM của transmitter, đảm bảo timing chính xác
always @(posedge clk or posedge rst) begin
    if (rst) begin
        shift_reg <= 8'd0;    // Reset thanh ghi dịch
        serial_out <= 1'b0;   // Reset output serial
    end else begin
        if (load_en) begin
            // Load parallel data vào shift_reg
            shift_reg <= data_in;
            serial_out <= 1'b0; // Không xuất serial khi load
        end else if (shift_en) begin
            // Shift phải, xuất LSB
            serial_out <= shift_reg[0];         // Xuất bit LSB
            shift_reg <= {1'b0, shift_reg[7:1]}; // Shift phải, thêm 0 vào MSB
        end
    end
end

endmodule
