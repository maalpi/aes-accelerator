module minisoc_aes_top (
    input  logic         clk,
    input  logic         rst_n,

    input  logic [127:0] key_i,
    input  logic [127:0] iv_i,
    input  logic [63:0]  counter_i,
    input  logic [31:0]  num_blocks_i,
    input  logic [2:0]   mode_i,
    input  logic         decrypt_i,
    input  logic         start_i,

    output logic         busy_o,
    output logic         done_o,
    output logic         error_o,
    output logic [8:0]   blocks_done_o,

    output logic [9:0]   mem_addr_o,
    output logic [31:0]  mem_wdata_o,
    output logic         mem_wr_en_o,
    input  logic [31:0]  mem_rdata_i
);

    logic         dp_start;
    logic         dp_decrypt;
    logic [127:0] dp_key;
    logic [127:0] dp_block_in;
    logic [127:0] dp_block_out;
    logic         dp_busy;
    logic         dp_done;

    minisoc_aes_ctrl u_aes_ctrl (
        .clk           (clk),
        .rst_n         (rst_n),
        .key_i         (key_i),
        .iv_i          (iv_i),
        .counter_i     (counter_i),
        .num_blocks_i  (num_blocks_i),
        .mode_i        (mode_i),
        .decrypt_i     (decrypt_i),
        .start_i       (start_i),
        .busy_o        (busy_o),
        .done_o        (done_o),
        .error_o       (error_o),
        .blocks_done_o (blocks_done_o),
        .mem_addr_o    (mem_addr_o),
        .mem_wdata_o   (mem_wdata_o),
        .mem_wr_en_o   (mem_wr_en_o),
        .mem_rdata_i   (mem_rdata_i),
        .dp_start_o    (dp_start),
        .dp_decrypt_o  (dp_decrypt),
        .dp_key_o      (dp_key),
        .dp_block_o    (dp_block_in),
        .dp_block_i    (dp_block_out),
        .dp_done_i     (dp_done)
    );

    // 2. Datapath AES-128 (10 rodadas)
    minisoc_aes_dp u_aes_dp (
        .clk       (clk),
        .rst_n     (rst_n),
        .start_i   (dp_start),
        .decrypt_i (dp_decrypt),
        .key_i     (dp_key),
        .block_i   (dp_block_in),
        .block_o   (dp_block_out),
        .busy_o    (dp_busy),
        .done_o    (dp_done)
    );

endmodule : minisoc_aes_top
