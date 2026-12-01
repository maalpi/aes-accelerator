// Testbench individual: minisoc_aes_shift_rows
// Testa ShiftRows com os vetores da Rodada 1 e Rodada 10 da FIPS-197 (Apêndice B).

module tb_minisoc_aes_shift_rows;

    logic [127:0] state_in;
    logic [127:0] state_out;
    int erros = 0;

    minisoc_aes_shift_rows dut (
        .state_i (state_in),
        .state_o (state_out)
    );

    initial begin
        $display("\n[TESTE] minisoc_aes_shift_rows");

        // Rodada 1 (FIPS-197 Apêndice B)
        state_in = 128'hd42711aee0bf98f1b8b45de51e415230;
        #10 if (state_out === 128'hd4bf5d30e0b452aeb84111f11e2798e5)
            $display("  [PASS] Rodada 1 OK");
        else begin
            $display("  [FAIL] Rodada 1: saiu %h", state_out);
            erros++;
        end

        // Rodada 10 (FIPS-197 Apêndice B)
        state_in = 128'he9098972cb31075f3d327d94af2e2cb5;
        #10 if (state_out === 128'he9317db5cb322c723d2e895faf090794)
            $display("  [PASS] Rodada 10 OK");
        else begin
            $display("  [FAIL] Rodada 10: saiu %h", state_out);
            erros++;
        end

        if (erros == 0) $display("=== PASS: minisoc_aes_shift_rows ===\n");
        else            $display("=== FAIL: %0d erro(s) ===\n", erros);

        $finish;
    end

    initial begin
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, tb_minisoc_aes_shift_rows);
    end

endmodule : tb_minisoc_aes_shift_rows

