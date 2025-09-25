module uart_top_module (
    input wire clk_system,      // Xung clock hệ thống 50MHz, kích hoạt cạnh lên
    input wire rst,             // Reset đồng bộ mức cao (active-high)
    input wire mode,            // Chọn baud rate: 0 cho 9600, 1 cho 115200
    input wire [7:0] tx_data,   // Dữ liệu 8-bit để gửi qua UART transmitter
    input wire tx_valid,        // Tín hiệu trigger: pulse cao để bắt đầu gửi frame
    input wire rx_in,           // Tín hiệu serial input, async từ bên ngoài
    output wire tx_out,         // Tín hiệu serial output, gửi frame UART
    output wire [7:0] rx_data,  // Dữ liệu 8-bit nhận được từ receiver
    output wire rx_valid,       // Pulse cao khi frame nhận hoàn chỉnh
    output wire tx_ready,       // Cao khi transmitter sẵn sàng nhận data mới
    output wire framing_error,  // Lỗi nếu stop bit sai (từ receiver)
    output wire clk_baud_out    // Optional: xuất clk_baud pulse để debug/test
);

    // Wire nội bộ để kết nối các module
    // clk_baud: Pulse từ baud_rate_generator, dùng làm clock enable cho transmitter và receiver
    // Lý do: Dùng wire để truyền tín hiệu giữa các module, đảm bảo tính modular và dễ debug
    wire clk_baud;

    // Instantiate module baud_rate_generator
    // Kết nối: clk_system, rst, mode từ top-level vào
    // Output: clk_baud wire nội bộ, và clk_baud_out cho debug
    // Lý do: Module này tạo pulse baud rate (9600Hz hoặc 115200Hz) chính xác bằng Bresenham
    baud_rate_generator u_baud_gen (
        .clk_system(clk_system),    // Input: Clock 50MHz
        .rst(rst),                  // Input: Reset đồng bộ
        .mode(mode),                // Input: Chọn 9600/115200
        .clk_baud(clk_baud)         // Output: Pulse baud nội bộ
    );

    // Instantiate module uart_transmitter
    // Kết nối: clk_baud từ baud generator, rst, tx_data, tx_valid từ top-level
    // Output: tx_out và tx_ready ra ngoài
    // Lý do: Module này gửi frame UART (start, 8 data LSB first, stop), với handshake tx_valid/tx_ready
    uart_transmitter u_tx (
        .clk_baud(clk_baud),        // Input: Pulse baud từ baud generator
        .rst(rst),                  // Input: Reset đồng bộ
        .tx_data(tx_data),          // Input: Dữ liệu 8-bit từ ngoài
        .tx_valid(tx_valid),        // Input: Trigger gửi frame
        .tx_out(tx_out),            // Output: Serial output ra ngoài
        .tx_ready(tx_ready)         // Output: Sẵn sàng nhận data mới
    );

    // Instantiate module uart_receiver
    // Kết nối: clk_baud từ baud generator, rst, rx_in từ top-level
    // Output: rx_data, rx_valid, framing_error ra ngoài
    // Lý do: Module này nhận frame UART, sample giữa bit để chống nhiễu, báo lỗi nếu stop bit sai
    uart_receiver u_rx (
        .clk_baud(clk_baud),        // Input: Pulse baud từ baud generator
        .rst(rst),                  // Input: Reset đồng bộ
        .rx_in(rx_in),              // Input: Serial input async
        .rx_data(rx_data),          // Output: Dữ liệu 8-bit nhận được
        .rx_valid(rx_valid),        // Output: Pulse khi frame hoàn chỉnh
        .framing_error(framing_error) // Output: Lỗi stop bit
    );

    // Gán clk_baud_out để debug/test
    // Lý do: Xuất clk_baud ra ngoài giúp monitor tần số baud trong simulation hoặc trên board
    assign clk_baud_out = clk_baud;

endmodule