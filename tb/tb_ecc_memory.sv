`timescale 1ns/1ps

module tb_ecc_memory;

    localparam ADDR_WIDTH = 4;
    localparam DATA_WIDTH = 8;
    localparam CODE_WIDTH = 13;
    localparam DEPTH = (1<<ADDR_WIDTH);

    //inputs
    logic clk;
    logic reset;
    logic write_en;
    logic read_en;
    logic [ADDR_WIDTH-1:0] addr;
    logic [DATA_WIDTH-1:0] write_data;

    // outputs
    logic [DATA_WIDTH-1:0] read_data;
    logic single_error;
    logic double_error;
    logic [3:0] syndrome;

    //testbench helper signals
    logic [DATA_WIDTH-1:0] expected_data;
    int test_count;
    int error_count;
    int errors_before_test;

    ecc_memory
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
        .read_data(read_data),
        .single_error(single_error),
        .double_error(double_error),
        .syndrome(syndrome)
    );

    //clock 100 MHz
    always #5 clk = ~clk;

    initial
    begin
        $dumpfile("sim/ecc_memory.vcd");
        $dumpvars(0,tb_ecc_memory);

        clk = 1'b0;
        reset = 1'b1;
        write_en = 1'b0;
        read_en = 1'b0;
        addr = '0;
        write_data = '0;
        expected_data = '0;
        test_count = 0;
        error_count = 0;
        errors_before_test = 0;

        //Test 1: Reset
        repeat(2) @(posedge clk);
        @(negedge clk);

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

        //Test 2: Single address W/R
        @(negedge clk);
        addr = '0;
        write_data = 8'hA5;
        expected_data = 8'hA5;
        write_en = 1'b1;
        read_en = 1'b0;

        @(posedge clk);
        //Giving time before deasserting to prevent racing between the DUT and simulator
        @(negedge clk);
        write_en = 1'b0;

        @(negedge clk);
        addr = '0;
        read_en = 1'b1;
        write_en = 1'b0;

        @(posedge clk); //loads stored_codeword and sets read_pending
        @(negedge clk);
        read_en = 1'b0;

        @(posedge clk); //captures decoded result into read_data/status
        @(negedge clk);

        if(read_data!==expected_data||single_error!==1'b0||double_error!==1'b0||syndrome!==4'b0000)
        begin
            $display("ERROR: single address W/R test failed. Expected=%h Got=%h single=%b double=%b syndrome=%b",
                     expected_data,read_data,single_error,double_error,syndrome);
            error_count++;
        end
        else
        begin
            $display("PASS: single address W/R test");
            test_count++;
        end

        //Test 3: Multiple address write/read
        errors_before_test = error_count;

        //write all addresses first
        for(int i = 0; i<DEPTH;i++)
        begin
            @(negedge clk);
            addr = i[ADDR_WIDTH-1:0];
            //make it predictable pattern for testing
            write_data = 8'hA5+i;
            write_en = 1'b1;
            read_en = 1'b0;

            @(posedge clk);
        end

        @(negedge clk);
        write_en = 1'b0;
        read_en = 1'b0;

        //read all addresses back
        for(int i = 0;i<DEPTH;i++)
        begin
            @(negedge clk);
            addr = i[ADDR_WIDTH-1:0];
            expected_data = 8'hA5+i;
            read_en = 1'b1;
            write_en = 1'b0;

            // loads stored_codeword and sets read_pending
            @(posedge clk); 

            @(negedge clk);
            read_en = 1'b0;

            //captures decoded result into read_data and status bits
            @(posedge clk); 

            @(negedge clk); 

            if(read_data!==expected_data||single_error!==1'b0||double_error!==1'b0||syndrome!==4'b0000)
            begin
                $display("ERROR: multiple address W/R failed at addr %0d. Expected=%h Got=%h single=%b double=%b syndrome=%b",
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
            $display("PASS: multiple address W/R test");
        end

        //Test 4: Overwrite address

        //write first value
        @(negedge clk);
        addr = '0;
        write_data = 8'hA5;
        write_en = 1'b1;
        read_en = 1'b0;

        @(posedge clk);
        @(negedge clk);
        write_en = 1'b0;

        //overwrite same address with new value
        @(negedge clk);
        addr = '0;
        write_data = 8'h5A;
        expected_data = 8'h5A;
        write_en = 1'b1;
        read_en = 1'b0;

        @(posedge clk);
        
        @(negedge clk);
        write_en = 1'b0;

        //read overwritten address
        @(negedge clk);
        addr = '0;
        read_en = 1'b1;
        write_en = 1'b0;

        @(posedge clk); 
        @(negedge clk);
        read_en = 1'b0;
        @(posedge clk); 

        @(negedge clk); 

        if(read_data!==expected_data||single_error!==1'b0||double_error!==1'b0||syndrome!==4'b0000)
        begin
            $display("ERROR: overwrite address test failed. Expected=%h Got=%h single=%b double=%b syndrome=%b",
                     expected_data,read_data,single_error,double_error,syndrome);
            error_count++;
        end
        else
        begin
            $display("PASS: overwrite address test");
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