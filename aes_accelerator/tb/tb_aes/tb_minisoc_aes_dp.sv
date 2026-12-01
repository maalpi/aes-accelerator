// 1. Apêndice C.1:
//    key : 000102030405060708090a0b0c0d0e0f
//    pt  : 00112233445566778899aabbccddeeff
//    ct  : 69c4e0d86a7b0430d8cdb78070b4c55a
//
// 2. Apêndice B:
//    key : 2b7e151628aed2a6abf7158809cf4f3c
//    pt  : 3243f6a8885a308d313198a2e0370734
//    ct  : 3925841d02dc09fbdc118597196a0b32

module tb_minisoc_aes_dp;

    logic         clk;
    logic         rst_n;
    logic         start;
    logic         decrypt;
    logic [127:0] key;
    logic [127:0] block_in;
    logic [127:0] block_out;
    logic         busy;
    logic         done;

    int erros = 0;

    // Instanciação do Datapath AES-128
    minisoc_aes_dp dut (
        .clk       (clk),
        .rst_n     (rst_n),
        .start_i   (start),
        .decrypt_i (decrypt),
        .key_i     (key),
        .block_i   (block_in),
        .block_o   (block_out),
        .busy_o    (busy),
        .done_o    (done)
    );

    // Geração de clock (100 MHz -> período de 10ns)
    always #5 clk = ~clk;

    initial begin
        clk      = 1'b0;
        rst_n    = 1'b0;
        start    = 1'b0;
        decrypt  = 1'b0;
        key      = 128'h0;
        block_in = 128'h0;

        // Libera o reset após 20ns
        #20 rst_n = 1'b1;

        $display("\n=======================================================");
        $display(" [TESTE SEMANA 04] minisoc_aes_dp (Cifragem e Decriptacao)");
        $display("=======================================================\n");

        //  C.1 - CIFRAGEM 
        @(negedge clk) begin
            decrypt  = 1'b0; // 0 = cifrar
            key      = 128'h000102030405060708090a0b0c0d0e0f;
            block_in = 128'h00112233445566778899aabbccddeeff;
            start    = 1'b1;
        end
        @(negedge clk) start = 1'b0;

        wait (done == 1'b1) @(negedge clk) begin
            if (block_out === 128'h69c4e0d86a7b0430d8cdb78070b4c55a)
                $display("  [PASS] Apendice C.1 - Cifragem OK:    %h", block_out);
            else begin
                $display("  [FAIL] Apendice C.1 - Cifragem: saiu %h", block_out);
                erros++;
            end
        end

        // C.1 - DECRIPTAÇÃO
        @(negedge clk) begin
            decrypt  = 1'b1; // 1 = decriptar
            key      = 128'h000102030405060708090a0b0c0d0e0f;
            block_in = 128'h69c4e0d86a7b0430d8cdb78070b4c55a;
            start    = 1'b1;
        end
        @(negedge clk) start = 1'b0;

        wait (done == 1'b1) @(negedge clk) begin
            if (block_out === 128'h00112233445566778899aabbccddeeff)
                $display("  [PASS] Apendice C.1 - Decriptacao OK: %h", block_out);
            else begin
                $display("  [FAIL] Apendice C.1 - Decriptacao: saiu %h", block_out);
                erros++;
            end
        end

        // B1 - CIFRAGEM 
        @(negedge clk) begin
            decrypt  = 1'b0; // 0 = cifrar
            key      = 128'h2b7e151628aed2a6abf7158809cf4f3c;
            block_in = 128'h3243f6a8885a308d313198a2e0370734;
            start    = 1'b1;
        end
        @(negedge clk) start = 1'b0;

        wait (done == 1'b1) @(negedge clk) begin
            if (block_out === 128'h3925841d02dc09fbdc118597196a0b32)
                $display("  [PASS] Apendice B   - Cifragem OK:    %h", block_out);
            else begin
                $display("  [FAIL] Apendice B   - Cifragem: saiu %h", block_out);
                erros++;
            end
        end

        // B1 - DECRIPTAÇÃO 
        @(negedge clk) begin
            decrypt  = 1'b1; // 1 = decriptar
            key      = 128'h2b7e151628aed2a6abf7158809cf4f3c;
            block_in = 128'h3925841d02dc09fbdc118597196a0b32;
            start    = 1'b1;
        end
        @(negedge clk) start = 1'b0;

        wait (done == 1'b1) @(negedge clk) begin
            if (block_out === 128'h3243f6a8885a308d313198a2e0370734)
                $display("  [PASS] Apendice B   - Decriptacao OK: %h", block_out);
            else begin
                $display("  [FAIL] Apendice B   - Decriptacao: saiu %h", block_out);
                erros++;
            end
        end

        if (erros == 0)
            $display("\n=== PASS: todos os testes da Semana 04 passaram! ===\n");
        else
            $display("\n=== FAIL: %0d erro(s) encontrado(s) ===\n", erros);

        $finish;
    end

    initial begin
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, tb_minisoc_aes_dp);
    end

endmodule : tb_minisoc_aes_dp
