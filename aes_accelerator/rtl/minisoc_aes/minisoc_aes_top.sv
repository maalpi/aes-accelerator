// AES Engine e Controlador de Memória (minisoc_aes_top) — Block Guide Seção 8
//
// O que esse módulo faz (bem simples, passo a passo):
// 1. Espera o sinal start_i == 1.
// 2. Confere se a configuração é válida:
//      - num_blocks_i tem que estar entre 1 e 256.
//      - mode_i tem que ser ECB (000), CBC (001) ou CTR (101) na v1.0.
//      Se for inválida -> acende error_o = 1 e NÃO processa nada!
// 3. Se for válida -> guarda as configurações e entra no loop dos blocos:
//      Para cada bloco (de 0 até num_blocks - 1):
//      - Passo A (S_READ_REQ / S_READ_CAP): lê 4 palavras de 32 bits da memória (128 bits).
//      - Passo B (S_PREP_DP):  prepara a entrada do minisoc_aes_dp conforme ECB, CBC ou CTR.
//      - Passo C (S_WAIT_DP):  espera o minisoc_aes_dp terminar as 10 rodadas (dp_done == 1).
//      - Passo D (S_WRITE):    escreve as 4 palavras do resultado de volta no mesmo lugar (in-place).
// 4. Quando acaba todos os blocos -> desliga busy_o = 0 e acende done_o = 1 (sticky até novo START).
//
// Nota da v1.0 (Semana 6): modos implementados = ECB, CBC e CTR (PCBC, CFB e OFB ficam para a Semana 10).

