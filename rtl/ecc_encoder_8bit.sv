module ecc_encoder_8bit 
(
    input logic [7:0] data_in, 
    output logic [12:0] encoder_out
);
    //parities
    logic p1;
    logic p2;
    logic p4;
    logic p8;
    logic p0;

    always @(*)
    begin
    //connecting data bits
        encoder_out[3] = data_in[0];
        encoder_out[5] = data_in[1];
        encoder_out[6] = data_in[2];
        encoder_out[7] = data_in[3];
        encoder_out[9] = data_in[4];
        encoder_out[10] = data_in[5];
        encoder_out[11] = data_in[6];
        encoder_out[12] = data_in[7];

        //parity bits and logic
        p1 = data_in[0]^data_in[1]^data_in[3]^data_in[4]^data_in[6];
        p2 = data_in[0]^data_in[2]^data_in[3]^data_in[5]^data_in[6];
        p4 = data_in[1]^data_in[2]^data_in[3]^data_in[7];
        p8 = data_in[4]^data_in[5]^data_in[6]^data_in[7];

        //connect parities to encoder output
        encoder_out[1] = p1;
        encoder_out[2] = p2;
        encoder_out[4] = p4;
        encoder_out[8] = p8;

        //find parity 0 and connect to output
        p0 = ^encoder_out[12:1];
        encoder_out[0] = p0;

    end
endmodule