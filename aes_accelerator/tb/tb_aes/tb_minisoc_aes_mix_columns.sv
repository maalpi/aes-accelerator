// Testbench individual: minisoc_aes_mix_columns
// Testa MixColumns com os vetores da Rodada 1 e Rodada 9 da FIPS-197 (Apêndice B).

module tb_minisoc_aes_mix_columns;

    logic [127:0] state_in;
    logic [127:0] state_out;
    int erros = 0;

    minisoc_aes_mix_columns dut (
        .state_i (state_in),
        .state_o (state_out)
    );

    initial begin
        $display("\n[TESTE] minisoc_aes_mix_columns");

        // Rodada 1 (FIPS-197 Apêndice B)
        state_in = 128'hd4bf5d30e0b452aeb84111f11e2798e5;
        #10 if (state_out === 128'h046681e5e0cb199a48f8d37a2806264c)
            $display("  [PASS] Rodada 1 OK");
        else begin
            $display("  [FAIL] Rodada 1: saiu %h", state_out);
            erros++;
        end

        // Rodada 9 (FIPS-197 Apêndice B)
        state_in = 128'h876e46a6f24ce78c4d904ad897ecc395;
        #10 if (state_out === 128'h473794ed40d4e4a5a3703aa64c9f42bc)
            $display("  [PASS] Rodada 9 OK");
        else begin
            $display("  [FAIL] Rodada 9: saiu %h", state_out);
            erros++;
        end

        if (erros == 0) $display("=== PASS: minisoc_aes_mix_columns ===\n");
        else            $display("=== FAIL: %0d erro(s) ===\n", erros);

        $finish;
    end

    initial begin
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, tb_minisoc_aes_mix_columns);
    end

endmodule : tb_minisoc_aes_mix_columns

