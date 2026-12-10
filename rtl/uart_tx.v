// UART Transmitter - 8 data bits, no parity, 1 stop bit (8N1), LSB first

// CLKS_PER_BIT = CLK_FREQ / BAUD_RATE  (e.g. 50 MHz / 115200 = 434)

module uart_tx #(
    parameter CLKS_PER_BIT = 434
)(
    input  wire  clk,
    input  wire  rst_n,      // active-low synchronous reset
    input  wire  tx_start,   // pulse high for 1 clk to send tx_data
    input  wire [7:0] tx_data,
    output reg tx,         // serial line (idles high)
    output wire tx_busy,    // high while a frame is being sent
    output reg  tx_done     // 1-clk pulse when the stop bit finishes
);

    localparam [1:0] IDLE  = 2'd0,
                     START = 2'd1,
                     DATA  = 2'd2,
                     STOP  = 2'd3;

    reg [1:0]  state;
    reg [15:0] clk_cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  shreg;

    assign tx_busy = (state != IDLE);

    always @(posedge clk) begin
        if (!rst_n) begin
            state   <= IDLE;
            tx   <= 1'b1;
            tx_done <= 1'b0;
            clk_cnt <= 16'd0;
            bit_idx <= 3'd0;
            shreg   <= 8'd0;
        end 

    else begin
            tx_done <= 1'b0;

            case (state)
                IDLE: begin
                    tx   <= 1'b1;
                    clk_cnt <= 16'd0;
                    bit_idx <= 3'd0;
                    if (tx_start) begin
                        shreg <= tx_data;   // latch data
                        tx   <= 1'b0;      // start bit
                        state <= START;
                    end
                end

                START: begin
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 16'd0;
                        tx  <= shreg[0];
                        state   <= DATA;
                    end else
                        clk_cnt <= clk_cnt + 1'b1;
                end

                DATA: begin
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 16'd0;
                        if (bit_idx == 3'd7) begin
                            tx <= 1'b1;  // stop bit
                            state <= STOP;
                        end else begin
                            bit_idx <= bit_idx + 1'b1;
                            tx   <= shreg[bit_idx + 1'b1];
                        end
                    end else
                        clk_cnt <= clk_cnt + 1'b1;
                end

                STOP: begin
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 16'd0;
                        tx_done <= 1'b1;
                        state <= IDLE;
                    end else
                        clk_cnt <= clk_cnt + 1'b1;
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule
