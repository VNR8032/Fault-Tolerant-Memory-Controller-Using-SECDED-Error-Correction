`timescale 1ns/1ps

module tb_ecc_secded_8bit;

    //for reading certain cases for demo
    logic [3:0] demo_case;

    //encoder signals
    logic [7:0] data_in;
    logic [12:0] encoder_out;

    //middle signal for clean or faulted codeword
    logic [12:0] decoder_in;

    //decoder signals
    logic [7:0] data_out;
    logic single_error;
    logic double_error;
    logic [3:0] syndrome;

    //test variables
    int data_val;
    int bit_index;
    int bit_a;
    int bit_b;
    int test_count;

    ecc_encoder_8bit dut_encoder
    (
        .data_in(data_in),
        .encoder_out(encoder_out)
    );

    ecc_decoder_8bit dut_decoder
    (
        .decoder_in(decoder_in),
        .data_out(data_out),
        .single_error(single_error),
        .double_error(double_error),
        .syndrome(syndrome)
    );

    initial
    begin
        $dumpfile("sim/ecc_secded_8bit.vcd");
        $dumpvars(0,tb_ecc_secded_8bit);

        demo_case = 4'd0;
        test_count = 0;

        //Test 1: simple no error tests

        //Check for Uninitialized parity, Wrong default, Forgotten assignment
        data_in = 8'h00;
        #1;
        decoder_in = encoder_out;
        #10;

        if(data_out!==data_in || single_error!==1'b0 || double_error!==1'b0 || syndrome!==4'd0)
        begin
            $fatal(1,"No-error test failed for 8'h00: data_out=%h single=%b double=%b syndrome=%h",
                   data_out,single_error,double_error,syndrome);
        end
        test_count++;

        //Missing parity XOR logic
        data_in = 8'hFF;
        #1;
        decoder_in = encoder_out;
        #10;

        if(data_out!==data_in || single_error!==1'b0 || double_error!==1'b0 || syndrome!==4'd0)
        begin
            $fatal(1,"No-error test failed for 8'hFF: data_out=%h single=%b double=%b syndrome=%h",
                   data_out,single_error,double_error,syndrome);
        end
        test_count++;

        //random data 
        data_in = 8'hB6;
        #1;
        decoder_in = encoder_out;
        #10;

        if(data_out!==data_in || single_error!==1'b0 || double_error!==1'b0 || syndrome!==4'd0)
        begin
            $fatal(1,"No-error test failed for 8'hB6: data_out=%h single=%b double=%b syndrome=%h",
                   data_out,single_error,double_error,syndrome);
        end
        test_count++;

        //for catching bit order reversal, off by one mapping, or swapped neighboring bits.
        data_in = 8'h5A;
        #1;
        decoder_in = encoder_out;
        #10;

        if(data_out!==data_in || single_error!==1'b0 || double_error!==1'b0 || syndrome!==4'd0)
        begin
            $fatal(1,"No-error test failed for 8'h5A: data_out=%h single=%b double=%b syndrome=%h",
                   data_out,single_error,double_error,syndrome);
        end
        test_count++;

        //Test 2: all 256 data values with no error

        for(data_val = 0; data_val<256; data_val++)
        begin
            data_in = data_val[7:0];
            #1;

            decoder_in = encoder_out;
            #10;

            if(data_out!==data_in)
            begin
                $fatal(1,"All-values no-error data mismatch: data_in=%h data_out=%h",
                       data_in,data_out);
            end

            if(single_error!==1'b0)
            begin
                $fatal(1,"False single_error on clean codeword: data_in=%h syndrome=%h",
                       data_in,syndrome);
            end

            if(double_error!==1'b0)
            begin
                $fatal(1,"False double_error on clean codeword: data_in=%h syndrome=%h",
                       data_in,syndrome);
            end

            if(syndrome!==4'd0)
            begin
                $fatal(1,"False syndrome on clean codeword: data_in=%h syndrome=%h",
                       data_in,syndrome);
            end

            test_count++;
        end

        //Test 3: every single bit error for every data value
        //bit 0 = P0 overall parity bit
        //bits 1-12 our normal Hamming positions

        for(data_val = 0; data_val<256; data_val++)
        begin
            data_in = data_val[7:0];
            #1;

            for(bit_index = 0; bit_index<13; bit_index++)
            begin
                decoder_in = encoder_out^(13'b1<<bit_index);
                #10;

                if(data_out!==data_in)
                begin
                    $fatal(1,"Single-bit correction failed: data_in=%h bit_index=%0d data_out=%h syndrome=%h",
                           data_in,bit_index,data_out,syndrome);
                end

                if(single_error!==1'b1)
                begin
                    $fatal(1,"single_error not set for single-bit fault: data_in=%h bit_index=%0d syndrome=%h",
                           data_in,bit_index,syndrome);
                end

                if(double_error!==1'b0)
                begin
                    $fatal(1,"False double_error for single-bit fault: data_in=%h bit_index=%0d syndrome=%h",
                           data_in,bit_index,syndrome);
                end

                if(bit_index==0)
                begin
                    if(syndrome!==4'd0)
                    begin
                        $fatal(1,"P0-only fault should give syndrome 0: data_in=%h syndrome=%h",
                               data_in,syndrome);
                    end
                end
                else
                begin
                    if(syndrome!==bit_index[3:0])
                    begin
                        $fatal(1,"Wrong syndrome: data_in=%h bit_index=%0d syndrome=%h",
                               data_in,bit_index,syndrome);
                    end
                end

                test_count++;
            end
        end

        //Test 4: selected double bit errors
        //SECDED detects double bit errors but does not correct them.
        //So do not check data_out here

        data_in = 8'hB6;
        #1;
        decoder_in = encoder_out^(13'b1<<3)^(13'b1<<7);
        #10;

        if(single_error!==1'b0 || double_error!==1'b1)
        begin
            $fatal(1,"Selected double-bit test failed: data_in=%h single=%b double=%b syndrome=%h",
                   data_in,single_error,double_error,syndrome);
        end
        test_count++;

        data_in = 8'h5A;
        #1;
        decoder_in = encoder_out^(13'b1<<0)^(13'b1<<12);
        #10;

        if(single_error!==1'b0 || double_error!==1'b1)
        begin
            $fatal(1,"Selected double-bit test with P0 failed: data_in=%h single=%b double=%b syndrome=%h",
                   data_in,single_error,double_error,syndrome);
        end
        test_count++;

        data_in = 8'h00;
        #1;
        decoder_in = encoder_out^(13'b1<<1)^(13'b1<<2);
        #10;

        if(single_error!==1'b0 || double_error!==1'b1)
        begin
            $fatal(1,"Selected double-bit test failed for 8'h00: single=%b double=%b syndrome=%h",
                   single_error,double_error,syndrome);
        end
        test_count++;

        data_in = 8'hFF;
        #1;
        decoder_in = encoder_out^(13'b1<<8)^(13'b1<<11);
        #10;

        if(single_error!==1'b0 || double_error!==1'b1)
        begin
            $fatal(1,"Selected double-bit test failed for 8'hFF: single=%b double=%b syndrome=%h",
                   single_error,double_error,syndrome);
        end
        test_count++;

        //Test 5: all double bit errors for one selected value
        //Depends mostly on bit positions and not data value

        data_in = 8'hA5;
        #1;

        for(bit_a = 0; bit_a<13; bit_a++)
        begin
            for(bit_b = bit_a+1; bit_b<13; bit_b++)
            begin
                decoder_in = encoder_out^(13'b1<<bit_a)^(13'b1<<bit_b);
                #10;

                if(single_error!==1'b0)
                begin
                    $fatal(1,"False single_error on double-bit fault: bit_a=%0d bit_b=%0d syndrome=%h",
                           bit_a,bit_b,syndrome);
                end

                if(double_error!==1'b1)
                begin
                    $fatal(1,"double_error not set on double-bit fault: bit_a=%0d bit_b=%0d syndrome=%h",
                           bit_a,bit_b,syndrome);
                end

                test_count++;
            end
        end

        $display("All SECDED encoder/decoder tests passed.");
        $display("Total tests run: %0d",test_count);

        //Demo waveform cases//
        //clean case no errors
        demo_case = 4'd1; 
        data_in = 8'hB6;
        #1;
        decoder_in = encoder_out;
        #20;

        //single bit correction
        demo_case = 4'd2; 
        data_in = 8'hB6;
        #1;
        decoder_in = encoder_out^(13'b1<<7);
        #20;

        //P0 fault
        demo_case = 4'd3; 
        data_in = 8'hB6;
        #1;
        decoder_in = encoder_out^(13'b1<<0);
        #20;

        //double bit detection
        demo_case = 4'd4; 
        data_in = 8'hB6;
        #1;
        decoder_in = encoder_out^(13'b1<<3)^(13'b1<<7);
        #20;

        $finish;
    end

endmodule