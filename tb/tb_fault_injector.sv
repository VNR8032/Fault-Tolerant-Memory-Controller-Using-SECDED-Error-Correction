`timescale 1ns/1ps

module tb_fault_injector;

    localparam CODE_WIDTH = 13;
    localparam NUM_TESTS = 4;

    // inputs
    logic [CODE_WIDTH-1:0] codeword_in;
    logic inject_single_fault;
    logic inject_double_fault;
    logic [3:0] fault_bit_1;
    logic [3:0] fault_bit_2;

    //output
    logic [CODE_WIDTH-1:0] codeword_out;

    //testbench helpers
    logic [CODE_WIDTH-1:0] expected_codeword;
    int error_count;

    fault_injector
    #(
        .CODE_WIDTH(CODE_WIDTH)
    )
    dut
    (
        .codeword_in(codeword_in),
        .inject_single_fault(inject_single_fault),
        .inject_double_fault(inject_double_fault),
        .fault_bit_1(fault_bit_1),
        .fault_bit_2(fault_bit_2),
        .codeword_out(codeword_out)
    );

    initial
    begin
        $dumpfile("sim/fault_injector.vcd");
        $dumpvars(0,tb_fault_injector);

        error_count = 0;

        //Test 1: No fault injection
        codeword_in = 13'h0A5;
        expected_codeword = codeword_in;
        inject_single_fault = 1'b0;
        inject_double_fault = 1'b0;
        fault_bit_1 = '0;
        fault_bit_2 = '0;

        #1;

        if(codeword_out!==expected_codeword)
        begin
            $display("ERROR: no fault test failed. Expected=%h Got=%h",
                     expected_codeword,codeword_out);
            error_count++;
        end
        else
        begin
            $display("PASS: no fault test");
        end

        //Test 2:Single bit fault
        codeword_in = 13'h05A;
        expected_codeword = codeword_in;
        inject_single_fault = 1'b1;
        inject_double_fault = 1'b0;
        fault_bit_1 = 4'd7;
        fault_bit_2 = '0;

        expected_codeword[fault_bit_1] = ~expected_codeword[fault_bit_1];

        #1;

        if(codeword_out!==expected_codeword)
        begin
            $display("ERROR: single-bit fault test failed. Expected=%h Got=%h",
                     expected_codeword,codeword_out);
            error_count++;
        end
        else
        begin
            $display("PASS: single-bit fault test");
        end

        //Test 3: Another single bit fault
        codeword_in = 13'h155;
        expected_codeword = codeword_in;
        inject_single_fault = 1'b1;
        inject_double_fault = 1'b0;
        fault_bit_1 = 4'd12;
        fault_bit_2 = '0;

        expected_codeword[fault_bit_1] = ~expected_codeword[fault_bit_1];

        #1;

        if(codeword_out!==expected_codeword)
        begin
            $display("ERROR: different single-bit fault test failed. Expected=%h Got=%h",
                     expected_codeword,codeword_out);
            error_count++;
        end
        else
        begin
            $display("PASS: different single-bit fault test");
        end

        //Test 4: Double bit fault
        codeword_in = 13'h0F6;
        expected_codeword = codeword_in;
        inject_single_fault = 1'b0;
        inject_double_fault = 1'b1;
        fault_bit_1 = 4'd6;
        fault_bit_2 = 4'd0;

        expected_codeword[fault_bit_1] = ~expected_codeword[fault_bit_1];
        expected_codeword[fault_bit_2] = ~expected_codeword[fault_bit_2];

        #1;

        if(codeword_out!==expected_codeword)
        begin
            $display("ERROR: double-bit fault test failed. Expected=%h Got=%h",
                     expected_codeword,codeword_out);
            error_count++;
        end
        else
        begin
            $display("PASS: double-bit fault test");
        end

        if(error_count==0)
        begin
            $display("ALL TESTS PASSED: %0d tests",NUM_TESTS);
        end
        else
        begin
            $display("TESTS FAILED: %0d errors out of %0d checks",error_count,NUM_TESTS);
        end

        $finish;
    end

endmodule