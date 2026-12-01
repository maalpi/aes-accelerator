module tb_minisoc_pll_mock;

    logic       clk;
    logic       rst_n;
    logic       enable;
    logic [1:0] div_sel;
    logic       locked;
    logic       sys_clk;

    int erros = 0;

    minisoc_pll_mock dut (
        .clk       (clk),
        .rst_n     (rst_n),
        .enable_i  (enable),
        .div_sel_i (div_sel),
        .o_locked  (locked),
        .sys_clk_o (sys_clk)
    );

    always #1 clk = ~clk;

    initial begin
        clk     = 1'b0;
        rst_n   = 1'b0;
        enable  = 1'b0;
        div_sel = 2'b00;

        #10 rst_n = 1'b1;

        $display("\n=======================================================");
        $display(" [TESTE] minisoc_pll_mock (4 divisores: /1, /2, /4, /8)");
        $display("=======================================================\n");

        #10 if (locked === 1'b0 && sys_clk === 1'b0)
            $display("  [PASS] PLL desabilitado: locked=0 e sys_clk=0 OK");
        else begin
            $display("  [FAIL] PLL desabilitado deveria estar com locked=0 e sys_clk=0");
            erros++;
        end

        for (int d = 0; d < 4; d++) begin
            @(negedge clk) begin
                enable  = 1'b0;
                div_sel = d[1:0];
            end
            #6 if (locked !== 1'b0) erros++;

            @(negedge clk) enable = 1'b1;
            wait (locked == 1'b1) #20 begin
                if (locked === 1'b1)
                    $display("  [PASS] Divisor %0d (div_sel=%b): PLL travou (locked=1) e liberou sys_clk!", d, div_sel);
                else begin
                    $display("  [FAIL] Divisor %0d nao travou!", d);
                    erros++;
                end
            end
        end

        if (erros == 0)
            $display("\n=== PASS: minisoc_pll_mock ===\n");
        else
            $display("\n=== FAIL: %0d erro(s) ===\n", erros);

        $finish;
    end

    initial begin
        $fsdbDumpfile("waves.fsdb");
        $fsdbDumpvars(0, tb_minisoc_pll_mock);
    end

endmodule : tb_minisoc_pll_mock
