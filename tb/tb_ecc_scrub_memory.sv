`timescale 1ns/1ps

module tb_ecc_scrub_memory;

    localparam ADDR_WIDTH = 4;
    localparam DATA_WIDTH = 8;
    localparam CODE_WIDTH = 13;
    localparam DEPTH = (1<<ADDR_WIDTH);

    //adjust these for real times
    localparam SCRUB_INTERVAL_CYCLES = 10;
    localparam SCRUB_STARVE_LIMIT = 5;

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

    logic user_stall;
    logic scrub_active;
    logic scrub_done;
    logic uncorrectable_error_seen;
    logic [ADDR_WIDTH-1:0] last_uncorrectable_addr;

    //testbench helper signals
    logic [DATA_WIDTH-1:0] expected_data;
    int test_count;
    int error_count;
    bit stall_seen;

    ecc_scrub_memory
    #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DATA_WIDTH(DATA_WIDTH),
        .CODE_WIDTH(CODE_WIDTH),
        .DEPTH(DEPTH),
        .ENABLE_FAULT_INJECTION(1),
        .SCRUB_INTERVAL_CYCLES(SCRUB_INTERVAL_CYCLES),
        .SCRUB_STARVE_LIMIT(SCRUB_STARVE_LIMIT)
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
        .syndrome(syndrome),

        .user_stall(user_stall),

        .scrub_active(scrub_active),
        .scrub_done(scrub_done),
        .uncorrectable_error_seen(uncorrectable_error_seen),
        .last_uncorrectable_addr(last_uncorrectable_addr)
    );

    //clock 100 MHz
    always #5 clk = ~clk;

    task wait_no_stall;
    begin
        @(negedge clk);
        while(user_stall)
        begin
            @(negedge clk);
        end
    end
    endtask

    task write_word(input logic [ADDR_WIDTH-1:0] write_addr,input logic [DATA_WIDTH-1:0] data);
    begin
        wait_no_stall();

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

    task read_word(input logic [ADDR_WIDTH-1:0] read_addr);
    begin
        wait_no_stall();

        addr = read_addr;
        read_en = 1'b1;
        write_en = 1'b0;

        inject_single_fault = 1'b0;
        inject_double_fault = 1'b0;
        fault_addr = '0;
        fault_bit_1 = '0;
        fault_bit_2 = '0;

        @(posedge clk);
        @(negedge clk);
        read_en = 1'b0;
        @(posedge clk);
        @(negedge clk);
    end
    endtask

    task inject_single(input logic [ADDR_WIDTH-1:0] target_addr,input logic [3:0] bit_pos);
    begin
        wait_no_stall();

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
        fault_bit_2 = '0;
    end
    endtask

    task inject_double(input logic [ADDR_WIDTH-1:0] target_addr,input logic [3:0] bit_pos_1,input logic [3:0] bit_pos_2);
    begin
        wait_no_stall();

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

    //go through one whole pass through DEPTH
    task wait_for_scrub_done_once;
    begin
        while(scrub_done)
        begin
            @(posedge clk);
        end

        while(!scrub_done)
        begin
            @(posedge clk);
        end
        @(negedge clk);
    end
    endtask

    task wait_for_scrub_passes(input int num_passes);
    begin
        for(int i = 0;i<num_passes;i++)
        begin
            wait_for_scrub_done_once();
        end
    end
    endtask

    initial
    begin
        $dumpfile("sim/ecc_scrub_memory.vcd");
        $dumpvars(0,tb_ecc_scrub_memory);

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
        stall_seen = 1'b0;

        //Test 1: Reset
        repeat(2) @(posedge clk);
        @(negedge clk);

        if(read_data!==8'h00||single_error!==1'b0||double_error!==1'b0||syndrome!==4'b0000||uncorrectable_error_seen!==1'b0)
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
        @(negedge clk);

        //Test 2: Clean write/read
        expected_data = 8'hA5;
        write_word(4'd0,8'hA5);
        read_word(4'd0);

        if(read_data!==expected_data||single_error!==1'b0||double_error!==1'b0||syndrome!==4'b0000)
        begin
            $display("ERROR: clean W/R failed. Expected=%h Got=%h single=%b double=%b syndrome=%b",
                     expected_data,read_data,single_error,double_error,syndrome);
            error_count++;
        end
        else
        begin
            $display("PASS: clean write/read test");
            test_count++;
        end

        //Test 3: Scrubber repairs persistent single bit fault
        expected_data = 8'h3C;
        write_word(4'd1,8'h3C);
        inject_single(4'd1,4'd5);

        //wait enough for scrubber to scan and repair address 1
        wait_for_scrub_passes(2);

        read_word(4'd1);

        if(read_data!==expected_data||single_error!==1'b0||double_error!==1'b0||syndrome!==4'b0000)
        begin
            $display("ERROR: scrubber single-bit repair failed. Expected=%h Got=%h single=%b double=%b syndrome=%b",
                     expected_data,read_data,single_error,double_error,syndrome);
            error_count++;
        end
        else
        begin
            $display("PASS: scrubber repaired persistent single-bit fault");
            test_count++;
        end

        //Test 4: Scrubber flags persistent double bit fault and does not repair it
        expected_data = 8'h5A;
        write_word(4'd2, 8'h5A);
        inject_double(4'd2, 4'd2, 4'd7);

        //wait enough for scrubber to scan and flag address 2
        wait_for_scrub_passes(2);

        read_word(4'd2);

        if(uncorrectable_error_seen!==1'b1||last_uncorrectable_addr!==4'd2)
        begin
            $display("ERROR: scrubber did not log uncorrectable address correctly. seen=%b addr=%0d",
                     uncorrectable_error_seen,last_uncorrectable_addr);
            error_count++;
        end
        else if(single_error!==1'b0||double_error!==1'b1)
        begin
            $display("ERROR: persistent double-bit fault was not still detected. read_data=%h single=%b double=%b syndrome=%b",
                     read_data,single_error,double_error,syndrome);
            error_count++;
        end
        else
        begin
            $display("PASS: scrubber flagged persistent double-bit fault and skipped repair");
            test_count++;
        end

        //Test 5: User traffic has priority at first, but starvation eventually stalls user for scrubber
        stall_seen = 1'b0;

        @(negedge clk);
        addr = 4'd0;
        read_en = 1'b1;
        write_en = 1'b0;
        inject_single_fault = 1'b0;
        inject_double_fault = 1'b0;

        for(int i = 0;i<80;i++)
        begin
            @(posedge clk);
            #1;

            if(user_stall)
            begin
                stall_seen = 1'b1;
            end

            @(negedge clk);
        end

        read_en = 1'b0;

        if(!stall_seen)
        begin
            $display("ERROR: starvation test failed. user_stall never asserted under continuous user traffic");
            error_count++;
        end
        else
        begin
            $display("PASS: starvation test showed scrubber eventually stalls user");
            test_count++;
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
