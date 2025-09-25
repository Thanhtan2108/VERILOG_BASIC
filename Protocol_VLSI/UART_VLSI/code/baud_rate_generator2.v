// code tối ưu 

module clk_divider (
    input  wire clk_in,      // 50 MHz
    input  wire rst_n,
    input  wire mode,        // 0: 9600 Hz, 1: 115200 Hz
    output reg  clk_out
);

    reg [15:0] counter;
    reg [15:0] divider;

    always @(*) begin
        case (mode)
            1'b0: divider = 16'd2604;   // 9600 Hz
            1'b1: divider = 16'd217;    // 115200 Hz
            default: divider = 16'd2604;
        endcase
    end

    always @(posedge clk_in or negedge rst_n) begin
        if (!rst_n) begin
            counter <= 16'd0;
            clk_out <= 1'b0;
        end else begin
            if (counter >= divider) begin
                counter <= 16'd0;
                clk_out <= ~clk_out;    // đảo pha tạo xung
            end else begin
                counter <= counter + 1;
            end
        end
    end

endmodule

/*
Cách viết truyền thống chưa clean khi cần mở rộng thêm tốc độ baud khác

module baud_rate_generator (
    input  wire Clk_System,
    input  wire rst_n,
    input  wire [1:0] MODE,
    output reg  Clk_Baud
);

    reg [15:0] cnt;

    always @(posedge Clk_System or posedge rst_n) begin
        if (rst_n) begin
            Clk_Baud <= 0;
            cnt <= 0;
        end else begin
            case (MODE)
                2'b00: begin
                    if (cnt == (2604-1)) begin
                        Clk_Baud <= ~Clk_Baud;
                        cnt <= 0;
                    end else begin
                        cnt <= cnt + 1;
                    end
                end
                2'b01: begin
                    if (cnt == (217-1)) begin
                        Clk_Baud <= ~Clk_Baud;
                        cnt <= 0;
                    end else begin
                        cnt <= cnt + 1;
                    end
                end
                default: begin
                    cnt <= 0;
                    Clk_Baud <= 0;
                end
            endcase
        end
    end

endmodule

*/