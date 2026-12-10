
`timescale 1ns/1ps

module uart_tb;

    localparam CLKS_PER_BIT = 16;
    localparam CLK_PERIOD   = 20;

    logic clk = 0;
    logic rst_n = 0;
    logic tx_start = 0;
    logic [7:0] tx_data = 0;

    wire line;
    wire tx_busy, tx_done;
    wire [7:0] rx_data;
    wire rx_valid, rx_frame_err;

    integer errors = 0;
    integer i;
    integer timeout_count;

    logic [7:0] got;

    // Frame error monitor for separate RX instance
    logic frame_err_seen = 0;

    
    // DUT INSTANTIATION
   

    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT) ) u_tx (
                                .clk(clk),
                                .rst_n(rst_n),
                                .tx_start(tx_start),
                                .tx_data(tx_data),
                                .tx(line),
                                .tx_busy(tx_busy),
                                .tx_done(tx_done)
                            );

    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_rx (
                                .clk(clk),
                                .rst_n(rst_n),
                                .rx(line),
                                .rx_data(rx_data),
                                .rx_valid(rx_valid),
                                .rx_frame_err(rx_frame_err)
                            );

    always #(CLK_PERIOD/2) clk = ~clk;

    // ASSERTIONS
    

    // Assertion 1: TX line must remain HIGH when idle
    property p_tx_idle_high;
        @(posedge clk)
        disable iff (!rst_n)
        (!tx_busy) |-> (line == 1'b1);
    endproperty

    assert property (p_tx_idle_high)
        else $error("ASSERTION FAILED: TX not HIGH during IDLE");

    // Assertion 2: TX DONE must be a one-cycle pulse
    property p_tx_done_pulse;
        @(posedge clk)
        disable iff (!rst_n)
        tx_done |=> !tx_done;
    endproperty

    assert property (p_tx_done_pulse)
        else $error("ASSERTION FAILED: TX DONE pulse width");

    // Assertion 3: TX DONE implies TX is no longer busy
    property p_tx_done_not_busy;
        @(posedge clk)
        disable iff (!rst_n)
        tx_done |-> !tx_busy;
    endproperty

    assert property (p_tx_done_not_busy)
        else $error("ASSERTION FAILED: TX DONE while busy");

    // Assertion 4: RX VALID must be a one-cycle pulse
    property p_rx_valid_pulse;
        @(posedge clk)
        disable iff (!rst_n)
        rx_valid |=> !rx_valid;
    endproperty

    assert property (p_rx_valid_pulse)
        else $error("ASSERTION FAILED: RX VALID pulse width");

    // Assertion 5: RX VALID and FRAME ERROR
    // must never be asserted together
    property p_rx_status_exclusive;
        @(posedge clk)
        disable iff (!rst_n)
        !(rx_valid && rx_frame_err);
    endproperty

    assert property (p_rx_status_exclusive)
        else $error("ASSERTION FAILED: RX status conflict");

    // Assertion 6: RX FRAME ERROR must be a one-cycle pulse
    property p_rx_error_pulse;
        @(posedge clk)
        disable iff (!rst_n)
        rx_frame_err |=> !rx_frame_err;
    endproperty

    assert property (p_rx_error_pulse)
        else $error("ASSERTION FAILED: RX FRAME ERROR pulse width");


    
    // FUNCTIONAL COVERAGE
   

    // Coverage of received data patterns
    covergroup uart_data_cg;

        cp_data: coverpoint rx_data {

            bins all_zero = {8'h00};
            bins all_one  = {8'hFF};

            bins alternating ={8'h55, 8'hAA};

            bins walking_ones[] = {
                8'h01, 8'h02, 8'h04, 8'h08,
                8'h10, 8'h20, 8'h40, 8'h80
            };

            bins other = default;
        }

    endgroup
      
    logic bad_line = 1'b1;
    wire [7:0] bad_data;
    wire bad_valid, bad_ferr;

    uart_data_cg data_cov = new();


    // Coverage of valid and invalid frames
    covergroup uart_frame_cg;

        cp_frame: coverpoint {rx_valid, bad_ferr} {

            bins valid_frame = {2'b10};
            bins invalid_frame = {2'b01};

        }

    endgroup


    // Separate receiver for bad frame testing
    

    uart_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) u_rx_bad (
                                .clk(clk),
                                .rst_n(rst_n),
                                .rx(bad_line),
                                .rx_data(bad_data),
                                .rx_valid(bad_valid),
                                .rx_frame_err(bad_ferr)
                            );

    uart_frame_cg frame_cov = new();


    // Sample coverage away from the DUT's
    // positive-edge nonblocking assignments
    always @(negedge clk) begin

        if (rx_valid)
            data_cov.sample();

        if (rx_valid || bad_ferr)
            frame_cov.sample();

    end


   
    // FRAME ERROR MONITOR
   

    always @(posedge clk) begin

        if (!rst_n)
            frame_err_seen <= 0;

        else if (bad_ferr)
            frame_err_seen <= 1;

    end


    
    // TASK 1: START TRANSMISSION

    task automatic start_tx(input logic [7:0] value);

        begin

            @(negedge clk);

            // Wait until transmitter becomes idle
            while (tx_busy)
                @(negedge clk);

            tx_data  = value;
            tx_start = 1'b1;

            @(negedge clk);
            tx_start = 1'b0;

        end

    endtask


   
    // TASK 2: SELF-CHECKING DATA TRANSFER

    task automatic send_and_check(input logic [7:0] value);

        begin

            start_tx(value);

            // Wait for RX VALID
            timeout_count = 0;

            while ((rx_valid !== 1'b1) &&
                   (timeout_count < 1000)) begin

                @(negedge clk);
                timeout_count = timeout_count + 1;

            end

            if (rx_valid !== 1'b1) begin

                $display("FAIL: RX timeout for data %02h",value);

                errors = errors + 1;

            end

            else begin

                got = rx_data;

                if (got !== value) begin

                    $display("FAIL: Sent=%02h Received=%02h",value, got);
                    errors = errors + 1;

                end

                else begin

                    $display("PASS: Sent=%02h Received=%02h",value, got);

                end

            end


            // Wait for TX DONE
            timeout_count = 0;

            while ((tx_done !== 1'b1) &&
                   (timeout_count < 1000)) begin

                @(negedge clk);
                timeout_count = timeout_count + 1;

            end

            if (tx_done !== 1'b1) begin

                $display("FAIL: TX DONE timeout");

                errors = errors + 1;

            end

        end

    endtask


    // TASK 3: RESET DURING TRANSMISSION


    task automatic reset_during_tx;

        begin

            $display("\n--- RESET DURING TRANSMISSION TEST ---");

            start_tx(8'hC3);

            // Allow transmission to progress
            repeat (5) @(negedge clk);

            if (!tx_busy) begin

                $display("FAIL: TX did not enter BUSY state");
                errors = errors + 1;

            end

            // Assert synchronous active-low reset
            rst_n = 0;

            repeat (2) @(negedge clk);

            // Check reset behavior
            if (tx_busy !== 1'b0 ||
                line !== 1'b1 ||
                tx_done !== 1'b0) begin

                $display("FAIL: TX reset behavior incorrect");
                errors = errors + 1;

            end

            else begin

                $display("PASS: TX reset during transmission");

            end

            // Release reset
            rst_n = 1;

            repeat (3) @(negedge clk);

            // Verify communication recovers
            send_and_check(8'h96);

        end

    endtask

    // TASK 4: BAD STOP BIT / FRAME ERROR

    task automatic force_bad_frame;

        integer k;

        begin

            $display("\n--- FRAME ERROR TEST ---");

            frame_err_seen = 0;

            // Start bit
            bad_line = 0;

            repeat (CLKS_PER_BIT)
                @(negedge clk);

            // Send 0x3C, LSB first
            for (k = 0; k < 8; k = k + 1) begin

                bad_line = (8'h3C >> k) & 1'b1;

                repeat (CLKS_PER_BIT)
                    @(negedge clk);

            end

            // Invalid stop bit
            bad_line = 0;

            repeat (CLKS_PER_BIT)
                @(negedge clk);

            // Return to idle
            bad_line = 1;

            repeat (CLKS_PER_BIT)
                @(negedge clk);

            if (frame_err_seen !== 1'b1) begin

                $display("FAIL: Frame error not detected");

                errors = errors + 1;

            end

            else begin

                $display("PASS: Frame error detected");

            end

        end

    endtask


    // MAIN TEST SEQUENCE

    initial begin

        $dumpfile("uart.vcd");
        $dumpvars(0, uart_tb);

        $display("\n================================");
        $display(" UART VERIFICATION STARTED");
        $display("================================");

        // RESET
        repeat (5) @(negedge clk);

        rst_n = 1;

        repeat (5) @(negedge clk);


        // TEST 1: DIRECTED DATA PATTERNS

        $display("\n--- DIRECTED DATA TEST ---");

        send_and_check(8'h55);
        send_and_check(8'hAA);
        send_and_check(8'h00);
        send_and_check(8'hFF);
        send_and_check(8'hA5);


        // TEST 2: RANDOM DATA

        $display("\n--- RANDOM DATA TEST ---");

        for (i = 0; i < 20; i = i + 1) begin

            send_and_check($urandom);

        end


        // TEST 3: BACK-TO-BACK TRANSMISSION

        $display("\n--- BACK-TO-BACK TEST ---");

        // No intentional idle-bit gap between frames.
        // Each next transfer starts as soon as TX is ready.

        send_and_check(8'h11);
        send_and_check(8'h22);
        send_and_check(8'h33);
        send_and_check(8'h44);
        send_and_check(8'h55);

        $display("Back-to-back sequence completed");


        // TEST 4: RESET DURING TRANSMISSION

        reset_during_tx();


        // TEST 5: FRAME ERROR DETECTION

        force_bad_frame();

        // FINAL RESULTS


        repeat (5) @(negedge clk);


        $display(" UART VERIFICATION SUMMARY");


        $display("Total errors       : %0d", errors);

        $display("Data coverage      : %0.2f%%", data_cov.get_coverage());

        $display("Frame coverage     : %0.2f%%",frame_cov.get_coverage() );

        if (errors == 0)
            $display("\nALL TESTS PASSED");
        else
            $display("\nVERIFICATION FAILED");

        $finish;

    end


    initial begin

        #2000000;

        $fatal(1, "GLOBAL TIMEOUT: Simulation did not complete");

    end

endmodule
