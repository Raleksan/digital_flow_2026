`timescale 1ps/1ps
module processing_unit_tb;
    // Numeric opcodes keep the gate-level runs independent of the RTL package.
    localparam logic [1:0] SUM = 0, SUB = 1, XOR = 2, MUL = 3;
    localparam time PERIOD = 10ns;
    localparam time OFFSET = 2ns;  // lab4 set_input_delay -max

    logic clk = 0, rst_n = 0, valid_in = 0;
    logic [15:0] data_a = 0, data_b = 0;
    logic [1:0] operation = SUM;
    wire valid_out;
    wire [31:0] result;

    processing_unit dut (
        .clk(clk), .rst_n(rst_n), .valid_in(valid_in),
        .data_a(data_a), .data_b(data_b), .operation(operation),
        .valid_out(valid_out), .result(result)
    );

`ifdef SDF_FILE
    initial begin
        $display("Annotating %s on processing_unit_tb.dut (%s)", `SDF_FILE, `SDF_MTM);
        $sdf_annotate(`SDF_FILE, processing_unit_tb.dut, "", "sdf.log", `SDF_MTM);
    end
`endif

    always #(PERIOD / 2) clk = ~clk;

    integer samples, transition_log;
    int unsigned checks = 0, failures = 0;
    logic [31:0] expected = 0;
    logic expected_valid;
    time capture_ps, rise_ps;
    bit measuring = 0;
    int unsigned changes = 0;

    // Arm before the clock edge to include a zero-delay transition in RTL.
    always @(result[6]) begin
        if (measuring) begin
            changes++;
            if (result[6] === 1'b1) rise_ps = $time;
        end
    end

    function automatic logic [31:0] evaluate(
        input logic [1:0] op, input logic [15:0] a, b
    );
        logic [31:0] x, y;
        x = {16'b0, a};
        y = {16'b0, b};
        case (op)
            SUM: evaluate = x + y;
            SUB: evaluate = x - y;
            XOR: evaluate = x ^ y;
            MUL: evaluate = x * y;
            default: evaluate = 'x;
        endcase
    endfunction

    // Deterministic operands, independent of the simulator and of DUT hierarchy.
    function automatic bit [31:0] next_word(input bit [31:0] state);
        state ^= state << 13;
        state ^= state >> 17;
        state ^= state << 5;
        return state;
    endfunction

    // Called 2 ns after the launch edge. Sample 2 ns after the capture edge,
    // before driving the next vector. Hold and reset are checked even if !valid.
    task automatic cycle(input bit reset_n, en, input logic [1:0] op,
                         input logic [15:0] a, b);
        rst_n = reset_n;
        valid_in = en;
        operation = op;
        data_a = a;
        data_b = b;
        expected_valid = reset_n && en;
        if (!reset_n) expected = 0;
        else if (en) expected = evaluate(op, a, b);

        @(posedge clk);
        capture_ps = $time;
        #OFFSET;
        checks++;
        $fdisplay(samples, "%0d,%0d,%0d,%b,%b,%0d,%04h,%04h,%b,%08h,%b,%08h",
                  checks, capture_ps, $time, rst_n, valid_in, operation, data_a, data_b,
                  expected_valid, expected, valid_out, result);
        if ({valid_out, result} !== {expected_valid, expected}) begin
            failures++;
            $display("[FAIL] check=%0d time_ps=%0d expected=%b:%h actual=%b:%h",
                     checks, $time, expected_valid, expected, valid_out, result);
        end
    endtask

    initial begin : stimulus
        bit [31:0] state;
        bit en;
        state = 32'h6042_1301;
        samples = $fopen("samples.csv", "w");
        transition_log = $fopen("transition.csv", "w");
        if (!samples || !transition_log) $fatal(1, "Cannot create result files");
        $fdisplay(samples, "id,clk_ps,sample_ps,rst_n,valid_in,op,a,b,exp_valid,exp_result,valid_out,result");
        $fdisplay(transition_log, "clk_ps,rise_ps,delay_ps");
        $dumpfile("waves.vcd");
        $dumpvars(0, clk, rst_n, valid_in, operation, data_a, data_b, valid_out, result);

        repeat (9) @(posedge clk);
        #OFFSET;
        cycle(0, 0, SUM, 0, 0);  // Tenth rising edge, still in reset.
        measuring = 1;
        cycle(1, 1, SUM, 16'h003f, 1);  // result[6] rises after clk at 105 ns.
        measuring = 0;
        if (changes == 1 && rise_ps >= capture_ps && result[6] === 1'b1) begin
            $fdisplay(transition_log, "%0d,%0d,%0d", capture_ps, rise_ps, rise_ps-capture_ps);
            $display("[EDGE] result[6] 0->1 clk_ps=%0d rise_ps=%0d delay_ps=%0d",
                     capture_ps, rise_ps, rise_ps-capture_ps);
        end else begin
            failures++;
            $display("[FAIL] No clean result[6] transition, changes=%0d", changes);
        end

        cycle(1, 0, MUL, '1, '1);  // valid_out drops, result holds.
        cycle(1, 1, SUM, '1, 1);
        cycle(1, 1, SUB, 0, 1);
        cycle(1, 1, XOR, 16'ha55a, 16'h5aa5);
        cycle(1, 1, MUL, '1, '1);

        // Lab 1 scenario: 100 transactions per operation, including invalid inputs.
        for (int op = 0; op < 4; op++) begin
            repeat (100) begin
                state = next_word(state);
                en = state[0];
                state = next_word(state);
                cycle(1, en, op[1:0], state[31:16], state[15:0]);
            end
        end
        cycle(0, 1, MUL, '1, '1);  // Reset has priority over valid_in.
        cycle(1, 0, SUB, 5, 3);
        $fclose(samples);
        $fclose(transition_log);
        $display("[LAB6] checks=%0d failures=%0d", checks, failures);
`ifdef GUI
        $stop;
`endif
        if (failures != 0) $fatal(1, "Test failed");
        $finish;
    end
endmodule
