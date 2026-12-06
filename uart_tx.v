// =============================================================================
// uart_tx.v
// Simple 8N1 UART transmitter. Pulse data_valid for one cycle with data_in
// held stable to send a byte; busy stays high until the frame (start + 8
// data bits + stop) has been fully shifted out.
// =============================================================================

module uart_tx #(
    parameter CLK_FREQ  = 50_000_000,
    parameter BAUD_RATE = 115_200
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] data_in,
    input  wire       data_valid,  // pulse to start sending data_in

    output reg        tx,
    output reg        busy
);

    localparam CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;

    localparam S_IDLE  = 2'b00;
    localparam S_START = 2'b01;
    localparam S_DATA  = 2'b10;
    localparam S_STOP  = 2'b11;

    reg [1:0]  state;
    reg [15:0] clk_count;
    reg [2:0]  bit_index;
    reg [7:0]  tx_shift;

    always @(posedge clk) begin
        if (!rst_n) begin
            state     <= S_IDLE;
            tx        <= 1'b1;      // idle line is high
            busy      <= 1'b0;
            clk_count <= 0;
            bit_index <= 0;
        end else begin
            case (state)
                S_IDLE: begin
                    tx <= 1'b1;
                    if (data_valid) begin
                        tx_shift  <= data_in;
                        busy      <= 1'b1;
                        clk_count <= 0;
                        state     <= S_START;
                    end else begin
                        busy <= 1'b0;
                    end
                end

                S_START: begin
                    tx <= 1'b0; // start bit
                    if (clk_count < CLKS_PER_BIT - 1) begin
                        clk_count <= clk_count + 1'b1;
                    end else begin
                        clk_count <= 0;
                        bit_index <= 0;
                        state     <= S_DATA;
                    end
                end

                S_DATA: begin
                    tx <= tx_shift[bit_index];
                    if (clk_count < CLKS_PER_BIT - 1) begin
                        clk_count <= clk_count + 1'b1;
                    end else begin
                        clk_count <= 0;
                        if (bit_index < 7) begin
                            bit_index <= bit_index + 1'b1;
                        end else begin
                            state <= S_STOP;
                        end
                    end
                end

                S_STOP: begin
                    tx <= 1'b1; // stop bit
                    if (clk_count < CLKS_PER_BIT - 1) begin
                        clk_count <= clk_count + 1'b1;
                    end else begin
                        clk_count <= 0;
                        busy      <= 1'b0;
                        state     <= S_IDLE;
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
