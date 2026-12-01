// Faz a CIFRAGEM (decrypt_i = 0) ou DECRIPTAÇÃO (decrypt_i = 1) de um bloco de 128 bits.
// iterativa, 10 rodadas

module minisoc_aes_dp (
    input  logic         clk,
    input  logic         rst_n,
    input  logic         start_i,     // (1 = inicia)
    input  logic         decrypt_i,   // 0 = cifrar (encrypt), 1 = decriptar (decrypt)
    input  logic [127:0] key_i,       // chave AES de 128 bits
    input  logic [127:0] block_i,     // bloco de entrada
    output logic [127:0] block_o,     // saída processado 
    output logic         busy_o,      // 1 enquanto está calculando as rodadas
    output logic         done_o       // 1 quando o resultado em block_o está pronto
);

    // 1. gerando as 11 chaves
    logic [127:0] rk [0:10];

    minisoc_aes_key_exp u_key_exp (
        .key_i       (key_i),
        .round_key_o (rk)
    );

    // Registradores para controle das rodadas
    logic [127:0] state_reg;   // estado atual
    logic [3:0]   round_reg;   // conta em q rdd estamos
    logic         dec_reg;     // guarda se a operacao eh cifragem ou decriptar

    // escolhe a chave da rdd atual, se for cifrag usa o rk[round_reg] se nao utiliza rk[10-round_reg]
    logic [127:0] current_rk;
    assign current_rk = (dec_reg == 1'b0) ? rk[round_reg] : rk[4'd10 - round_reg];

    // SubBytes -> ShiftRows -> MixColumns -> AddRoundKey
    logic [127:0] enc_sub, enc_shift, enc_mix, enc_in_add, enc_next_state;

    minisoc_aes_sub_bytes u_sub_bytes (
        .state_i (state_reg),
        .state_o (enc_sub)
    );

    minisoc_aes_shift_rows u_shift_rows (
        .state_i (enc_sub),
        .state_o (enc_shift)
    );

    minisoc_aes_mix_columns u_mix_columns (
        .state_i (enc_shift),
        .state_o (enc_mix)
    );

    // na rodada 10 NÃO tem MixColumns
    assign enc_in_add = (round_reg == 4'd10) ? enc_shift : enc_mix;

    minisoc_aes_add_round_key u_enc_add_rk (
        .state_i     (enc_in_add),
        .round_key_i (current_rk),
        .state_o     (enc_next_state)
    );

    // InvShiftRows -> InvSubBytes -> AddRoundKey -> InvMixColumns
    logic [127:0] dec_ishift, dec_isub, dec_iadd, dec_imix, dec_next_state;

    minisoc_aes_inv_shift_rows u_inv_shift_rows (
        .state_i (state_reg),
        .state_o (dec_ishift)
    );

    minisoc_aes_inv_sub_bytes u_inv_sub_bytes (
        .state_i (dec_ishift),
        .state_o (dec_isub)
    );

    minisoc_aes_add_round_key u_dec_add_rk (
        .state_i     (dec_isub),
        .round_key_i (current_rk),
        .state_o     (dec_iadd)
    );

    minisoc_aes_inv_mix_columns u_inv_mix_columns (
        .state_i (dec_iadd),
        .state_o (dec_imix)
    );

    // rodada 10 da decriptação também NÃO tem InvMixColumns
    assign dec_next_state = (round_reg == 4'd10) ? dec_iadd : dec_imix;

    // Lógica sequencial
    logic [127:0] next_state;
    assign next_state = (dec_reg == 1'b0) ? enc_next_state : dec_next_state;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // state_reg <= 128'h0;
            round_reg <= 4'd0;
            // dec_reg   <= 1'b0;
            // block_o   <= 128'h0;
            busy_o    <= 1'b0;
            done_o    <= 1'b0;
        end else begin
            if (start_i && !busy_o) begin
                // Rodada 0 (inicial): faz apenas o XOR inicial com rk[0] (cifrar) ou rk[10] (decriptar)
                state_reg <= block_i ^ ((decrypt_i == 1'b0) ? rk[0] : rk[10]);
                dec_reg   <= decrypt_i;
                round_reg <= 4'd1;
                busy_o    <= 1'b1;
                done_o    <= 1'b0;
            end else if (busy_o) begin
                // Atualiza o estado com o resultado da rodada atual
                state_reg <= next_state;

                if (round_reg == 4'd10) begin
                    // Terminou a 10ª rodada: entrega o bloco pronto
                    block_o   <= next_state;
                    busy_o    <= 1'b0;
                    done_o    <= 1'b1;
                    round_reg <= 4'd0;
                end else begin
                    // Avança para a próxima rodada
                    round_reg <= round_reg + 4'd1;
                end
            end
        end
    end

endmodule : minisoc_aes_dp

