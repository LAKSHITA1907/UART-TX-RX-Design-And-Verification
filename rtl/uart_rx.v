// UART Receiver - 8N1, LSB first

module uart_rx #(
    parameter CLKS_PER_BIT = 434
)(
    input  wire   clk,
    input  wire  rst_n,        // active-low synchronous reset
    input  wire   rx,           // serial input (asynchronous)
    output reg  [7:0] rx_data,
    output reg   rx_valid,     // 1-clk pulse: rx_data holds a good byte
    output reg   rx_frame_err  // 1-clk pulse: stop bit was not high
);

    localparam [1:0] IDLE  = 2'd0,
                     START = 2'd1,
                     DATA  = 2'd2,
                     STOP  = 2'd3;

    localparam integer HALF = (CLKS_PER_BIT - 1) / 2;

    // 2-FF synchronizer to avoid metastability on the async rx line
    reg rx_s1, rx_s2;
    always @(posedge clk) begin
        if (!rst_n) begin
            rx_s1 <= 1'b1;
            rx_s2 <= 1'b1;
        end else begin
            rx_s1 <= rx;
            rx_s2 <= rx_s1;
        end
    end

    reg [1:0]  state;
    reg [15:0] clk_cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  shreg;

    always @(posedge clk) begin
        if (!rst_n) begin
            state        <= IDLE;
            clk_cnt      <= 16'd0;
            bit_idx      <= 3'd0;
            shreg        <= 8'd0;
            rx_data      <= 8'd0;
            rx_valid     <= 1'b0;
            rx_frame_err <= 1'b0;
        end else begin
            rx_valid     <= 1'b0;
            rx_frame_err <= 1'b0;

            case (state)
                IDLE: begin
                    clk_cnt <= 16'd0;
                    bit_idx <= 3'd0;
                    if (rx_s2 == 1'b0)          // falling edge -> start bit
                        state <= START;
                end

                // Wait to the middle of the start bit and confirm it is still low
                START: begin
                    if (clk_cnt == HALF) begin
                        clk_cnt <= 16'd0;
                        if (rx_s2 == 1'b0)
                            state <= DATA;
                        else
                            state <= IDLE;      // glitch, not a real start bit
                    end else
                        clk_cnt <= clk_cnt + 1'b1;
                end

                // Now each bit centre is one full bit period apart
                DATA: begin
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt        <= 16'd0;
                        shreg[bit_idx] <= rx_s2;
                        if (bit_idx == 3'd7) begin
                            bit_idx <= 3'd0;
                            state   <= STOP;
                        end else
                            bit_idx <= bit_idx + 1'b1;
                    end else
                        clk_cnt <= clk_cnt + 1'b1;
                end

                STOP: begin
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 16'd0;
                        state   <= IDLE;
                        if (rx_s2 == 1'b1) begin
                            rx_data  <= shreg;
                            rx_valid <= 1'b1;
                        end else
                            rx_frame_err <= 1'b1;
                    end else
                        clk_cnt <= clk_cnt + 1'b1;
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule
