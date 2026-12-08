module minisoc_memory (
    input  logic        clk,     
    input  logic [9:0]  addr_i,  
    input  logic [31:0] wdata_i, 
    input  logic        wr_en_i, 
    output logic [31:0] rdata_o  
);

    // Vetor físico de 1024 palavras de 32 bits (sem reset!)
    logic [31:0] mem [0:1023];

    // Leitura e escrita síncronas (single-port)
    always_ff @(posedge clk) begin
        if (wr_en_i) begin
            mem[addr_i] <= wdata_i;
        end else begin
            rdata_o <= mem[addr_i];
        end
    end

endmodule : minisoc_memory
