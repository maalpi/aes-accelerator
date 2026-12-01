module minisoc_spi (
    input  logic         clk,
    input  logic         rst_n,

    // Interface Externa SPI (Mode 0: CPOL=0, CPHA=0, até 25 MHz)
    input  logic         spi_sclk,
    input  logic         spi_cs_n, // 1 = n esta faland cm o spi, 1 nao esta 
    input  logic         spi_mosi,
    output logic         spi_miso,

    // Saídas de Configuração para o AES Engine (Seção 6)
    output logic [127:0] cfg_key_o, 
    output logic [127:0] cfg_iv_o, // previsto para ser feito na seman 6
    output logic [63:0]  cfg_counter_o,
    output logic [31:0]  cfg_num_blocks_o,
    output logic [2:0]   cfg_mode_o, // se é ECB, CBC OU CTR
    output logic         cfg_decrypt_o,
    output logic         cfg_start_o,      // Pulso de 1 ciclo (write-one-pulse)

    // Entradas de Status vindas do AES Engine (Seção 6.2)
    input  logic         aes_busy_i, // se esta trabalhando
    input  logic         aes_done_i, // se acabou 
    input  logic         aes_error_i, // se usuario configurou algo invalido
    input  logic [8:0]   aes_blocks_done_i, //quantos blocos ja foram concluidos

    // Saídas e Entradas de Controle do Sistema / PLL / Memória (Seção 6.3)
    output logic         mem_sel_aes_o,
    output logic         pll_enable_o,
    output logic [1:0]   pll_div_sel_o,
    input  logic         pll_locked_i
);

    // Constante de versão do Front-End (Registrador VERSION 0x0D = v1.0.0)
    localparam logic [31:0] FRONTEND_VERSION = 32'h0001_0000;

    // =========================================================================
    // PARTE 1: Recepção Serial no domínio spi_sclk (borda de SUBIDA)
    // =========================================================================
    logic [39:0] rx_shift;       // Registrador de deslocamento que junta os bits do MOSI
    logic [5:0]  bit_cnt;        // Conta quantos bits já chegaram (0 até 39)
    logic [39:0] captured_frame; // Guarda o frame fechado de 40 bits quando termina
    logic        spi_toggle;     // Muda de 0->1 ou 1->0 a cada frame de 40 bits completo

    always_ff @(posedge spi_sclk or negedge rst_n) begin
        if (!rst_n) begin
            rx_shift       <= 40'h0;
            bit_cnt        <= 6'd0;
            captured_frame <= 40'h0;
            spi_toggle     <= 1'b0;
        end else if (!spi_cs_n) begin
            // append na lista rx_shift o bit novo de entrada spo_mosi
            rx_shift <= {rx_shift[38:0], spi_mosi};

            if (bit_cnt == 6'd39) begin
                // chegou no bit 40, o spi_toggle mudou de valor e os 3 flipflop entendem
                // começam a gravar ou a ler o valor do registrador, depende do comando
                captured_frame <= {rx_shift[38:0], spi_mosi};
                spi_toggle     <= ~spi_toggle;
                bit_cnt        <= 6'd0;
            end else begin
                bit_cnt <= bit_cnt + 6'd1;
            end
        end
    end

    // =========================================================================
    // PARTE 2: Transmissão Serial no domínio spi_sclk (borda de DESCIDA)
    // =========================================================================
    logic [31:0] read_data_reg; // Valor preparado pelo banco de registradores na 1ª transação

    always_ff @(negedge spi_sclk or negedge rst_n) begin
        if (!rst_n) begin
            spi_miso <= 1'b0;
        end else if (spi_cs_n) begin
            spi_miso <= 1'b0;
        end else begin
            // Nos primeiros 8 bits (cabeçalho: RWb + ADDR + RSV), MISO fica em 0.
            // Nos últimos 32 bits (bit_cnt de 8 a 39), envia os 32 bits de read_data_reg (MSB-first).
            if (bit_cnt >= 6'd8 && bit_cnt <= 6'd39) begin
                spi_miso <= read_data_reg[6'd39 - bit_cnt];
            end else begin
                spi_miso <= 1'b0;
            end
        end
    end

    // Sincronizacao, quando chega os 40 bits avisa para salvar no registrador
    logic toggle_ff1, toggle_ff2, toggle_ff3;
    logic frame_ready;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            toggle_ff1 <= 1'b0;
            toggle_ff2 <= 1'b0;
            toggle_ff3 <= 1'b0;
        end else begin
            toggle_ff1 <= spi_toggle; 
            toggle_ff2 <= toggle_ff1; 
            toggle_ff3 <= toggle_ff2; 
        end
    end

    // se ff2 é diferente do ff3 significa que acabaou de enviar os 40bits
    assign frame_ready = (toggle_ff2 ^ toggle_ff3);

    logic        frame_rwb;
    logic [5:0]  frame_addr;
    logic [31:0] frame_data;

    assign frame_rwb  = captured_frame[39];
    assign frame_addr = captured_frame[38:33];
    assign frame_data = captured_frame[31:0];

    // =========================================================================
    // PARTE 4: Banco de Registradores no domínio clk (Seção 6)
    // =========================================================================
    logic [31:0] reg_key0, reg_key1, reg_key2, reg_key3;
    logic [31:0] reg_iv0,  reg_iv1,  reg_iv2,  reg_iv3;
    logic [31:0] reg_counter_hi, reg_counter_lo;
    logic [31:0] reg_num_blocks;
    logic [2:0]  reg_mode;
    logic        reg_decrypt;
    logic        reg_mem_sel_aes;
    logic        reg_pll_enable;
    logic [1:0]  reg_pll_div_sel;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            reg_key0        <= 32'h0;
            reg_key1        <= 32'h0;
            reg_key2        <= 32'h0;
            reg_key3        <= 32'h0;
            reg_iv0         <= 32'h0;
            reg_iv1         <= 32'h0;
            reg_iv2         <= 32'h0;
            reg_iv3         <= 32'h0;
            reg_counter_hi  <= 32'h0;
            reg_counter_lo  <= 32'h0;
            reg_num_blocks  <= 32'h0;
            reg_mode        <= 3'b000;
            reg_decrypt     <= 1'b0;
            cfg_start_o     <= 1'b0;
            reg_mem_sel_aes <= 1'b0;
            reg_pll_enable  <= 1'b0;
            reg_pll_div_sel <= 2'b00;
            read_data_reg   <= 32'h0;
        end else begin
            // Por padrão, START fica em 0 (pois é write-one-pulse: dura apenas 1 ciclo de clk)
            cfg_start_o <= 1'b0;

            if (frame_ready) begin
                if (frame_rwb == 1'b0) begin
                    // Operação de ESCRITA (RWb == 0)
                    unique case (frame_addr)
                        6'h00: reg_key0       <= frame_data;
                        6'h01: reg_key1       <= frame_data;
                        6'h02: reg_key2       <= frame_data;
                        6'h03: reg_key3       <= frame_data;
                        6'h04: reg_iv0        <= frame_data;
                        6'h05: reg_iv1        <= frame_data;
                        6'h06: reg_iv2        <= frame_data;
                        6'h07: reg_iv3        <= frame_data;
                        6'h08: reg_counter_hi <= frame_data;
                        6'h09: reg_counter_lo <= frame_data;
                        6'h0A: reg_num_blocks <= frame_data;
                        6'h0B: begin // guarda 3 config em uma gavetta
                            reg_mode    <= frame_data[4:2]; 
                            reg_decrypt <= frame_data[1];
                            cfg_start_o <= frame_data[0];
                        end
                        6'h0E: begin // guarda 3 config em uma gaveta tambem
                            reg_pll_div_sel <= frame_data[3:2];
                            reg_pll_enable  <= frame_data[1];
                            reg_mem_sel_aes <= frame_data[0];
                        end
                        default: begin
                        end
                    endcase
                end else begin
                    // Operação de LEITURA (RWb == 1)
                    unique case (frame_addr)
                        6'h00: read_data_reg <= reg_key0;
                        6'h01: read_data_reg <= reg_key1;
                        6'h02: read_data_reg <= reg_key2;
                        6'h03: read_data_reg <= reg_key3;
                        6'h04: read_data_reg <= reg_iv0;
                        6'h05: read_data_reg <= reg_iv1;
                        6'h06: read_data_reg <= reg_iv2;
                        6'h07: read_data_reg <= reg_iv3;
                        6'h08: read_data_reg <= reg_counter_hi;
                        6'h09: read_data_reg <= reg_counter_lo;
                        6'h0A: read_data_reg <= reg_num_blocks;
                        6'h0B: read_data_reg <= {27'd0, reg_mode, reg_decrypt, 1'b0}; 
                        6'h0C: read_data_reg <= {20'd0, aes_blocks_done_i, aes_error_i, aes_done_i, aes_busy_i}; 
                        6'h0D: read_data_reg <= FRONTEND_VERSION; 
                        6'h0E: read_data_reg <= {28'd0, reg_pll_div_sel, reg_pll_enable, reg_mem_sel_aes}; 
                        6'h0F: read_data_reg <= {31'd0, pll_locked_i}; 
                        default: read_data_reg <= 32'h0;
                    endcase
                end
            end
        end
    end

    assign cfg_key_o        = {reg_key0, reg_key1, reg_key2, reg_key3};
    assign cfg_iv_o         = {reg_iv0,  reg_iv1,  reg_iv2,  reg_iv3};
    assign cfg_counter_o    = {reg_counter_hi, reg_counter_lo};
    assign cfg_num_blocks_o = reg_num_blocks;
    assign cfg_mode_o       = reg_mode;
    assign cfg_decrypt_o    = reg_decrypt;
    assign mem_sel_aes_o    = reg_mem_sel_aes;
    assign pll_enable_o     = reg_pll_enable;
    assign pll_div_sel_o    = reg_pll_div_sel;

endmodule : minisoc_spi
