//injects faults at chosen bit positions
module fault_injector
#(
    parameter CODE_WIDTH = 13
)
(
    input logic [CODE_WIDTH-1:0] codeword_in,
    input logic inject_single_fault,
    input logic inject_double_fault,
    input logic [3:0] fault_bit_1,
    input logic [3:0] fault_bit_2,

    output logic [CODE_WIDTH-1:0] codeword_out
);
    //single faults take priority, both injects shouldnt be on simutaneosuly
    always_comb
    begin
        codeword_out = codeword_in;

        if(inject_single_fault)
        begin
            codeword_out[fault_bit_1] = ~codeword_out[fault_bit_1];
        end
        else if(inject_double_fault)
        begin
            codeword_out[fault_bit_1] = ~codeword_out[fault_bit_1];
            codeword_out[fault_bit_2] = ~codeword_out[fault_bit_2];
        end
    end

endmodule