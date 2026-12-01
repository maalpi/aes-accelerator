module minisoc_memory (
    input  logic        mem_sel_aes_i,

    input  logic        mem_clk,
    input  logic [9:0]  mem_i_addr,
    input  logic [31:0] mem_i_data,
    input  logic        mem_i_wr_en,
    output logic [31:0] mem_o_data,

    input  logic        aes_clk_i,
    input  logic [9:0]  aes_addr_i,
    input  logic [31:0] aes_wdata_i,
    input  logic        aes_wr_en_i,
    output logic [31:0] aes_rdata_o
);

    logic [31:0] mem [0:1023];

    logic        active_clk;
    logic [9:0]  active_addr;
    logic [31:0] active_wdata;
    logic        active_wr_en;
    logic [31:0] rdata_reg;

    assign active_clk   = (mem_sel_aes_i == 1'b1) ? aes_clk_i   : mem_clk;
    assign active_addr  = (mem_sel_aes_i == 1'b1) ? aes_addr_i  : mem_i_addr;
    assign active_wdata = (mem_sel_aes_i == 1'b1) ? aes_wdata_i : mem_i_data;
    assign active_wr_en = (mem_sel_aes_i == 1'b1) ? aes_wr_en_i : mem_i_wr_en;

    always_ff @(posedge active_clk) begin
        if (active_wr_en) begin
            mem[active_addr] <= active_wdata;
        end else begin
            rdata_reg <= mem[active_addr];
        end
    end

    assign mem_o_data  = rdata_reg;
    assign aes_rdata_o = rdata_reg;

endmodule : minisoc_memory
