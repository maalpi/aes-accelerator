module minisoc_aes_ctrl (
    input  logic         clk,
    input  logic         rst_n,

    // Configurações vindas do SPI
    input  logic [127:0] key_i,
    input  logic [127:0] iv_i,
    input  logic [63:0]  counter_i,
    input  logic [31:0]  num_blocks_i,
    input  logic [2:0]   mode_i,
    input  logic         decrypt_i,
    input  logic         start_i,

    // Status enviados para o SPI
    output logic         busy_o,
    output logic         done_o,
    output logic         error_o,
    output logic [8:0]   blocks_done_o,

    // Interface com a Memória Compartilhada (via minisoc_mem_mux)
    output logic [9:0]   mem_addr_o,
    output logic [31:0]  mem_wdata_o,
    output logic         mem_wr_en_o,
    input  logic [31:0]  mem_rdata_i,

    // Interface de controle com o Datapath (minisoc_aes_dp)
    output logic         dp_start_o,
    output logic         dp_decrypt_o,
    output logic [127:0] dp_key_o,
    output logic [127:0] dp_block_o,
    input  logic [127:0] dp_block_i,
    input  logic         dp_done_i
);

    // Modos implementados na v1.0 (Semana 6)
    localparam logic [2:0] MODE_ECB = 3'b000;
    localparam logic [2:0] MODE_CBC = 3'b001;
    localparam logic [2:0] MODE_CTR = 3'b101;

    // Estados da Máquina de Estados (FSM)
    typedef enum logic [2:0] {
        S_IDLE     = 3'd0, 
        S_READ_REQ = 3'd1, 
        S_READ_CAP = 3'd2, 
        S_PREP_DP  = 3'd3, 
        S_WAIT_DP  = 3'd4, 
        S_WRITE    = 3'd5  
    } state_t;

    state_t state;

    // -------------------------------------------------------------------------
    // 1. Registradores internos
    // -------------------------------------------------------------------------
    logic [127:0] key_reg;
    logic [127:0] iv_reg;
    logic [127:0] chain_reg;      
    logic [63:0]  counter_reg;    
    logic [8:0]   num_blocks_reg; 
    logic [2:0]   mode_reg;
    logic         decrypt_reg;

    logic [8:0]   block_idx;      
    logic [1:0]   word_idx;    

    logic [31:0]  in_w0, in_w1, in_w2, in_w3;
    logic [127:0] in_block;
    logic [127:0] out_block;

    assign in_block = {in_w0, in_w1, in_w2, in_w3};
    assign dp_key_o = key_reg;

    // -------------------------------------------------------------------------
    // 2. Sinais combinacionais da Memória e validação de configuração
    // -------------------------------------------------------------------------
    assign mem_addr_o  = {block_idx[7:0], word_idx};
    assign mem_wr_en_o = (state == S_WRITE);

    always_comb begin
        unique case (word_idx)
            2'd0:    mem_wdata_o = out_block[127:96];
            2'd1:    mem_wdata_o = out_block[95:64];
            2'd2:    mem_wdata_o = out_block[63:32];
            2'd3:    mem_wdata_o = out_block[31:0];
            default: mem_wdata_o = 32'h0;
        endcase
    end

    logic cfg_valida;
    assign cfg_valida = (num_blocks_i >= 32'd1) && (num_blocks_i <= 32'd256) &&
                        (mode_i == MODE_ECB || mode_i == MODE_CBC || mode_i == MODE_CTR);

    // -------------------------------------------------------------------------
    // 3. Máquina de Estados Principal (FSM)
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
            dp_start_o     <= 1'b0;
            dp_decrypt_o   <= 1'b0;
            dp_block_o     <= 128'h0;
            busy_o         <= 1'b0;
            done_o         <= 1'b0;
            error_o        <= 1'b0;
            blocks_done_o  <= 9'd0;
        end else begin
            dp_start_o <= 1'b0;

            unique case (state)
                S_IDLE: begin
                    if (start_i) begin
                        if (!cfg_valida) begin
                            error_o       <= 1'b1;
                            done_o        <= 1'b0;
                            busy_o        <= 1'b0;
                            blocks_done_o <= 9'd0;
                            state         <= S_IDLE;
                        end else begin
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

                S_READ_REQ: begin
                    state <= S_READ_CAP;
                end

                S_READ_CAP: begin
                    unique case (word_idx)
                        2'd0: in_w0 <= mem_rdata_i;
                        2'd1: in_w1 <= mem_rdata_i;
                        2'd2: in_w2 <= mem_rdata_i;
                        2'd3: in_w3 <= mem_rdata_i;
                        default: begin
                        end
                    endcase

                    if (word_idx == 2'd3) begin
                        word_idx <= 2'd0;
                        state    <= S_PREP_DP;
                    end else begin
                        word_idx <= word_idx + 2'd1;
                        state    <= S_READ_REQ;
                    end
                end

                S_PREP_DP: begin
                    if (mode_reg == MODE_ECB) begin
                        dp_decrypt_o <= decrypt_reg;
                        dp_block_o   <= in_block;
                    end else if (mode_reg == MODE_CBC) begin
                        dp_decrypt_o <= decrypt_reg;
                        if (decrypt_reg == 1'b0)
                            dp_block_o <= in_block ^ chain_reg;
                        else
                            dp_block_o <= in_block;
                    end else begin
                        dp_decrypt_o <= 1'b0;
                        dp_block_o   <= iv_reg ^ {64'h0, counter_reg};
                    end

                    dp_start_o <= 1'b1;
                    state      <= S_WAIT_DP;
                end

                S_WAIT_DP: begin
                    if (!dp_start_o && dp_done_i) begin
                        if (mode_reg == MODE_ECB) begin
                            out_block <= dp_block_i;
                        end else if (mode_reg == MODE_CBC) begin
                            if (decrypt_reg == 1'b0) begin
                                out_block <= dp_block_i;
                                chain_reg <= dp_block_i;
                            end else begin
                                out_block <= dp_block_i ^ chain_reg;
                                chain_reg <= in_block;
                            end
                        end else begin
                            out_block   <= in_block ^ dp_block_i;
                            counter_reg <= counter_reg + 64'd1;
                        end

                        word_idx <= 2'd0;
                        state    <= S_WRITE;
                    end
                end

                S_WRITE: begin
                    if (word_idx == 2'd3) begin
                        blocks_done_o <= blocks_done_o + 9'd1;

                        if ((block_idx + 9'd1) == num_blocks_reg) begin
                            busy_o <= 1'b0;
                            done_o <= 1'b1;
                            state  <= S_IDLE;
                        end else begin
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

endmodule : minisoc_aes_ctrl
