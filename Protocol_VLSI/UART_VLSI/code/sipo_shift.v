module sipo_shift (
    input wire clk,          // Clock đồng bộ (clk_baud, posedge)
    input wire rst,          // Reset đồng bộ mức cao
    input wire shift_en,     // Tín hiệu cho phép shift vào serial bit
    input wire serial_in,    // Bit serial input
    output reg [7:0] data_out, // Dữ liệu parallel 8-bit khi nhận đủ
    output reg valid         // Pulse cao khi nhận đủ 8 bit
);

// Thanh ghi dịch 8-bit và bộ đếm
// Lý do: shift_reg lưu serial bits, bit_cnt đếm 0-7 để biết khi nào đủ 8 bit
reg [7:0] shift_reg;
reg [3:0] bit_cnt;

// Logic đồng bộ cho SIPO
// always @(posedge clk or posedge rst): Kích hoạt tại cạnh lên clk hoặc reset
// Nếu rst=1: Reset shift_reg, bit_cnt, data_out, valid
// Nếu shift_en=1: Shift phải shift_reg, thêm serial_in vào MSB, tăng bit_cnt
// Khi bit_cnt=7 (bit cuối): Xuất shift_reg ra data_out, pulse valid=1
// Lý do: Shift phải để thu thập LSB first, valid pulse báo cho FSM biết dữ liệu sẵn sàng
always @(posedge clk or posedge rst) begin
    if (rst) begin
        shift_reg <= 8'd0;    // Reset thanh ghi dịch
        bit_cnt <= 4'd0;      // Reset bộ đếm bit
        data_out <= 8'd0;     // Reset output parallel
        valid <= 1'b0;        // Reset valid signal
    end else begin
        valid <= 1'b0;        // Default: valid thấp
        if (shift_en) begin
            // Shift vào serial bit
            shift_reg <= {serial_in, shift_reg[7:1]}; // Shift phải, thêm bit mới vào MSB
            bit_cnt <= bit_cnt + 1;                   // Tăng bộ đếm
            if (bit_cnt == 4'd7) begin
                // Đủ 8 bit
                data_out <= {serial_in, shift_reg[7:1]}; // Xuất parallel data
                valid <= 1'b1;                          // Pulse valid
                bit_cnt <= 4'd0;                        // Reset đếm để nhận frame mới
            end
        end
    end
end

endmodule