module minisoc_aes_top (
    input  logic         clk,            // sys_clk (vindo do PLL)
    input  logic         rst_n,          // reset do domínio do sistema (ativo baixo)

    // Configurações vindas do SPI (Seção 6)
    input  logic [127:0] key_i,
    input  logic [127:0] iv_i,
    input  logic [63:0]  counter_i,
    input  logic [31:0]  num_blocks_i,
    input  logic [2:0]   mode_i,
    input  logic         decrypt_i,
    input  logic         start_i,

    // Sinais de Status enviados de volta para o SPI (Seção 8.4)
    output logic         busy_o,
    output logic         done_o,         // sticky até um novo START válido
    output logic         error_o,        // 1 se configuração inválida
    output logic [8:0]   blocks_done_o,  // quantos blocos já foram concluídos (0..256)

    // Interface com a Memória Compartilhada (minisoc_memory)
    output logic [9:0]   mem_addr_o,
    output logic [31:0]  mem_wdata_o,
    output logic         mem_wr_en_o,
    input  logic [31:0]  mem_rdata_i
);

    // Códigos dos modos implementados na Semana 6 (Seção 8.2)
    localparam logic [2:0] MODE_ECB = 3'b000;
    localparam logic [2:0] MODE_CBC = 3'b001;
    localparam logic [2:0] MODE_CTR = 3'b101;

    // Estados da Máquina de Estados (FSM) bem simples de acompanhar:
    typedef enum logic [2:0] {
        S_IDLE     = 3'd0, // Parado esperando start_i
        S_READ_REQ = 3'd1, // Pede 1 palavra para a memória (endereço + wr_en=0)
        S_READ_CAP = 3'd2, // Captura a palavra que saiu da memória (1 ciclo depois)
        S_PREP_DP  = 3'd3, // Monta a entrada do datapath (ECB/CBC/CTR) e dá start no DP
        S_WAIT_DP  = 3'd4, // Espera o minisoc_aes_dp terminar as 10 rodadas
        S_WRITE    = 3'd5  // Escreve as 4 palavras prontas de volta na memória (in-place)
    } state_t;

    state_t state;

    // -------------------------------------------------------------------------
    // 1. Registradores internos (capturados no momento do START válido)
    // -------------------------------------------------------------------------
    logic [127:0] key_reg;
    logic [127:0] iv_reg;
    logic [127:0] chain_reg;      // Guarda o bloco anterior no modo CBC (começa com IV)
    logic [63:0]  counter_reg;    // Contador de 64 bits do modo CTR (soma +1 por bloco)
    logic [8:0]   num_blocks_reg; // Total de blocos (1..256)
    logic [2:0]   mode_reg;
    logic         decrypt_reg;

    // Contadores de qual bloco (0..255) e qual palavra do bloco (0..3) estamos mexendo
    logic [8:0]   block_idx;
    logic [1:0]   word_idx;

    // 4 palavras lidas da memória (juntas formam o bloco de entrada de 128 bits)
    logic [31:0]  in_w0, in_w1, in_w2, in_w3;
    logic [127:0] in_block;
    assign in_block = {in_w0, in_w1, in_w2, in_w3};

    // Bloco de saída de 128 bits pronto para gravar na memória
    logic [127:0] out_block;

    // -------------------------------------------------------------------------
    // 2. Instanciação do Datapath AES-128 (que fizemos na Semana 4!)
    // -------------------------------------------------------------------------
    logic         dp_start;
    logic         dp_decrypt;
    logic [127:0] dp_block_in;
    logic [127:0] dp_block_out;
    logic         dp_busy;
    logic         dp_done;

    minisoc_aes_dp u_aes_dp (
        .clk       (clk),
        .rst_n     (rst_n),
        .start_i   (dp_start),
        .decrypt_i (dp_decrypt),
        .key_i     (key_reg),
        .block_i   (dp_block_in),
        .block_o   (dp_block_out),
        .busy_o    (dp_busy),
        .done_o    (dp_done)
    );

    // -------------------------------------------------------------------------
    // 3. Sinais de controle da Memória (combinacionais a partir do estado atual)
    //    Endereço = (block_idx * 4) + word_idx = {block_idx[7:0], word_idx}
    // -------------------------------------------------------------------------
    assign mem_addr_o  = {block_idx[7:0], word_idx};
    assign mem_wr_en_o = (state == S_WRITE);

    always_comb begin
        unique case (word_idx)
            2'd0:    mem_wdata_o = out_block[127:96]; // Word 0
            2'd1:    mem_wdata_o = out_block[95:64];  // Word 1
            2'd2:    mem_wdata_o = out_block[63:32];  // Word 2
            2'd3:    mem_wdata_o = out_block[31:0];   // Word 3
            default: mem_wdata_o = 32'h0;
        endcase
    end

    // Verifica se a configuração recebida no START é válida
    logic cfg_valida;
    assign cfg_valida = (num_blocks_i >= 32'd1) && (num_blocks_i <= 32'd256) &&
                        (mode_i == MODE_ECB || mode_i == MODE_CBC || mode_i == MODE_CTR);

    // -------------------------------------------------------------------------
    // 4. Máquina de Estados Principal (FSM)
    // -------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state          <= S_IDLE;
            key_reg        <= 128'h0;
            iv_reg         <= 128'h0;
            chain_reg      <= 128'h0;
            counter_reg    <= 64'h0;
            num_blocks_reg <= 9'd0;
            mode_reg       <= 3'b000;
            decrypt_reg    <= 1'b0;
            block_idx      <= 9'd0;
            word_idx       <= 2'd0;
            in_w0          <= 32'h0;
            in_w1          <= 32'h0;
            in_w2          <= 32'h0;
            in_w3          <= 32'h0;
            out_block      <= 128'h0;
            dp_start       <= 1'b0;
            dp_decrypt     <= 1'b0;
            dp_block_in    <= 128'h0;
            busy_o         <= 1'b0;
            done_o         <= 1'b0;
            error_o        <= 1'b0;
            blocks_done_o  <= 9'd0;
        end else begin
            // Por padrão, dp_start volta para 0 (pulso de 1 ciclo)
            dp_start <= 1'b0;

            unique case (state)
                // -------------------------------------------------------------
                // Estado 0: Parado esperando o comando START
                // -------------------------------------------------------------
                S_IDLE: begin
                    if (start_i) begin
                        if (!cfg_valida) begin
                            // Configuração inválida! Sinaliza ERROR e não processa nada
                            error_o       <= 1'b1;
                            done_o        <= 1'b0;
                            busy_o        <= 1'b0;
                            blocks_done_o <= 9'd0;
                            state         <= S_IDLE;
                        end else begin
                            // Configuração válida! Captura todos os parâmetros e começa
                            key_reg        <= key_i;
                            iv_reg         <= iv_i;
                            chain_reg      <= iv_i;
                            counter_reg    <= counter_i;
                            num_blocks_reg <= num_blocks_i[8:0];
                            mode_reg       <= mode_i;
                            decrypt_reg    <= decrypt_i;
                            block_idx      <= 9'd0;
                            word_idx       <= 2'd0;
                            blocks_done_o  <= 9'd0;
                            busy_o         <= 1'b1;
                            done_o         <= 1'b0;
                            error_o        <= 1'b0;
                            state          <= S_READ_REQ;
                        end
                    end
                end

                // -------------------------------------------------------------
                // Estado 1: Pede a palavra atual para a memória síncrona
                // -------------------------------------------------------------
                S_READ_REQ: begin
                    state <= S_READ_CAP;
                end

                // -------------------------------------------------------------
                // Estado 2: Captura a palavra que acabou de sair da memória
                // -------------------------------------------------------------
                S_READ_CAP: begin
                    unique case (word_idx)
                        2'd0: in_w0 <= mem_rdata_i;
                        2'd1: in_w1 <= mem_rdata_i;
                        2'd2: in_w2 <= mem_rdata_i;
                        2'd3: in_w3 <= mem_rdata_i;
                        default: ;
                    endcase

                    if (word_idx == 2'd3) begin
                        // Já leu as 4 palavras (128 bits completos)!
                        word_idx <= 2'd0;
                        state    <= S_PREP_DP;
                    end else begin
                        word_idx <= word_idx + 2'd1;
                        state    <= S_READ_REQ;
                    end
                end

                // -------------------------------------------------------------
                // Estado 3: Prepara a entrada do AES conforme o modo (ECB/CBC/CTR)
                // -------------------------------------------------------------
                S_PREP_DP: begin
                    if (mode_reg == MODE_ECB) begin
                        dp_decrypt  <= decrypt_reg;
                        dp_block_in <= in_block;
                    end else if (mode_reg == MODE_CBC) begin
                        dp_decrypt  <= decrypt_reg;
                        if (decrypt_reg == 1'b0)
                            dp_block_in <= in_block ^ chain_reg; // CBC Cifragem: XOR antes
                        else
                            dp_block_in <= in_block;             // CBC Decriptação: XOR depois
                    end else begin
                        // MODE_CTR: sempre usa AES encrypt sobre (IV XOR contador de 64 bits)
                        dp_decrypt  <= 1'b0;
                        dp_block_in <= iv_reg ^ {64'h0, counter_reg};
                    end

                    dp_start <= 1'b1; // Dá Play no minisoc_aes_dp!
                    state    <= S_WAIT_DP;
                end

                // -------------------------------------------------------------
                // Estado 4: Espera o minisoc_aes_dp terminar as 10 rodadas
                // -------------------------------------------------------------
                S_WAIT_DP: begin
                    // Espera dp_start voltar a 0 e dp_done subir para 1
                    if (!dp_start && dp_done) begin
                        if (mode_reg == MODE_ECB) begin
                            out_block <= dp_block_out;
                        end else if (mode_reg == MODE_CBC) begin
                            if (decrypt_reg == 1'b0) begin
                                out_block <= dp_block_out;
                                chain_reg <= dp_block_out;       // próximo bloco usa esse texto cifrado
                            end else begin
                                out_block <= dp_block_out ^ chain_reg; // CBC Decriptação: XOR depois
                                chain_reg <= in_block;           // próximo bloco usa o cifrado de entrada
                            end
                        end else begin
                            // MODE_CTR: faz XOR do fluxo criptografado com o bloco de entrada
                            out_block   <= in_block ^ dp_block_out;
                            counter_reg <= counter_reg + 64'd1;  // incrementa o contador para o próximo bloco
                        end

                        word_idx <= 2'd0;
                        state    <= S_WRITE;
                    end
                end

                // -------------------------------------------------------------
                // Estado 5: Escreve as 4 palavras prontas de volta na memória
                // -------------------------------------------------------------
                S_WRITE: begin
                    if (word_idx == 2'd3) begin
                        blocks_done_o <= blocks_done_o + 9'd1;

                        if ((block_idx + 9'd1) == num_blocks_reg) begin
                            // Terminou TODOS os blocos!
                            busy_o <= 1'b0;
                            done_o <= 1'b1; // Fica em 1 (sticky) até um novo START
                            state  <= S_IDLE;
                        end else begin
                            // Passa para o próximo bloco
                            block_idx <= block_idx + 9'd1;
                            word_idx  <= 2'd0;
                            state     <= S_READ_REQ;
                        end
                    end else begin
                        word_idx <= word_idx + 2'd1;
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule : minisoc_aes_top
