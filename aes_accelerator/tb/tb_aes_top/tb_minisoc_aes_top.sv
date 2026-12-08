module tb_minisoc_aes_top;

    // Clocks e Reset
    logic         sys_clk;
    logic         mem_clk;
    logic         rst_n;

    // Controle de posse da memória
    logic         mem_sel_aes;

    // Interface externa da memória (usada pelo TB para carregar e conferir os dados)
    logic [9:0]   ext_addr;
    logic [31:0]  ext_wdata;
    logic         ext_wr_en;
    logic [31:0]  ext_rdata;

    // Fios entre minisoc_aes_top e minisoc_memory
    logic [9:0]   aes_mem_addr;
    logic [31:0]  aes_mem_wdata;
    logic         aes_mem_wr_en;
    logic [31:0]  aes_mem_rdata;

    // Configurações e Status do minisoc_aes_top
    logic [127:0] cfg_key;
    logic [127:0] cfg_iv;
    logic [63:0]  cfg_counter;
    logic [31:0]  cfg_num_blocks;
    logic [2:0]   cfg_mode;
    logic         cfg_decrypt;
    logic         cfg_start;

    logic         aes_busy;
    logic         aes_done;
    logic         aes_error;
    logic [8:0]   aes_blocks_done;

    // Vetores carregados do modelo de referência em Python (1024 palavras = 256 blocos)
    logic [31:0]  vec_pt     [0:1023];
    logic [31:0]  vec_ecb_ct [0:1023];
    logic [31:0]  vec_cbc_ct [0:1023];
    logic [31:0]  vec_ctr_ct [0:1023];

    int erros = 0;

    // -------------------------------------------------------------------------
    // Instanciação do minisoc_aes_top + minisoc_memory conectados
    // -------------------------------------------------------------------------
    minisoc_aes_top u_aes_top (
        .clk           (sys_clk),
        .rst_n         (rst_n),
        .key_i         (cfg_key),
        .iv_i          (cfg_iv),
        .counter_i     (cfg_counter),
        .num_blocks_i  (cfg_num_blocks),
        .mode_i        (cfg_mode),
        .decrypt_i     (cfg_decrypt),
        .start_i       (cfg_start),
        .busy_o        (aes_busy),
        .done_o        (aes_done),
        .error_o       (aes_error),
        .blocks_done_o (aes_blocks_done),
        .mem_addr_o    (aes_mem_addr),
        .mem_wdata_o   (aes_mem_wdata),
        .mem_wr_en_o   (aes_mem_wr_en),
        .mem_rdata_i   (aes_mem_rdata)
    );

    // Fios entre o Mem Mux e a Memória pura
    logic         ram_clk;
    logic [9:0]   ram_addr;
    logic [31:0]  ram_wdata;
    logic         ram_wr_en;
    logic [31:0]  ram_rdata;

    minisoc_mem_mux u_mem_mux (
        .mem_sel_aes_i (mem_sel_aes),
        .ext_clk_i     (mem_clk),
        .ext_addr_i    (ext_addr),
        .ext_wdata_i   (ext_wdata),
        .ext_wr_en_i   (ext_wr_en),
        .ext_rdata_o   (ext_rdata),
        .aes_clk_i     (sys_clk),
        .aes_addr_i    (aes_mem_addr),
        .aes_wdata_i   (aes_mem_wdata),
        .aes_wr_en_i   (aes_mem_wr_en),
        .aes_rdata_o   (aes_mem_rdata),
        .mem_clk_o     (ram_clk),
        .mem_addr_o    (ram_addr),
        .mem_wdata_o   (ram_wdata),
        .mem_wr_en_o   (ram_wr_en),
        .mem_rdata_i   (ram_rdata)
    );

    minisoc_memory u_mem (
        .clk     (ram_clk),
        .addr_i  (ram_addr),
        .wdata_i (ram_wdata),
        .wr_en_i (ram_wr_en),
        .rdata_o (ram_rdata)
    );

    // Geração de clocks
    always #2 sys_clk = ~sys_clk;
    always #5 mem_clk = ~mem_clk;

    // -------------------------------------------------------------------------
    // Função auxiliar: carrega N blocos na memória (como usuário externo)
    // -------------------------------------------------------------------------
    task automatic carrega_memoria(input int n_blocos, input logic [31:0] dados [0:1023]);
        @(negedge mem_clk) mem_sel_aes = 1'b0;
        for (int i = 0; i < n_blocos * 4; i++) begin
            @(negedge mem_clk) begin
                ext_addr  = i[9:0];
                ext_wdata = dados[i];
                ext_wr_en = 1'b1;
            end
        end
        @(negedge mem_clk) ext_wr_en = 1'b0;
    endtask

    // -------------------------------------------------------------------------
    // Função auxiliar: confere N blocos na memória contra o gabarito esperado
    // -------------------------------------------------------------------------
    task automatic confere_memoria(
        input string       nome_teste,
        input int          n_blocos,
        input logic [31:0] esperado [0:1023]
    );
        int falhas_locais;
        falhas_locais = 0;
        @(negedge mem_clk) begin
            mem_sel_aes = 1'b0;
            ext_wr_en   = 1'b0;
        end
        for (int i = 0; i < n_blocos * 4; i++) begin
            @(negedge mem_clk) ext_addr = i[9:0];
            @(negedge mem_clk) begin
                if (ext_rdata !== esperado[i]) begin
                    if (falhas_locais < 4)
                        $display("    [FAIL] %s palavra %0d: saiu %h, esperado %h", nome_teste, i, ext_rdata, esperado[i]);
                    falhas_locais++;
                end
            end
        end
        if (falhas_locais == 0)
            $display("  [PASS] %s (%0d bloco(s)) OK!", nome_teste, n_blocos);
        else
            erros += falhas_locais;
    endtask

    // -------------------------------------------------------------------------
    // Função auxiliar: executa 1 operação completa no minisoc_aes_top
    // -------------------------------------------------------------------------
    task automatic executa_aes(
        input logic [2:0]  modo,
        input logic        dec,
        input int          n_blocos
    );
        // Entrega a memória ao AES e dá um pulso de START
        @(negedge sys_clk) begin
            mem_sel_aes    = 1'b1;
            cfg_mode       = modo;
            cfg_decrypt    = dec;
            cfg_num_blocks = n_blocos;
            cfg_start      = 1'b1;
        end
        @(negedge sys_clk) cfg_start = 1'b0;

        // Espera o AES terminar (done == 1)
        wait (aes_done == 1'b1) @(negedge sys_clk) begin
            if (aes_error !== 1'b0 || aes_blocks_done !== n_blocos[8:0]) begin
                $display("    [FAIL] Status incorreto: error=%b blocks_done=%0d (esperado %0d)",
                         aes_error, aes_blocks_done, n_blocos);
                erros++;
            end
            mem_sel_aes = 1'b0;
        end
    endtask

    // -------------------------------------------------------------------------
    // Programa Principal de Testes
    // -------------------------------------------------------------------------
    initial begin
        sys_clk        = 1'b0;
        mem_clk        = 1'b0;
        rst_n          = 1'b0;
        mem_sel_aes    = 1'b0;
        ext_addr       = 10'd0;
        ext_wdata      = 32'h0;
        ext_wr_en      = 1'b0;
        cfg_key        = 128'h2b7e151628aed2a6abf7158809cf4f3c;
        cfg_iv         = 128'h000102030405060708090a0b0c0d0e0f;
        cfg_counter    = 64'h1122334455667788;
        cfg_num_blocks = 32'd0;
        cfg_mode       = 3'b000;
        cfg_decrypt    = 1'b0;
        cfg_start      = 1'b0;

        // Carrega os vetores gerados pelo script Python (scripts/aes_ref_model.py)
        $readmemh("tb/tb_aes_top/vectors/pt_256.hex",     vec_pt);
        $readmemh("tb/tb_aes_top/vectors/ecb_ct_256.hex", vec_ecb_ct);
        $readmemh("tb/tb_aes_top/vectors/cbc_ct_256.hex", vec_cbc_ct);
        $readmemh("tb/tb_aes_top/vectors/ctr_ct_256.hex", vec_ctr_ct);

        #20 rst_n = 1'b1;

        $display("\n=======================================================");
        $display(" [TESTE SEMANA 06] minisoc_aes_top + minisoc_memory");
        $display("=======================================================\n");

        // =====================================================================
        // TESTE 1: Modo ECB (000) — 1, 2 e 256 blocos (Cifragem e Decriptação)
        // =====================================================================
        $display("[TESTE 1] Modo ECB (1, 2 e 256 blocos - Encrypt e Decrypt)");

        // 1 bloco
        carrega_memoria(1, vec_pt);
        executa_aes(3'b000, 1'b0, 1);
        confere_memoria("ECB Encrypt", 1, vec_ecb_ct);
        executa_aes(3'b000, 1'b1, 1);
        confere_memoria("ECB Decrypt", 1, vec_pt);

        // 2 blocos
        carrega_memoria(2, vec_pt);
        executa_aes(3'b000, 1'b0, 2);
        confere_memoria("ECB Encrypt", 2, vec_ecb_ct);
        executa_aes(3'b000, 1'b1, 2);
        confere_memoria("ECB Decrypt", 2, vec_pt);

        // 256 blocos
        carrega_memoria(256, vec_pt);
        executa_aes(3'b000, 1'b0, 256);
        confere_memoria("ECB Encrypt", 256, vec_ecb_ct);
        executa_aes(3'b000, 1'b1, 256);
        confere_memoria("ECB Decrypt", 256, vec_pt);

        // =====================================================================
        // TESTE 2: Modo CBC (001) — 1, 2 e 256 blocos (Cifragem e Decriptação)
        // =====================================================================
        $display("\n[TESTE 2] Modo CBC (1, 2 e 256 blocos - Encrypt e Decrypt)");

        carrega_memoria(1, vec_pt);
        executa_aes(3'b001, 1'b0, 1);
        confere_memoria("CBC Encrypt", 1, vec_cbc_ct);
        executa_aes(3'b001, 1'b1, 1);
        confere_memoria("CBC Decrypt", 1, vec_pt);

        carrega_memoria(2, vec_pt);
        executa_aes(3'b001, 1'b0, 2);
        confere_memoria("CBC Encrypt", 2, vec_cbc_ct);
        executa_aes(3'b001, 1'b1, 2);
        confere_memoria("CBC Decrypt", 2, vec_pt);

        carrega_memoria(256, vec_pt);
        executa_aes(3'b001, 1'b0, 256);
        confere_memoria("CBC Encrypt", 256, vec_cbc_ct);
        executa_aes(3'b001, 1'b1, 256);
        confere_memoria("CBC Decrypt", 256, vec_pt);

        // =====================================================================
        // TESTE 3: Modo CTR (101) — 1, 2 e 256 blocos (Cifragem e Decriptação)
        // =====================================================================
        $display("\n[TESTE 3] Modo CTR (1, 2 e 256 blocos - Encrypt e Decrypt)");

        carrega_memoria(1, vec_pt);
        executa_aes(3'b101, 1'b0, 1);
        confere_memoria("CTR Encrypt", 1, vec_ctr_ct);
        executa_aes(3'b101, 1'b1, 1);
        confere_memoria("CTR Decrypt", 1, vec_pt);

        carrega_memoria(2, vec_pt);
        executa_aes(3'b101, 1'b0, 2);
        confere_memoria("CTR Encrypt", 2, vec_ctr_ct);
        executa_aes(3'b101, 1'b1, 2);
        confere_memoria("CTR Decrypt", 2, vec_pt);

        carrega_memoria(256, vec_pt);
        executa_aes(3'b101, 1'b0, 256);
        confere_memoria("CTR Encrypt", 256, vec_ctr_ct);
        executa_aes(3'b101, 1'b1, 256);
        confere_memoria("CTR Decrypt", 256, vec_pt);

        // =====================================================================
        // TESTE 4: Configurações Inválidas (devem sinalizar ERROR=1 e não rodar)
        // =====================================================================
        $display("\n[TESTE 4] Deteccao de Configuracoes Invalidas (ERROR=1)");

        // 4a. NUM_BLOCKS = 0 (inválido)
        @(negedge sys_clk) begin
            cfg_mode = 3'b000; cfg_num_blocks = 32'd0; cfg_start = 1'b1;
        end
        @(negedge sys_clk) cfg_start = 1'b0;
        @(negedge sys_clk) begin
            if (aes_error === 1'b1 && aes_busy === 1'b0 && aes_blocks_done === 9'd0)
                $display("  [PASS] NUM_BLOCKS=0 sinalizou ERROR=1 sem processar!");
            else begin
                $display("  [FAIL] NUM_BLOCKS=0 nao sinalizou ERROR corretamente!");
                erros++;
            end
        end

        // 4b. NUM_BLOCKS = 257 (inválido)
        @(negedge sys_clk) begin
            cfg_mode = 3'b000; cfg_num_blocks = 32'd257; cfg_start = 1'b1;
        end
        @(negedge sys_clk) cfg_start = 1'b0;
        @(negedge sys_clk) begin
            if (aes_error === 1'b1 && aes_busy === 1'b0 && aes_blocks_done === 9'd0)
                $display("  [PASS] NUM_BLOCKS=257 sinalizou ERROR=1 sem processar!");
            else begin
                $display("  [FAIL] NUM_BLOCKS=257 nao sinalizou ERROR corretamente!");
                erros++;
            end
        end

        // 4c. MODE = 3'b110 (reservado / inválido)
        @(negedge sys_clk) begin
            cfg_mode = 3'b110; cfg_num_blocks = 32'd1; cfg_start = 1'b1;
        end
        @(negedge sys_clk) cfg_start = 1'b0;
        @(negedge sys_clk) begin
            if (aes_error === 1'b1 && aes_busy === 1'b0 && aes_blocks_done === 9'd0)
                $display("  [PASS] MODE=110 (reservado) sinalizou ERROR=1 sem processar!");
            else begin
                $display("  [FAIL] MODE=110 nao sinalizou ERROR corretamente!");
                erros++;
            end
        end

        // 4d. MODE = 3'b111 (reservado / inválido)
        @(negedge sys_clk) begin
            cfg_mode = 3'b111; cfg_num_blocks = 32'd1; cfg_start = 1'b1;
        end
        @(negedge sys_clk) cfg_start = 1'b0;
        @(negedge sys_clk) begin
            if (aes_error === 1'b1 && aes_busy === 1'b0 && aes_blocks_done === 9'd0)
                $display("  [PASS] MODE=111 (reservado) sinalizou ERROR=1 sem processar!");
            else begin
                $display("  [FAIL] MODE=111 nao sinalizou ERROR corretamente!");
                erros++;
            end
        end

        // =====================================================================
        // Resultado Final
        // =====================================================================
        if (erros == 0)
            $display("\n=== PASS: todos os testes da Semana 06 passaram! ===\n");
        else
            $display("\n=== FAIL: %0d erro(s) encontrado(s) ===\n", erros);

        $finish;
    end

    initial begin
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, tb_minisoc_aes_top);
    end

endmodule : tb_minisoc_aes_top
