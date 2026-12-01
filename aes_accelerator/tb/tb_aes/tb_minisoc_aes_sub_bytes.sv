// Testbench individual: minisoc_aes_sub_bytes
// Testa SubBytes com os vetores da Rodada 1 e Rodada 10 da FIPS-197 (Apêndice B).

module tb_minisoc_aes_sub_bytes;

    logic [127:0] state_in;
    logic [127:0] state_out;
    int erros = 0;

    minisoc_aes_sub_bytes dut (
        .state_i (state_in),
        .state_o (state_out)
    );

    initial begin
        $display("\n[TESTE] minisoc_aes_sub_bytes");

        // Rodada 1 (FIPS-197 Apêndice B)
        state_in = 128'h193de3bea0f4e22b9ac68d2ae9f84808;
        #10 if (state_out === 128'hd42711aee0bf98f1b8b45de51e415230)
            $display("  [PASS] Rodada 1 OK");
        else begin
            $display("  [FAIL] Rodada 1: saiu %h", state_out);
            erros++;
        end

        // Rodada 10 (FIPS-197 Apêndice B)
        state_in = 128'heb40f21e592e38848ba113e71bc342d2;
        #10 if (state_out === 128'he9098972cb31075f3d327d94af2e2cb5)
            $display("  [PASS] Rodada 10 OK");
        else begin
            $display("  [FAIL] Rodada 10: saiu %h", state_out);
            erros++;
        end

        if (erros == 0) $display("=== PASS: minisoc_aes_sub_bytes ===\n");
        else            $display("=== FAIL: %0d erro(s) ===\n", erros);

        $finish;
    end

    initial begin
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, tb_minisoc_aes_sub_bytes);
    end

endmodule : tb_minisoc_aes_sub_bytes

