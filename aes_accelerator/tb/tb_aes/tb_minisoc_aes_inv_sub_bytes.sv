// Testbench individual: minisoc_aes_inv_sub_bytes
// Testa InvSubBytes com os vetores da Rodada Inversa 1 e 9 da FIPS-197 (Apêndice C.1).

module tb_minisoc_aes_inv_sub_bytes;

    logic [127:0] state_in;
    logic [127:0] state_out;
    int erros = 0;

    minisoc_aes_inv_sub_bytes dut (
        .state_i (state_in),
        .state_o (state_out)
    );

    initial begin
        $display("\n[TESTE] minisoc_aes_inv_sub_bytes");

        // Rodada Inversa 1 (FIPS-197 Apêndice C.1)
        state_in = 128'h7a9f102789d5f50b2beffd9f3dca4ea7;
        #10 if (state_out === 128'hbd6e7c3df2b5779e0b61216e8b10b689)
            $display("  [PASS] Rodada Inversa 1 OK");
        else begin
            $display("  [FAIL] Rodada Inversa 1: saiu %h", state_out);
            erros++;
        end

        // Rodada Inversa 9 (FIPS-197 Apêndice C.1)
        state_in = 128'ha761ca9b97be8b45d8ad1a611fc97369;
        #10 if (state_out === 128'h89d810e8855ace682d1843d8cb128fe4)
            $display("  [PASS] Rodada Inversa 9 OK");
        else begin
            $display("  [FAIL] Rodada Inversa 9: saiu %h", state_out);
            erros++;
        end

        if (erros == 0) $display("=== PASS: minisoc_aes_inv_sub_bytes ===\n");
        else            $display("=== FAIL: %0d erro(s) ===\n", erros);

        $finish;
    end

    initial begin
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, tb_minisoc_aes_inv_sub_bytes);
    end

endmodule : tb_minisoc_aes_inv_sub_bytes

