module tb_minisoc_memory;

    logic        mem_sel_aes;

    // Sinais do Usuário Externo
    logic        mem_clk;
    logic [9:0]  mem_i_addr;
    logic [31:0] mem_i_data;
    logic        mem_i_wr_en;
    logic [31:0] mem_o_data;

    // Sinais do AES Engine
    logic        aes_clk;
    logic [9:0]  aes_addr;
    logic [31:0] aes_wdata;
    logic        aes_wr_en;
    logic [31:0] aes_rdata;

    // Fios entre o Mem Mux e a Memória pura
    logic        ram_clk;
    logic [9:0]  ram_addr;
    logic [31:0] ram_wdata;
    logic        ram_wr_en;
    logic [31:0] ram_rdata;

    int erros = 0;

    // 1. Mem Mux (FORA da memória!)
    minisoc_mem_mux u_mem_mux (
        .mem_sel_aes_i (mem_sel_aes),
        .ext_clk_i     (mem_clk),
        .ext_addr_i    (mem_i_addr),
        .ext_wdata_i   (mem_i_data),
        .ext_wr_en_i   (mem_i_wr_en),
        .ext_rdata_o   (mem_o_data),
        .aes_clk_i     (aes_clk),
        .aes_addr_i    (aes_addr),
        .aes_wdata_i   (aes_wdata),
        .aes_wr_en_i   (aes_wr_en),
        .aes_rdata_o   (aes_rdata),
        .mem_clk_o     (ram_clk),
        .mem_addr_o    (ram_addr),
        .mem_wdata_o   (ram_wdata),
        .mem_wr_en_o   (ram_wr_en),
        .mem_rdata_i   (ram_rdata)
    );

    // 2. Memória Pura 1024 x 32 bits
    minisoc_memory dut (
        .clk     (ram_clk),
        .addr_i  (ram_addr),
        .wdata_i (ram_wdata),
        .wr_en_i (ram_wr_en),
        .rdata_o (ram_rdata)
    );

    // Clocks diferentes para os dois donos
    always #5 mem_clk = ~mem_clk;
    always #2 aes_clk = ~aes_clk;

    initial begin
        mem_clk     = 1'b0;
        aes_clk     = 1'b0;
        mem_sel_aes = 1'b0;
        mem_i_addr  = 10'd0;
        mem_i_data  = 32'h0;
        mem_i_wr_en = 1'b0;
        aes_addr    = 10'd0;
        aes_wdata   = 32'h0;
        aes_wr_en   = 1'b0;

        $display("\n[TESTE] minisoc_mem_mux + minisoc_memory (1024 x 32 bits)");

        // 1. Usuário escreve 2 palavras (endereços 0 e 1023)
        @(negedge mem_clk) begin
            mem_sel_aes = 1'b0;
            mem_i_addr  = 10'd0;
            mem_i_data  = 32'h00112233;
            mem_i_wr_en = 1'b1;
        end
        @(negedge mem_clk) begin
            mem_i_addr  = 10'd1023;
            mem_i_data  = 32'hAABBCCDD;
            mem_i_wr_en = 1'b1;
        end
        @(negedge mem_clk) mem_i_wr_en = 1'b0;

        // 2. Passa a posse para o AES (mem_sel_aes = 1) e lê o endereço 0
        @(negedge aes_clk) begin
            mem_sel_aes = 1'b1;
            aes_addr    = 10'd0;
            aes_wr_en   = 1'b0;
        end
        @(negedge aes_clk) begin
            if (aes_rdata === 32'h00112233)
                $display("  [PASS] AES leu endereco 0 = %h OK!", aes_rdata);
            else begin
                $display("  [FAIL] AES leu endereco 0 = %h (esperado 00112233)", aes_rdata);
                erros++;
            end

            // AES escreve por cima no endereço 0 (in-place)
            aes_addr  = 10'd0;
            aes_wdata = 32'hDEADBEEF;
            aes_wr_en = 1'b1;
        end
        @(negedge aes_clk) aes_wr_en = 1'b0;

        // 3. Devolve a posse para o Usuário (mem_sel_aes = 0) e confere os dois endereços
        @(negedge mem_clk) begin
            mem_sel_aes = 1'b0;
            mem_i_addr  = 10'd0;
            mem_i_wr_en = 1'b0;
        end
        @(negedge mem_clk) begin
            if (mem_o_data === 32'hDEADBEEF)
                $display("  [PASS] Usuario leu endereco 0 alterado pelo AES = %h OK!", mem_o_data);
            else begin
                $display("  [FAIL] Usuario leu %h (esperado deadbeef)", mem_o_data);
                erros++;
            end
            mem_i_addr = 10'd1023;
        end
        @(negedge mem_clk) begin
            if (mem_o_data === 32'hAABBCCDD)
                $display("  [PASS] Usuario leu endereco 1023 intacto = %h OK!", mem_o_data);
            else begin
                $display("  [FAIL] Endereco 1023 leu %h (esperado aabbccdd)", mem_o_data);
                erros++;
            end
        end

        if (erros == 0) $display("=== PASS: minisoc_memory ===\n");
        else            $display("=== FAIL: %0d erro(s) ===\n", erros);

        $finish;
    end

    initial begin
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, tb_minisoc_memory);
    end

endmodule : tb_minisoc_memory
