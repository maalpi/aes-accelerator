module minisoc_pll_mock (
    input  logic       clk,         // 2 GHz
    input  logic       rst_n,      
    input  logic       enable_i,    // 1 = liga o PLL (PLL_ENABLE)
    input  logic [1:0] div_sel_i,   // 00=/1, 01=/2, 10=/4, 11=/8 (PLL_DIV_SEL)
    output logic       o_locked,    // 1 = PLL estabilizou (PLL_LOCKED)
    output logic       sys_clk_o    // Clock do sistema liberado para o AES
);

    logic [3:0] lfsr_reg; // registrador do numero pseudoAleatorio

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            lfsr_reg <= 4'b1011; 
        end else begin
            lfsr_reg <= {lfsr_reg[2:0], lfsr_reg[3] ^ lfsr_reg[2]};
        end
    end

    logic [4:0] wait_cnt;
    logic [4:0] wait_target;
    logic       enable_ant;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            enable_ant  <= 1'b0;
            wait_cnt    <= 5'd0;
            wait_target <= 5'd10;
            o_locked    <= 1'b0;
        end else begin
            enable_ant <= enable_i;

            if (!enable_i) begin
                wait_cnt <= 5'd0; //zera o contador 
                o_locked <= 1'b0; // mantem o pll desligado
            end else if (!enable_ant && enable_i) begin
                // Acabou de ligar o enable! Sorteia um alvo entre 8 e 23 ciclos
                wait_target <= {1'b0, lfsr_reg} + 5'd8;
                wait_cnt    <= 5'd0;
                o_locked    <= 1'b0;
            end else if (!o_locked) begin
                // Está contando os ciclos até atingir o alvo sorteado
                if (wait_cnt >= wait_target) begin
                    o_locked <= 1'b1; // Travou!
                end else begin
                    wait_cnt <= wait_cnt + 5'd1;
                end
            end
        end
    end

    logic [2:0] div_cnt; //divisor de clock

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            div_cnt <= 3'd0;
        end else if (!o_locked) begin
            div_cnt <= 3'd0;
        end else begin
            div_cnt <= div_cnt + 3'd1;
        end
    end

    logic clk_escolhido; // libera clock

    always_comb begin
        unique case (div_sel_i)
            2'b00:   clk_escolhido = clk;        // /1 (2.000 GHz)
            2'b01:   clk_escolhido = div_cnt[0]; // /2 (1.000 GHz)
            2'b10:   clk_escolhido = div_cnt[1]; // /4 (500 MHz)
            2'b11:   clk_escolhido = div_cnt[2]; // /8 (250 MHz)
            default: clk_escolhido = clk;
        endcase
    end

    assign sys_clk_o = o_locked ? clk_escolhido : 1'b0;

endmodule : minisoc_pll_mock
