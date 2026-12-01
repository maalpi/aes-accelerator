// Testbench individual: minisoc_aes_add_round_key
// Testa AddRoundKey com os vetores da Rodada 0 e Rodada 1 da FIPS-197 (Apêndice B).

module tb_minisoc_aes_add_round_key;

    logic [127:0] state_in;
    logic [127:0] round_key_in;
    logic [127:0] state_out;
    int erros = 0;

    minisoc_aes_add_round_key dut (
        .state_i     (state_in),
        .round_key_i (round_key_in),
        .state_o     (state_out)
    );

    initial begin
        $display("\n[TESTE] minisoc_aes_add_round_key");

        // Rodada 0 (Entrada inicial XOR Chave original -> Start of Round 1)
        state_in     = 128'h3243f6a8885a308d313198a2e0370734;
        round_key_in = 128'h2b7e151628aed2a6abf7158809cf4f3c;
        #10 if (state_out === 128'h193de3bea0f4e22b9ac68d2ae9f84808)
            $display("  [PASS] Rodada 0 OK");
        else begin
            $display("  [FAIL] Rodada 0: saiu %h", state_out);
            erros++;
        end

        // Rodada 1 (Saída do MixColumns XOR Chave da Rodada 1)
        state_in     = 128'h046681e5e0cb199a48f8d37a2806264c;
        round_key_in = 128'ha0fafe1788542cb123a339392a6c7605;
        #10 if (state_out === 128'ha49c7ff2689f352b6b5bea43026a5049)
            $display("  [PASS] Rodada 1 OK");
        else begin
            $display("  [FAIL] Rodada 1: saiu %h", state_out);
            erros++;
        end

        if (erros == 0) $display("=== PASS: minisoc_aes_add_round_key ===\n");
        else            $display("=== FAIL: %0d erro(s) ===\n", erros);

        $finish;
    end

    initial begin
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, tb_minisoc_aes_add_round_key);
    end

endmodule : tb_minisoc_aes_add_round_key

