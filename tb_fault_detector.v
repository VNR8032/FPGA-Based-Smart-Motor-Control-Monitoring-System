`timescale 1ns/1ps
// =============================================================================
// tb_fault_detector.v
// Confirms a trip signal must hold for DEBOUNCE_CYCLES before it is reported,
// that a glitch shorter than that is ignored, and that fault_reason correctly
// identifies which input tripped.
// Run: iverilog -o sim tb_fault_detector.v ../rtl/fault_detector.v && vvp sim
// =============================================================================

module tb_fault_detector;

    localparam DEBOUNCE = 16;

    reg clk = 0;
    reg rst_n = 0;
    reg overcurrent_trip = 0;
    reg overtemp_trip = 0;
    reg vibration_trip = 0;

    wire fault_detected;
    wire [2:0] fault_reason;

    fault_detector #(.DEBOUNCE_CYCLES(DEBOUNCE)) dut (
        .clk(clk), .rst_n(rst_n),
        .overcurrent_trip(overcurrent_trip),
        .overtemp_trip(overtemp_trip),
        .vibration_trip(vibration_trip),
        .fault_detected(fault_detected),
        .fault_reason(fault_reason)
    );

    always #5 clk = ~clk;

    initial begin
        $dumpfile("tb_fault_detector.vcd");
        $dumpvars(0, tb_fault_detector);

        rst_n = 0;
        repeat (2) @(posedge clk);
        rst_n = 1;
        @(posedge clk);

        // Short glitch (shorter than DEBOUNCE) must NOT trip the fault
        overcurrent_trip = 1;
        repeat (DEBOUNCE - 4) @(posedge clk);
        overcurrent_trip = 0;
        repeat (4) @(posedge clk);
        if (fault_detected !== 1'b0) begin
            $display("FAIL: glitch shorter than debounce falsely tripped fault");
            $finish;
        end
        $display("OK: short glitch correctly ignored");

        // Sustained overcurrent -> must trip after DEBOUNCE cycles
        overcurrent_trip = 1;
        repeat (DEBOUNCE + 2) @(posedge clk);
        if (fault_detected !== 1'b1 || fault_reason[0] !== 1'b1) begin
            $display("FAIL: sustained overcurrent did not trip (fault_detected=%b reason=%b)",
                      fault_detected, fault_reason);
            $finish;
        end
        $display("OK: sustained overcurrent correctly latched, reason=%b", fault_reason);

        // Reset and check vibration path independently
        rst_n = 0; overcurrent_trip = 0;
        @(posedge clk);
        rst_n = 1;
        vibration_trip = 1;
        repeat (DEBOUNCE + 2) @(posedge clk);
        if (fault_detected !== 1'b1 || fault_reason !== 3'b100) begin
            $display("FAIL: vibration path incorrect (fault_detected=%b reason=%b)",
                      fault_detected, fault_reason);
            $finish;
        end
        $display("OK: vibration-only fault reason correctly encoded, reason=%b", fault_reason);

        $display("PASS: all fault_detector checks passed");
        $finish;
    end

endmodule
