module ram # (
    parameter DATA_WIDTH = 32,
    parameter RAM_DEPTH  = 512
) (
    input  logic                         clk,
    input  logic [$clog2(RAM_DEPTH)-1:0] rd_addr,
    input  logic [$clog2(RAM_DEPTH)-1:0] wr_addr,
    input  logic                         wr_en,
    input  logic [DATA_WIDTH-1:0]        wr_data,
    output logic [DATA_WIDTH-1:0]        rd_data
);

logic [DATA_WIDTH-1:0] mem[0:RAM_DEPTH-1];
// READ-FIRST (old data) - typical inference
always_ff @(posedge clk) begin
    if (wr_en) 
        mem[wr_addr] <= wr_data;
    rd_data          <= mem[rd_addr];  // Reads before write completes
end

endmodule