module ecc_scrub_memory
#(
    parameter ADDR_WIDTH = 4,
    parameter DATA_WIDTH = 8,
    parameter CODE_WIDTH = 13,
    parameter DEPTH = (1<<ADDR_WIDTH),

    //set to 1 for verification, set to 0 for final product
    parameter ENABLE_FAULT_INJECTION = 1,

    //small values for simulation, larger values for hardware
    parameter SCRUB_INTERVAL_CYCLES = 10,
    parameter SCRUB_STARVE_LIMIT = 5
)
(
    input logic clk,
    input logic reset,

    //normal user interface
    input logic write_en,
    input logic read_en,
    input logic [ADDR_WIDTH-1:0] addr,
    input logic [DATA_WIDTH-1:0] write_data,

    //persistent fault injection controls if enabled
    input logic inject_single_fault,
    input logic inject_double_fault,
    input logic [ADDR_WIDTH-1:0] fault_addr,
    input logic [3:0] fault_bit_1,
    input logic [3:0] fault_bit_2,
    //

    output logic [DATA_WIDTH-1:0] read_data,
    output logic single_error,
    output logic double_error,
    output logic [3:0] syndrome,

    //user is being stalled because scrubber is using memory this cycle
    output logic user_stall,

    //scrubber status
    output logic scrub_active,
    output logic scrub_done,
    output logic uncorrectable_error_seen,
    output logic [ADDR_WIDTH-1:0] last_uncorrectable_addr
);

    //memory stores 13-bit SECDED codewords
    logic [CODE_WIDTH-1:0] mem [0:DEPTH-1];

    //shared encoder signals
    logic [DATA_WIDTH-1:0] encoder_data_in;
    logic [CODE_WIDTH-1:0] encoded_codeword;

    //shared decoder signals
    logic [CODE_WIDTH-1:0] decoder_codeword_in;
    logic [DATA_WIDTH-1:0] decoded_data;
    logic decoded_single_error;
    logic decoded_double_error;
    logic [3:0] decoded_syndrome;

    //user path signals
    logic [CODE_WIDTH-1:0] user_stored_codeword;
    logic user_read_pending;

    //scrubber control signals
    logic scrub_read_req;
    logic scrub_writeback_req;
    logic [ADDR_WIDTH-1:0] scrub_addr;

    //scrubber datapath signals
    logic [CODE_WIDTH-1:0] scrub_codeword;

    //fault injection signals
    logic [CODE_WIDTH-1:0] fault_source_codeword;
    logic [CODE_WIDTH-1:0] faulted_codeword;

    //arbitration helper signals
    logic user_request;
    logic scrub_service;
    logic user_write_accepted;
    logic user_read_accepted;

    //decoder select
    logic decoder_use_scrub;

    assign user_request = write_en||read_en;
    assign scrub_service = scrub_read_req||scrub_writeback_req;
    assign user_stall = user_request&&scrub_service;

    assign user_write_accepted = write_en&&!scrub_service;
    assign user_read_accepted = read_en&&!write_en&&!scrub_service;

    //Use scrub decoder path only when scrubber is active and a user read result is not being captured.
    assign decoder_use_scrub = scrub_active&&!user_read_pending;

    always_comb
    begin
        scrub_codeword = mem[scrub_addr];
        fault_source_codeword = mem[fault_addr];

        if(scrub_writeback_req)
        begin
            encoder_data_in = decoded_data;
        end
        else
        begin
            encoder_data_in = write_data;
        end

        if(decoder_use_scrub)
        begin
            decoder_codeword_in = scrub_codeword;
        end
        else
        begin
            decoder_codeword_in = user_stored_codeword;
        end
    end

    ecc_encoder_8bit encoder
    (
        .data_in(encoder_data_in),
        .encoder_out(encoded_codeword)
    );

    ecc_decoder_8bit decoder
    (
        .decoder_in(decoder_codeword_in),
        .data_out(decoded_data),
        .single_error(decoded_single_error),
        .double_error(decoded_double_error),
        .syndrome(decoded_syndrome)
    );

    generate
        if(ENABLE_FAULT_INJECTION)
        begin : fault_injection_enabled
            fault_injector
            #(
                .CODE_WIDTH(CODE_WIDTH)
            )
            injector
            (
                .codeword_in(fault_source_codeword),
                .inject_single_fault(inject_single_fault),
                .inject_double_fault(inject_double_fault),
                .fault_bit_1(fault_bit_1),
                .fault_bit_2(fault_bit_2),
                .codeword_out(faulted_codeword)
            );
        end
        else
        begin : fault_injection_disabled
            assign faulted_codeword = fault_source_codeword;
        end
    endgenerate

    memory_scrubber
    #(
        .ADDR_WIDTH(ADDR_WIDTH),
        .DEPTH(DEPTH),
        .SCRUB_INTERVAL_CYCLES(SCRUB_INTERVAL_CYCLES),
        .SCRUB_STARVE_LIMIT(SCRUB_STARVE_LIMIT)
    )
    scrubber
    (
        .clk(clk),
        .reset(reset),

        //treat user read pending as user activity so the scrubber does not steal the decoder
        .user_read_en(read_en||user_read_pending),
        .user_write_en(write_en),

        .scrub_single_error(decoded_single_error),
        .scrub_double_error(decoded_double_error),

        .scrub_read_req(scrub_read_req),
        .scrub_writeback_req(scrub_writeback_req),
        .scrub_addr(scrub_addr),

        .scrub_active(scrub_active),
        .scrub_done(scrub_done),
        .uncorrectable_error_seen(uncorrectable_error_seen),
        .last_uncorrectable_addr(last_uncorrectable_addr)
    );

    //main memory/control logic
    always_ff @(posedge clk)
    begin
        if(reset)
        begin
            user_stored_codeword <= '0;
            read_data <= '0;
            single_error <= 1'b0;
            double_error <= 1'b0;
            syndrome <= '0;
            user_read_pending <= 1'b0;
        end
        else
        begin
            //scrubber repair writeback has priority once scrubber actually requests service
            //priority between user and scrubber encoded into scrubber already
            if(scrub_writeback_req)
            begin
                mem[scrub_addr] <= encoded_codeword;
            end

            //persistent fault injection is for verification/debug
            else if(ENABLE_FAULT_INJECTION&&(inject_single_fault||inject_double_fault))
            begin
                mem[fault_addr] <= faulted_codeword;
            end

            //normal user write only happens when scrubber is not using memory
            else if(user_write_accepted)
            begin
                mem[addr] <= encoded_codeword;
            end

            //normal user read only happens when scrubber is not using memory
            if(user_read_accepted)
            begin
                user_stored_codeword <= mem[addr];
            end

            if(user_read_pending)
            begin
                read_data <= decoded_data;
                single_error <= decoded_single_error;
                double_error <= decoded_double_error;
                syndrome <= decoded_syndrome;
            end

            user_read_pending <= user_read_accepted;
        end
    end

endmodule