# UART-TX-RX-Design-And-Verification

UART Transmitter and Receiver Verification using Verilog and SystemVerilog | 8N1 Protocol | FSM-Based RTL Design | Self-Checking Testbench | SVA | Functional Coverage | Randomized Testing | Loopback Verification

RTL Design
1. FSM-based UART transmitter with IDLE, START, DATA, and STOP states.
2. Configurable baud-rate timing using CLKS_PER_BIT.
3. 8-bit data transmission with LSB-first ordering.
4. 8N1 UART communication protocol.
5. Active-low synchronous reset.
6. tx_busy status indication during transmission.
7. Single-cycle tx_done pulse after successful frame transmission.
8. UART receiver integration for end-to-end communication verification.
  
SystemVerilog Verification
1. Self-checking testbench for transmitter-receiver communication.
2. Directed testing using patterns such as 8'h55, 8'hAA, 8'h00, 8'hFF, and 8'hA5.
3. Randomized data testing with 20 random transactions.
4. Back-to-back transmission testing.
5. Reset-during-transmission testing.
6. Invalid stop-bit injection to verify frame error detection.
7. Automatic comparison of transmitted and received data.

   
Verification Methodology

A. Assertion-Based Verification (SVA)

Implemented six SystemVerilog assertions to check:
1. UART TX line remains HIGH during IDLE.
2. tx_done is a single-cycle pulse.
3. tx_done is asserted only when the transmitter is no longer busy.
4. rx_valid is a single-cycle pulse.
5. rx_valid and rx_frame_err are never asserted simultaneously.
6. rx_frame_err is a single-cycle pulse.

B. Functional Coverage

Implemented two covergroups to measure verification completeness.
1. uart_data_cg: Covers zero, all-one, alternating, walking-one, and other received data patterns.
2. uart_frame_cg: Covers valid and invalid frame detection.

C. Directed and Stress Testing

1. Directed data patterns: Verify different data combinations.
2. Random data: Validate multiple randomized transfers.
3. Back-to-back transmission: Verify consecutive UART frames.
4. Reset during transmission: Verify reset recovery.
5. Invalid stop bit: Verify frame error detection.
6. End-to-end loopback: Compare transmitted and received data.
