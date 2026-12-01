// Testbench individual: minisoc_aes_inv_shift_rows
// Testa InvShiftRows com os vetores da Rodada Inversa 1 e 9 da FIPS-197 (Apêndice C.1).

module tb_minisoc_aes_inv_shift_rows;

    logic [127:0] state_in;
    logic [127:0] state_out;
    int erros = 0;

    minisoc_aes_inv_shift_rows dut (
        .state_i (state_in),
        .state_o (state_out)
    );

    initial begin
        $display("\n[TESTE] minisoc_aes_inv_shift_rows");

        // Rodada Inversa 1 (FIPS-197 Apêndice C.1)
        state_in = 128'h7ad5fda789ef4e272bca100b3d9ff59f;
        #10 if (state_out === 128'h7a9f102789d5f50b2beffd9f3dca4ea7)
            $display("  [PASS] Rodada Inversa 1 OK");
        else begin
            $display("  [FAIL] Rodada Inversa 1: saiu %h", state_out);
            erros++;
        end

        // Rodada Inversa 9 (FIPS-197 Apêndice C.1)
        state_in = 128'ha7be1a6997ad739bd8c9ca451f618b61;
        #10 if (state_out === 128'ha761ca9b97be8b45d8ad1a611fc97369)
            $display("  [PASS] Rodada Inversa 9 OK");
        else begin
            $display("  [FAIL] Rodada Inversa 9: saiu %h", state_out);
            erros++;
        end

        if (erros == 0) $display("=== PASS: minisoc_aes_inv_shift_rows ===\n");
        else            $display("=== FAIL: %0d erro(s) ===\n", erros);

        $finish;
    end

    initial begin
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, tb_minisoc_aes_inv_shift_rows);
    end

endmodule : tb_minisoc_aes_inv_shift_rows

