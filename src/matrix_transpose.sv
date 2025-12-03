
/*
 * @file      matrix_transpose.sv
 * @copyright Copyright (c) 2025 Turion Space. All rights reserved.
 * @author    Chase Whyte (cwhyte@turionspace.com)
 * @date      12/1/2025
 *
 * @brief    perform matrix transpose on string of input matrix rows using two barrel shifters and 
 *           a collection of RAMs. The first matrix row is the first incoming data, and the first matrix column is the
 *           MSB of each incoming row. NUM_ROWS*BIT_WIDTH must be equal to ROW_WIDTH, and this will result in both data_in 
 *           and data_out being the same size. Each column of the incoming matrix row is written into a 
 *           different RAM. This algorithm achieves 100% throughput by pingponging write and read addresses by first
 *           writing in vertical slices, then writing in diagonal slices while reading in diagonal
 *           slices, then writing in vertical slices while reading in vertical slices.
 *
 * @section changelog
 * - 12/1/2025: Chase Whyte - Initial implementation
 *
 */
module matrix_transpose # (
    parameter ROW_WIDTH = 512, //total bitwidth of matrix row
    parameter NUM_ROWS = 512, //number of matrix rows
    parameter BIT_WIDTH = 1   //bitwidth of single piece of data in matrix row
) (
    input  logic                           clk,
    input  logic                           rstn,
    input  logic [ROW_WIDTH-1:0]           data_in,
    input  logic                           data_in_vld,
    output logic [ROW_WIDTH-1:0]           data_out,
    output logic                           data_out_vld
);

localparam NUM_COLS = ROW_WIDTH/BIT_WIDTH; //number of matrix columns

typedef enum logic [1:0] {
    WR_VERT    = 2'd0,
    RD_WR_DIAG = 2'd1,
    RD_WR_VERT = 2'd2,
    WR_DIAG    = 2'd3
} curr_state_enum;

curr_state_enum curr_state;

logic [$clog2(ROW_WIDTH)-1:0] shift_amt_in;
logic [$clog2(ROW_WIDTH)-1:0] shift_amt_out;
logic [$clog2(ROW_WIDTH)-1:0] shift_amt_out_r1;
logic [$clog2(NUM_ROWS)-1:0]  rd_addr[0:NUM_COLS-1];
logic [$clog2(NUM_ROWS)-1:0]  wr_addr[0:NUM_COLS-1];
logic [ROW_WIDTH-1:0]         data_in_right_shift;
logic [ROW_WIDTH-1:0]         data_out_ram;
logic [ROW_WIDTH-1:0]         dummy_in;
logic [ROW_WIDTH-1:0]         dummy_out;


genvar i;
generate
    for(i = 0; i < NUM_COLS; i++) begin
        ram # (
            .DATA_WIDTH(BIT_WIDTH),
            .RAM_DEPTH (NUM_ROWS)
        ) ram_i (
            .clk,
            .rd_addr (rd_addr[i]),
            .wr_addr (wr_addr[i]),
            .wr_en   (data_in_vld),
            .wr_data (data_in_right_shift[ROW_WIDTH-1 - (i*BIT_WIDTH) -: BIT_WIDTH]),
            .rd_data (data_out_ram[ROW_WIDTH-1 - (i*BIT_WIDTH) -: BIT_WIDTH])
        );
    end
endgenerate

always_comb begin
    {dummy_in,data_in_right_shift} = {data_in,data_in} >> shift_amt_in; 
    {data_out, dummy_out}          = {data_out_ram, data_out_ram} << shift_amt_out_r1;
end

always_ff @(posedge clk) begin
    if(!rstn) begin
        curr_state       <= WR_VERT;
        shift_amt_in     <= 'd0;
        shift_amt_out    <= 'd0;
        shift_amt_out_r1 <= 'd0;
        for(int i = 0; i < NUM_COLS; i++) begin
            rd_addr[i] <= i;
        end
        wr_addr      <= '{default: 'd0};
        data_out_vld <= 'd0;
    end
    else begin
        shift_amt_out_r1 <= shift_amt_out;
        case(curr_state)
            WR_VERT: begin
                data_out_vld <= 'd0;
                if(data_in_vld) begin
                    shift_amt_in <= shift_amt_in + BIT_WIDTH;
                    for(int i = 0; i < NUM_COLS; i++) begin
                        wr_addr[i] <= wr_addr[i] + 'd1;
                        if(wr_addr[0] == NUM_COLS - 1) begin
                            wr_addr[i] <= i;
                            rd_addr[i] <= i;
                        end
                    end
                    if(wr_addr[0] == NUM_COLS - 1) begin
                        curr_state <= RD_WR_DIAG;
                    end
                end
            end
            RD_WR_DIAG: begin
                shift_amt_out <= shift_amt_out + BIT_WIDTH;
                data_out_vld  <= 'd1;
                for(int i = 0; i < NUM_COLS; i++) begin
                    rd_addr[i] <= rd_addr[i] - 'd1;
                end
                if(data_in_vld) begin
                    shift_amt_in <= shift_amt_in + BIT_WIDTH;
                    for(int i = 0; i < NUM_COLS; i++) begin
                        wr_addr[i] <= wr_addr[i] - 'd1;
                    end
                end
                if(data_in_vld && wr_addr[0] == 'd1) begin
                    curr_state <= RD_WR_VERT;
                    rd_addr <= '{default: 'd0};
                    wr_addr <= '{default: 'd0};
                end
                else if(rd_addr[0] == 'd1) begin
                    curr_state <= WR_DIAG;
                end
            end
            RD_WR_VERT: begin
                data_out_vld  <= 'd1;
                shift_amt_out <= shift_amt_out + BIT_WIDTH;
                for(int i = 0; i < NUM_COLS; i++) begin
                    rd_addr[i] <= rd_addr[i] + 'd1;
                end
                if(data_in_vld) begin
                    shift_amt_in <= shift_amt_in + BIT_WIDTH;
                    for(int i = 0; i < NUM_COLS; i++) begin
                        wr_addr[i] <= wr_addr[i] + 'd1;
                    end
                end
                if(data_in_vld && wr_addr[0] == NUM_COLS - 1) begin
                    curr_state <= RD_WR_DIAG;
                    for(int i = 0; i < NUM_COLS; i++) begin
                        rd_addr[i] <= i;
                        wr_addr[i] <= i;
                    end
                end
                else if(rd_addr[0] == NUM_COLS - 1) begin
                    curr_state <= WR_VERT;
                end
            end
            WR_DIAG: begin
                data_out_vld <= 'd0;
                if(data_in_vld) begin
                    shift_amt_in <= shift_amt_in + BIT_WIDTH;
                    for(int i = 0; i < NUM_COLS; i++) begin
                        wr_addr[i] <= wr_addr[i] - 'd1;
                    end
                    if(wr_addr[0] == 'd1) begin
                        curr_state <= RD_WR_VERT;
                        wr_addr <= '{default: 'd0};
                        rd_addr <= '{default: 'd0};
                    end
                end
            end
        endcase
    end
end
endmodule