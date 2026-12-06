// =============================================================================
// uart_rx.v
// Simple 8N1 UART receiver. Oversamples the line at BAUD_TICK (derived from
// CLK_FREQ / BAUD_RATE) and samples each bit at the middle of its period.
// =============================================================================

module uart_rx #(
    parameter CLK_FREQ  = 50_000_000,
    parameter BAUD_RATE = 115_200
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rx,          // serial line in

    output reg  [7:0] data_out,
    output reg        data_valid   // one-cycle pulse when a byte is ready
);

    localparam CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;

    localparam S_IDLE  = 2'b00;
    localparam S_START = 2'b01;
    localparam S_DATA  = 2'b10;
    localparam S_STOP  = 2'b11;

    reg [1:0]  state;
    reg [15:0] clk_count;
    reg [2:0]  bit_index;
    reg [7:0]  rx_shift;
    reg        rx_sync_0, rx_sync_1;   // 2-flop synchronizer for the async rx pin

    always @(posedge clk) begin
        rx_sync_0 <= rx;
        rx_sync_1 <= rx_sync_0;
    end

    always @(posedge clk) begin
        if (!rst_n) begin
            state      <= S_IDLE;
            clk_count  <= 0;
            bit_index  <= 0;
            data_valid <= 1'b0;
            data_out   <= 8'b0;
        end else begin
            data_valid <= 1'b0; // default; pulses high for exactly one cycle below

            case (state)
                S_IDLE: begin
                    clk_count <= 0;
                    bit_index <= 0;
                    if (rx_sync_1 == 1'b0)      // start bit detected (line goes low)
                        state <= S_START;
                end

                S_START: begin
                    // Wait to the middle of the start bit to confirm it's real
                    if (clk_count == (CLKS_PER_BIT / 2)) begin
                        clk_count <= 0;
                        state <= rx_sync_1 == 1'b0 ? S_DATA : S_IDLE;
                    end else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                S_DATA: begin
                    if (clk_count < CLKS_PER_BIT - 1) begin
                        clk_count <= clk_count + 1'b1;
                    end else begin
                        clk_count <= 0;
                        rx_shift[bit_index] <= rx_sync_1;
                        if (bit_index < 7) begin
                            bit_index <= bit_index + 1'b1;
                        end else begin
                            bit_index <= 0;
                            state <= S_STOP;
                        end
                    end
                end

                S_STOP: begin
                    if (clk_count < CLKS_PER_BIT - 1) begin
                        clk_count <= clk_count + 1'b1;
                    end else begin
                        data_out   <= rx_shift;
                        data_valid <= 1'b1;
                        clk_count  <= 0;
                        state      <= S_IDLE;
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
