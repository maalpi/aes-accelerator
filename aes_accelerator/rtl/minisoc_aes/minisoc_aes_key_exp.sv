module minisoc_aes_key_exp (
    input  logic [127:0] key_i,
    output logic [127:0] round_key_o [0:10]
);

    localparam logic [7:0] RCON [1:10] = '{
        8'h01, 8'h02, 8'h04, 8'h08, 8'h10,
        8'h20, 8'h40, 8'h80, 8'h1b, 8'h36
    };

    // A chave da rodada 0
    assign round_key_o[0] = key_i;

    for (genvar r = 1; r <= 10; r++) begin : g_rk
        // Separa a chave da rodada anterior em 4 palavras de 32 bits
        logic [31:0] w0_ant, w1_ant, w2_ant, w3_ant;
        assign {w0_ant, w1_ant, w2_ant, w3_ant} = round_key_o[r-1];

        // desloca os 4 bytes para esquerda a ultima palavra(ABCD vira BCDA)
        logic [31:0] rot_word;
        assign rot_word = {w3_ant[23:0], w3_ant[31:24]};

        //  passa pela S-box da semana 2
        logic [31:0] sub_word;
        minisoc_aes_sbox u_sb0 (.data_i(rot_word[31:24]), .data_o(sub_word[31:24]));
        minisoc_aes_sbox u_sb1 (.data_i(rot_word[23:16]), .data_o(sub_word[23:16]));
        minisoc_aes_sbox u_sb2 (.data_i(rot_word[15:8]),  .data_o(sub_word[15:8]));
        minisoc_aes_sbox u_sb3 (.data_i(rot_word[7:0]),   .data_o(sub_word[7:0]));

        // XOR
        logic [31:0] w0_novo, w1_novo, w2_novo, w3_novo;
        assign w0_novo = w0_ant ^ {sub_word[31:24] ^ RCON[r], sub_word[23:0]};
        assign w1_novo = w1_ant ^ w0_novo;
        assign w2_novo = w2_ant ^ w1_novo;
        assign w3_novo = w3_ant ^ w2_novo;

        // Junta as 4 palavras
        assign round_key_o[r] = {w0_novo, w1_novo, w2_novo, w3_novo};
    end

endmodule : minisoc_aes_key_exp

