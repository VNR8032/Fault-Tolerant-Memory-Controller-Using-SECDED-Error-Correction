//SECDED corrects 1 bit errors, detects 2 bit errors, 
//but does not reliably handle 3+ bit errors.
module ecc_decoder_8bit
(
    input logic [12:0] decoder_in,
    output logic [7:0] data_out,
    output logic single_error,
    output logic double_error,
    output logic [3:0] syndrome
);

    logic overall_not_even_check;
    logic [12:0] corrected_word;

    always @(*)
    begin
        //0 means even, 1 means not even
        syndrome[0] = decoder_in[1]^decoder_in[3]^decoder_in[5]^decoder_in[7]^decoder_in[9]^decoder_in[11];
        syndrome[1] = decoder_in[2]^decoder_in[3]^decoder_in[6]^decoder_in[7]^decoder_in[10]^decoder_in[11];
        syndrome[2] = decoder_in[4]^decoder_in[5]^decoder_in[6]^decoder_in[7]^decoder_in[12];
        syndrome[3] = decoder_in[8]^decoder_in[9]^decoder_in[10]^decoder_in[11]^decoder_in[12];

        overall_not_even_check = ^decoder_in[12:0];

        //determine whether single or double error
        single_error = overall_not_even_check;
        double_error = (~overall_not_even_check)&(|syndrome);

        //if single error, correct flipped bit first before placing in 8bit out
        //if double, data is corrupted (irreversible) and doesnt matter at this point

        //since alway_comb its mux style 
        corrected_word = decoder_in;

        if(single_error)
        begin
            corrected_word[syndrome] = ~decoder_in[syndrome];
        end

        //place in data out
        data_out[0] = corrected_word[3];
        data_out[1] = corrected_word[5];
        data_out[2] = corrected_word[6];
        data_out[3] = corrected_word[7];
        data_out[4] = corrected_word[9];
        data_out[5] = corrected_word[10];
        data_out[6] = corrected_word[11];
        data_out[7] = corrected_word[12];
        
    end

endmodule