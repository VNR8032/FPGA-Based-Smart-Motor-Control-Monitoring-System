`timescale 1ns/1ps
// =============================================================================
// tb_uart_loopback.v
// Wires uart_tx's output directly into uart_rx's input and checks that a
// byte sent out comes back correctly and that busy/data_valid behave sanely.
// Run: iverilog -o sim tb_uart_loopback.v ../rtl/uart_tx.v ../rtl/uart_rx.v && vvp sim
// =============================================================================

module tb_uart_loopback;

    localparam CLK_FREQ  = 1_000_000;   // scaled down for a fast, short simulation
    localparam BAUD_RATE = 115_200;

    reg clk = 0;
    reg rst_n = 0;
    reg [7:0] tx_byte = 8'd0;
    reg tx_valid = 0;
    wire tx_line, tx_busy;
    wire [7:0] rx_byte;
    wire rx_valid;

    uart_tx #(.CLK_FREQ(CLK_FREQ), .BAUD_RATE(BAUD_RATE)) u_tx (
        .clk(clk), .rst_n(rst_n),
        .data_in(tx_byte), .data_valid(tx_valid),
        .tx(tx_line), .busy(tx_busy)
    );

    uart_rx #(.CLK_FREQ(CLK_FREQ), .BAUD_RATE(BAUD_RATE)) u_rx (
        .clk(clk), .rst_n(rst_n),
        .rx(tx_line),
        .data_out(rx_byte), .data_valid(rx_valid)
    );

    always #500 clk = ~clk; // 1MHz

    task send_and_check(input [7:0] value);
        begin
            @(posedge clk);
            tx_byte  = value;
            tx_valid = 1;
            @(posedge clk);
            tx_valid = 0;

            wait (rx_valid == 1'b1);
            if (rx_byte !== value) begin
                $display("FAIL: sent 8'h%02h, received 8'h%02h", value, rx_byte);
                $finish;
            end
            $display("OK: sent 8'h%02h, received 8'h%02h", value, rx_byte);

            wait (tx_busy == 1'b0);
        end
    endtask

    initial begin
        $dumpfile("tb_uart_loopback.vcd");
        $dumpvars(0, tb_uart_loopback);

        rst_n = 0;
        repeat (4) @(posedge clk);
        rst_n = 1;
        repeat (2) @(posedge clk);

        send_and_check(8'h55);
        send_and_check(8'hAA);
        send_and_check(8'h00);
        send_and_check(8'hFF);

        $display("PASS: all uart_tx/uart_rx loopback checks passed");
        $finish;
    end

endmodule
