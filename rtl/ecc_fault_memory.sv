//For controlled fault addr must change before single/double injection bits
//Faults, writes, reads happen on seperate cycles, faults take priority
module ecc_fault_memory
#(
    parameter ADDR_WIDTH = 4,
    parameter DATA_WIDTH = 8,
    parameter CODE_WIDTH = 13,
    parameter DEPTH = (1<<ADDR_WIDTH)
)
(
    input logic clk,
    input logic reset,
    input logic write_en,
    input logic read_en,
    input logic [ADDR_WIDTH-1:0] addr,
    input logic [DATA_WIDTH-1:0] write_data,

    //fault injection 
    input logic inject_single_fault,
    input logic inject_double_fault,

    input logic [ADDR_WIDTH-1:0] fault_addr,
    input logic [3:0] fault_bit_1,
    input logic [3:0] fault_bit_2,

    output logic [DATA_WIDTH-1:0] read_data,
    output logic single_error,
    output logic double_error,
    output logic [3:0] syndrome
);

    //memory stores 13 bit SECDED codewords
    logic [CODE_WIDTH-1:0] mem [0:DEPTH-1];
    //other block i/o for decoder,encoder, and FI
    logic [CODE_WIDTH-1:0] encoded_codeword;
    logic [CODE_WIDTH-1:0] stored_codeword;
    logic [CODE_WIDTH-1:0] fault_source_codeword;
    logic [CODE_WIDTH-1:0] faulted_codeword;

    //decoder intermediate outputs
    logic [DATA_WIDTH-1:0] decoded_data;
    logic decoded_single_error;
    logic decoded_double_error;
    logic [3:0] decoded_syndrome;

    //tracks that a read was started last cycle
    logic read_pending;


    ecc_encoder_8bit encoder
    (
        .data_in(write_data),
        .encoder_out(encoded_codeword)
    );

    // choose memory word that will be faulted
    always_comb
    begin
        fault_source_codeword = mem[fault_addr];
    end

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

    ecc_decoder_8bit decoder
    (
        .decoder_in(stored_codeword),
        .data_out(decoded_data),
        .single_error(decoded_single_error),
        .double_error(decoded_double_error),
        .syndrome(decoded_syndrome)
    );

    //synchronous active high reset
    always_ff @(posedge clk)
    begin
        if(reset)
        begin
            stored_codeword <= '0;
            read_data <= '0;
            single_error <= '0;
            double_error <= '0;
            syndrome <= '0;
            read_pending <= '0;
        end
        else
        begin
            if(inject_single_fault||inject_double_fault)
            begin
                mem[fault_addr] <= faulted_codeword;
            end
            else if(write_en)
            begin
                mem[addr] <= encoded_codeword;
            end

            if(read_en)
            begin
                stored_codeword <= mem[addr];

            end

            if(read_pending)
            begin
                read_data <= decoded_data;
                single_error <= decoded_single_error;
                double_error <= decoded_double_error;
                syndrome <= decoded_syndrome;
            end
            read_pending <= read_en;
        end
    end

endmodule