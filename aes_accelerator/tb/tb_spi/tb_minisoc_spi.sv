module tb_minisoc_spi;

    logic         clk;
    logic         rst_n;

    logic         spi_sclk;
    logic         spi_cs_n;
    logic         spi_mosi;
    logic         spi_miso;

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

    logic         mem_sel_aes;
    logic         pll_enable;
    logic [1:0]   pll_div_sel;
    logic         pll_locked;
    logic         sys_clk;

    int           erros = 0;
    logic [31:0]  dado_lido;

    minisoc_spi u_spi (
        .clk               (clk),
        .rst_n             (rst_n),
        .spi_sclk          (spi_sclk),
        .spi_cs_n          (spi_cs_n),
        .spi_mosi          (spi_mosi),
        .spi_miso          (spi_miso),
        .cfg_key_o         (cfg_key),
        .cfg_iv_o          (cfg_iv),
        .cfg_counter_o     (cfg_counter),
        .cfg_num_blocks_o  (cfg_num_blocks),
        .cfg_mode_o        (cfg_mode),
        .cfg_decrypt_o     (cfg_decrypt),
        .cfg_start_o       (cfg_start),
        .aes_busy_i        (aes_busy),
        .aes_done_i        (aes_done),
        .aes_error_i       (aes_error),
        .aes_blocks_done_i (aes_blocks_done),
        .mem_sel_aes_o     (mem_sel_aes),
        .pll_enable_o      (pll_enable),
        .pll_div_sel_o     (pll_div_sel),
        .pll_locked_i      (pll_locked)
    );

    minisoc_pll_mock u_pll (
        .clk       (clk),
        .rst_n     (rst_n),
        .enable_i  (pll_enable),
        .div_sel_i (pll_div_sel),
        .o_locked  (pll_locked),
        .sys_clk_o (sys_clk)
    );

    always #1 clk = ~clk;

    task automatic spi_envia_frame(
        input  logic        rwb,
        input  logic [5:0]  addr,
        input  logic [31:0] data_in,
        output logic [31:0] data_out
    );
        logic [39:0] frame;
        frame    = {rwb, addr, 1'b0, data_in};
        data_out = 32'h0;

        #20 spi_cs_n = 1'b0;

        for (int i = 39; i >= 0; i--) begin
            spi_mosi = frame[i];
            #20 spi_sclk = 1'b1;

            if (i < 32) begin
                data_out[i] = spi_miso;
            end

            #20 spi_sclk = 1'b0; 
        end

        #20 spi_cs_n = 1'b1;
        #20 spi_mosi = 1'b0;
    endtask

    // -------------------------------------------------------------------------
    // Função auxiliar 2: ESCRITA SPI (1 transação com RWb = 0)
    // -------------------------------------------------------------------------
    task automatic spi_write(
        input logic [5:0]  addr,
        input logic [31:0] data
    );
        logic [31:0] lixo;
        spi_envia_frame(1'b0, addr, data, lixo);
    endtask

    // -------------------------------------------------------------------------
    // Função auxiliar 3: LEITURA SPI (2 transações: 1ª seleciona ADDR, 2ª NOP 0x3F)
    // -------------------------------------------------------------------------
    task automatic spi_read(
        input  logic [5:0]  addr,
        output logic [31:0] data
    );
        logic [31:0] lixo;
        spi_envia_frame(1'b1, addr,  32'h0000_0000, lixo); // 1ª transação: pede leitura de "addr"
        spi_envia_frame(1'b1, 6'h3F, 32'h0000_0000, data); // 2ª transação: envia NOP (0x3F) e recebe o valor
    endtask

    // -------------------------------------------------------------------------
    // Programa Principal de Testes
    // -------------------------------------------------------------------------
    initial begin
        clk             = 1'b0;
        rst_n           = 1'b0;
        spi_sclk        = 1'b0;
        spi_cs_n        = 1'b1;
        spi_mosi        = 1'b0;
        aes_busy        = 1'b0;
        aes_done        = 1'b0;
        aes_error       = 1'b0;
        aes_blocks_done = 9'd0;

        #20 rst_n = 1'b1;

        $display("\n=======================================================");
        $display(" [TESTE SEMANA 05] minisoc_spi e minisoc_pll_mock");
        $display("=======================================================\n");


        $display("[TESTE 1] Escrita e leitura dos registradores R/W via SPI");

        // KEY0..KEY3 (0x00 a 0x03)
        spi_write(6'h00, 32'h2b7e1516);
        spi_write(6'h01, 32'h28aed2a6);
        spi_write(6'h02, 32'habf71588);
        spi_write(6'h03, 32'h09cf4f3c);

        // IV0..IV3 (0x04 a 0x07)
        spi_write(6'h04, 32'h00010203);
        spi_write(6'h05, 32'h04050607);
        spi_write(6'h06, 32'h08090a0b);
        spi_write(6'h07, 32'h0c0d0e0f);

        // COUNTER_HI e COUNTER_LO (0x08 e 0x09)
        spi_write(6'h08, 32'h11223344);
        spi_write(6'h09, 32'h55667788);

        // NUM_BLOCKS (0x0A) e AES_CONTROL (0x0B: MODE=3'b101, DECRYPT=1, START=0 -> 5'b101_1_0 = 0x16)
        spi_write(6'h0A, 32'd16);
        spi_write(6'h0B, 32'h0000_0016);

        // Confere a leitura via SPI de cada um
        spi_read(6'h00, dado_lido); if (dado_lido !== 32'h2b7e1516) erros++;
        spi_read(6'h01, dado_lido); if (dado_lido !== 32'h28aed2a6) erros++;
        spi_read(6'h02, dado_lido); if (dado_lido !== 32'habf71588) erros++;
        spi_read(6'h03, dado_lido); if (dado_lido !== 32'h09cf4f3c) erros++;
        spi_read(6'h04, dado_lido); if (dado_lido !== 32'h00010203) erros++;
        spi_read(6'h05, dado_lido); if (dado_lido !== 32'h04050607) erros++;
        spi_read(6'h06, dado_lido); if (dado_lido !== 32'h08090a0b) erros++;
        spi_read(6'h07, dado_lido); if (dado_lido !== 32'h0c0d0e0f) erros++;
        spi_read(6'h08, dado_lido); if (dado_lido !== 32'h11223344) erros++;
        spi_read(6'h09, dado_lido); if (dado_lido !== 32'h55667788) erros++;
        spi_read(6'h0A, dado_lido); if (dado_lido !== 32'd16)       erros++;
        spi_read(6'h0B, dado_lido); if (dado_lido !== 32'h0000_0016) erros++;

        if (erros == 0 && cfg_key === 128'h2b7e151628aed2a6abf7158809cf4f3c)
            $display("  [PASS] KEY0..3, IV0..3, COUNTER, NUM_BLOCKS e AES_CONTROL escritos e lidos OK!");
        else begin
            $display("  [FAIL] Erro na escrita/leitura dos registradores R/W!");
            erros++;
        end

        // =====================================================================
        // TESTE 2: Registradores somente leitura (R) não mudam com escrita
        // =====================================================================
        $display("\n[TESTE 2] Registradores somente leitura (AES_STATUS, VERSION, SYSTEM_STATUS)");

        aes_busy        = 1'b1;
        aes_done        = 1'b1;
        aes_error       = 1'b0;
        aes_blocks_done = 9'd5;

        spi_write(6'h0C, 32'hFFFF_FFFF);
        spi_write(6'h0D, 32'hFFFF_FFFF);
        spi_write(6'h0F, 32'hFFFF_FFFF);

        spi_read(6'h0C, dado_lido);
        if (dado_lido === 32'h0000_002B)
            $display("  [PASS] AES_STATUS (0x0C) protegeu contra escrita e leu %h OK!", dado_lido);
        else begin
            $display("  [FAIL] AES_STATUS leu %h (esperado 0000002b)", dado_lido);
            erros++;
        end

        spi_read(6'h0D, dado_lido);
        if (dado_lido === 32'h0001_0000)
            $display("  [PASS] VERSION (0x0D) protegeu contra escrita e leu %h OK!", dado_lido);
        else begin
            $display("  [FAIL] VERSION leu %h", dado_lido);
            erros++;
        end

        // =====================================================================
        // TESTE 3: Habilitação do PLL via SPI nos 4 divisores até PLL_LOCKED = 1
        // =====================================================================
        $display("\n[TESTE 3] Habilitacao do PLL via SPI nos 4 divisores (/1, /2, /4, /8)");

        for (int div = 0; div < 4; div++) begin
            // Desliga o PLL primeiro (SYSTEM_CONTROL 0x0E = 0)
            spi_write(6'h0E, 32'h0000_0000);
            spi_read(6'h0F, dado_lido);
            if (dado_lido[0] !== 1'b0) erros++;

            spi_write(6'h0E, {28'd0, div[1:0], 1'b1, 1'b0});

            spi_read(6'h0F, dado_lido);
            if (dado_lido[0] === 1'b1)
                $display("  [PASS] Divisor %0d (PLL_DIV_SEL=%b): SYSTEM_STATUS indicou PLL_LOCKED=1!", div, div[1:0]);
            else begin
                $display("  [FAIL] Divisor %0d: PLL_LOCKED nao subiu!", div);
                erros++;
            end
        end

        // =====================================================================
        // Resultado Final
        // =====================================================================
        if (erros == 0)
            $display("\n=== PASS: todos os testes da Semana 05 passaram! ===\n");
        else
            $display("\n=== FAIL: %0d erro(s) encontrado(s) ===\n", erros);

        $finish;
    end

    initial begin
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, tb_minisoc_spi);
    end

endmodule : tb_minisoc_spi
