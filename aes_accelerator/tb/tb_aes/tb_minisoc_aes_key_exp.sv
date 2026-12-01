module tb_minisoc_aes_key_exp;

    logic [127:0] key_in;
    logic [127:0] rk_out [0:10];
    int erros = 0;

    minisoc_aes_key_exp dut (
        .key_i       (key_in),
        .round_key_o (rk_out)
    );

    initial begin
        $display("\n[TESTE] minisoc_aes_key_exp");

        // CHAVE 1
        key_in = 128'h2b7e151628aed2a6abf7158809cf4f3c;

        #10 if (rk_out[0]  === 128'h2b7e151628aed2a6abf7158809cf4f3c &&
                rk_out[1]  === 128'ha0fafe1788542cb123a339392a6c7605 &&
                rk_out[9]  === 128'hac7766f319fadc2128d12941575c006e &&
                rk_out[10] === 128'hd014f9a8c9ee2589e13f0cc8b6630ca6)
            $display("  [PASS] Expansao de Chave (Apendice B) OK");
        else begin
            $display("  [FAIL] Expansao de Chave (Apendice B): rk[10] = %h", rk_out[10]);
            erros++;
        end

        // CHAVE 2
        key_in = 128'h000102030405060708090a0b0c0d0e0f;

        #10 if (rk_out[0]  === 128'h000102030405060708090a0b0c0d0e0f &&
                rk_out[1]  === 128'hd6aa74fdd2af72fadaa678f1d6ab76fe &&
                rk_out[9]  === 128'h549932d1f08557681093ed9cbe2c974e &&
                rk_out[10] === 128'h13111d7fe3944a17f307a78b4d2b30c5)
            $display("  [PASS] Expansao de Chave (Apendice C.1) OK");
        else begin
            $display("  [FAIL] Expansao de Chave (Apendice C.1): rk[10] = %h", rk_out[10]);
            erros++;
        end

        if (erros == 0) $display("=== PASS: minisoc_aes_key_exp ===\n");
        else            $display("=== FAIL: %0d erro(s) ===\n", erros);

        $finish;
    end

    initial begin
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, tb_minisoc_aes_key_exp);
    end

endmodule : tb_minisoc_aes_key_exp

