`timescale 1ns/1ps

module tb_ecc_fault_memory;

    localparam ADDR_WIDTH = 4;
    localparam DATA_WIDTH = 8;
    localparam CODE_WIDTH = 13;
    localparam DEPTH = (1<<ADDR_WIDTH);

    //DUT inputs
    logic clk;
    logic reset;
    logic write_en;
    logic read_en;
    logic [ADDR_WIDTH-1:0] addr;
    logic [DATA_WIDTH-1:0] write_data;

    //fault injection inputs
    logic inject_single_fault;
    logic inject_double_fault;
    logic [ADDR_WIDTH-1:0] fault_addr;
    logic [3:0] fault_bit_1;
    logic [3:0] fault_bit_2;

    //DUT outputs
    logic [DATA_WIDTH-1:0] read_data;
    logic single_error;
    logic double_error;
    logic [3:0] syndrome;

    //testbench helper signals
    logic [DATA_WIDTH-1:0] expected_data;
    int test_count;
    int error_count;
    int errors_before_test;

    ecc_fault_memory
    #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH),
        .CODE_WIDTH(CODE_WIDTH),
        .DEPTH(DEPTH)
    )
    dut
    (
        .clk(clk),
        .reset(reset),
        .write_en(write_en),
        .read_en(read_en),
        .addr(addr),
        .write_data(write_data),
        .inject_single_fault(inject_single_fault),
        .inject_double_fault(inject_double_fault),
        .fault_addr(fault_addr),
        .fault_bit_1(fault_bit_1),
        .fault_bit_2(fault_bit_2),
        .read_data(read_data),
        .single_error(single_error),
        .double_error(double_error),
        .syndrome(syndrome)
    );

    //clock 100 MHz
    always #5 clk=~clk;


    //writing data to write_addr
    task write_word(input logic [ADDR_WIDTH-1:0] write_addr,input logic [DATA_WIDTH-1:0] data);
    begin
        @(negedge clk);
        addr = write_addr;
        write_data = data;
        write_en = 1'b1;
        read_en = 1'b0;
        inject_single_fault = 1'b0;
        inject_double_fault = 1'b0;
        fault_addr = '0;
        fault_bit_1 = '0;
        fault_bit_2 = '0;

        @(posedge clk);

        @(negedge clk);
        write_en = 1'b0;
    end
    endtask

    //injecting single fault
    task inject_single(input logic [ADDR_WIDTH-1:0] target_addr, input logic [3:0] bit_pos);
    begin
        @(negedge clk);
        fault_addr = target_addr;
        fault_bit_1 = bit_pos;
        fault_bit_2 = '0;
        inject_single_fault = 1'b1;
        inject_double_fault = 1'b0;
        write_en = 1'b0;
        read_en = 1'b0;

        @(posedge clk);

        @(negedge clk);
        inject_single_fault = 1'b0;
        fault_addr = '0;
        fault_bit_1 = '0;
    end
    endtask

//injecting double fault
    task inject_double(input logic [ADDR_WIDTH-1:0] target_addr,input logic [3:0] bit_pos_1,input logic [3:0] bit_pos_2);
    begin
        @(negedge clk);
        fault_addr = target_addr;
        fault_bit_1 = bit_pos_1;
        fault_bit_2 = bit_pos_2;
        inject_single_fault = 1'b0;
        inject_double_fault = 1'b1;
        write_en = 1'b0;
        read_en = 1'b0;

        @(posedge clk);
        @(negedge clk);
        inject_double_fault = 1'b0;
        fault_addr = '0;
        fault_bit_1 = '0;
        fault_bit_2 = '0;
    end
    endtask

    // reading a word from read_addr
    task read_word(input logic [ADDR_WIDTH-1:0] read_addr);
    begin
        @(negedge clk);
        addr = read_addr;
        read_en = 1'b1;
        write_en = 1'b0;
        inject_single_fault = 1'b0;
        inject_double_fault = 1'b0;

        @(posedge clk);
        @(negedge clk);
        read_en = 1'b0;
        @(posedge clk);
        #1;
    end
    endtask

    initial
    begin
        $dumpfile("sim/ecc_fault_memory.vcd");
        $dumpvars(0,tb_ecc_fault_memory);

        clk = 1'b0;
        reset = 1'b1;
        write_en = 1'b0;
        read_en = 1'b0;
        addr = '0;
        write_data = '0;
        inject_single_fault = 1'b0;
        inject_double_fault = 1'b0;
        fault_addr = '0;
        fault_bit_1 = '0;
        fault_bit_2 = '0;
        expected_data = '0;
        test_count = 0;
        error_count = 0;
        errors_before_test = 0;

        //Test 1: Reset
        repeat(2) @(posedge clk);
        #1;

        if(read_data!==8'h00||single_error!==1'b0||double_error!==1'b0||syndrome!==4'b0000)
        begin
            $display("ERROR: reset test failed");
            error_count++;
        end
        else
        begin
            $display("PASS: reset test");
            test_count++;
        end

        @(negedge clk);
        reset = 1'b0;
        @(posedge clk);
        #1;

        //Test 2: clean single address write/read
        expected_data = 8'hA5;
        write_word(4'd0, 8'hA5);
        read_word(4'd0);

        if(read_data!==expected_data||single_error!==1'b0||double_error!==1'b0||syndrome!==4'b0000)
        begin
            $display("ERROR: clean W/R failed. Expected=%h Got=%h single=%b double=%b syndrome=%b",
                     expected_data,read_data,single_error,double_error,syndrome);
            error_count++;
        end
        else
        begin
            $display("PASS: clean single address W/R test");
            test_count++;
        end

        //Test 3: Persistent single bit fault correction
        expected_data = 8'h3C;
        write_word(4'd1,8'h3C);
        inject_single(4'd1,4'd5);
        read_word(4'd1);

        if(read_data!==expected_data||single_error!==1'b1||double_error!==1'b0||syndrome!==4'd5)
        begin
            $display("ERROR: persistent single bit fault test failed. Expected=%h Got=%h single=%b double=%b syndrome=%b",
                     expected_data,read_data,single_error,double_error,syndrome);
            error_count++;
        end
        else
        begin
            $display("PASS: persistent single bit fault correction test");
            test_count++;
        end

        //Test 4: Persistent overall parity bit fault
        expected_data = 8'hC7;
        write_word(4'd2,8'hC7);
        inject_single(4'd2,4'd0);
        read_word(4'd2);

        if(read_data!==expected_data||single_error!==1'b1||double_error!==1'b0||syndrome!==4'd0)
        begin
            $display("ERROR: persistent overall parity bit fault test failed. Expected=%h Got=%h single=%b double=%b syndrome=%b",
                     expected_data,read_data,single_error,double_error,syndrome);
            error_count++;
        end
        else
        begin
            $display("PASS: persistent overall parity bit fault test");
            test_count++;
        end
        //Test 5: Persistent double bit fault detection
        expected_data = 8'h5A;
        write_word(4'd3,8'h5A);
        inject_double(4'd3,4'd2,4'd7);
        read_word(4'd3);

        if(single_error!==1'b0||double_error!==1'b1)
        begin
            $display("ERROR: persistent double bit fault detection failed. Got read_data=%h single=%b double=%b syndrome=%b",
                     read_data,single_error,double_error,syndrome);
            error_count++;
        end
        else
        begin
            $display("PASS: persistent double bit fault detection test");
            test_count++;
        end

        //Test 6: Multiple clean address write/read, use predictable write data for testing
        errors_before_test = error_count;

        for(int i=0;i<DEPTH;i++)
        begin
            write_word(i[ADDR_WIDTH-1:0],8'h10+i);
        end
        for(int i=0;i<DEPTH;i++)
        begin
            //for testing
            expected_data = 8'h10+i;
            read_word(i[ADDR_WIDTH-1:0]);

            if(read_data!==expected_data||single_error!==1'b0||double_error!==1'b0||syndrome!==4'b0000)
            begin
                $display("ERROR: multiple clean W/R failed at addr %0d. Expected=%h Got=%h single=%b double=%b syndrome=%b",
                         i,expected_data,read_data,single_error,double_error,syndrome);
                error_count++;
            end
            else
            begin
                test_count++;
            end
        end

        if(error_count==errors_before_test)
        begin
            $display("PASS: multiple clean address W/R test");
        end

        if(error_count==0)
        begin
            $display("ALL TESTS PASSED: %0d tests",test_count);
        end
        else
        begin
            $display("TESTS FAILED: %0d errors out of %0d checks",error_count,test_count+error_count);
        end

        $finish;
    end

endmodule