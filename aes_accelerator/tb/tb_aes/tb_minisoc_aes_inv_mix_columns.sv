// Testbench individual: minisoc_aes_inv_mix_columns
// Testa InvMixColumns com os vetores da Rodada Inversa 1 e 9 da FIPS-197 (Apêndice C.1).

module tb_minisoc_aes_inv_mix_columns;

    logic [127:0] state_in;
    logic [127:0] state_out;
    int erros = 0;

    minisoc_aes_inv_mix_columns dut (
        .state_i (state_in),
        .state_o (state_out)
    );

    initial begin
        $display("\n[TESTE] minisoc_aes_inv_mix_columns");

        // Rodada Inversa 1 (FIPS-197 Apêndice C.1)
        state_in = 128'he9f74eec023020f61bf2ccf2353c21c7;
        #10 if (state_out === 128'h54d990a16ba09ab596bbf40ea111702f)
            $display("  [PASS] Rodada Inversa 1 OK");
        else begin
            $display("  [FAIL] Rodada Inversa 1: saiu %h", state_out);
            erros++;
        end

        // Rodada Inversa 9 (FIPS-197 Apêndice C.1)
        state_in = 128'h5f72641557f5bc92f7be3b291db9f91a;
        #10 if (state_out === 128'h6353e08c0960e104cd70b751bacad0e7)
            $display("  [PASS] Rodada Inversa 9 OK");
        else begin
            $display("  [FAIL] Rodada Inversa 9: saiu %h", state_out);
            erros++;
        end

        if (erros == 0) $display("=== PASS: minisoc_aes_inv_mix_columns ===\n");
        else            $display("=== FAIL: %0d erro(s) ===\n", erros);

        $finish;
    end

    initial begin
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, tb_minisoc_aes_inv_mix_columns);
    end

endmodule : tb_minisoc_aes_inv_mix_columns

