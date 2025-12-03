module matrix_transpose_tb;
parameter ROW_WIDTH = 512;
parameter NUM_ROWS = 256;
parameter BIT_WIDTH = 2;
parameter NUM_COLS = ROW_WIDTH/BIT_WIDTH;

logic                  clk      = 1'b1;
logic                  rstn     = 1'b0;
logic [ROW_WIDTH-1:0]  data_in  = 'd0;
logic                  data_in_vld = 'd0;
logic [NUM_ROWS*BIT_WIDTH-1:0]  data_out;
logic                  data_out_vld;
integer                received_data = 'd0;
logic [BIT_WIDTH-1:0]  matrix_out[0:NUM_COLS-1][0:NUM_ROWS-1];
logic [BIT_WIDTH-1:0]  matrix_in[0:NUM_ROWS-1][0:NUM_COLS-1];
logic [BIT_WIDTH-1:0]  matrix_in_prev[0:NUM_ROWS-1][0:NUM_COLS-1];

always #5ns clk = ~clk;

matrix_transpose # (
    .ROW_WIDTH (ROW_WIDTH),
    .NUM_ROWS  (NUM_ROWS ),
    .BIT_WIDTH (BIT_WIDTH)
) matrix_transpose_i (
    .*
);

task drive_matrix_input;
begin
    for(int i = 0; i < NUM_ROWS; i++) begin
        for(int j = 0; j < NUM_COLS; j++) begin
            matrix_in[i][j] = $urandom();
        end
        data_in_vld = 'd1;
        data_in = {>>(BIT_WIDTH){matrix_in[i]}};
        
        @(posedge clk) #1ns;
    end
    data_in_vld = 'd0;
    #5ns;
    for(int i = 0; i < NUM_ROWS; i++) begin
        for(int j = 0; j < NUM_COLS; j++) begin
            matrix_in_prev[i][j] = matrix_in[i][j];
        end
    end
end
endtask

initial begin
    #21ns;
    rstn = 1'b1;
    

    
    drive_matrix_input();
    drive_matrix_input();

    
    repeat(100) @(posedge clk);
    drive_matrix_input();
    repeat(100) @(posedge clk);
    drive_matrix_input();
    repeat(1000) @(posedge clk);
    $stop;
end

initial begin
    forever begin
        wait(received_data == NUM_COLS - 1);
        #2ns;
        for(int i = 0; i < NUM_ROWS; i++) begin
            for(int j = 0; j < NUM_COLS; j++) begin
                assert(matrix_in_prev[i][j] == matrix_out[j][i]) else $warning("did not match at matrix input row %d col %d", i, j);
                    
            end
        end
        $display("checking assertion");
        @(posedge clk) #1ns;
    end
end

always_comb begin
    if(data_out_vld) begin
        {>>(BIT_WIDTH){matrix_out[received_data]}} = data_out;
    end
end

always_ff @(posedge clk) begin
    if(!rstn) begin
        received_data <= 'd0;
    end
    else begin
        if(received_data == NUM_COLS - 1) begin
            received_data <= 'd0;
        end
        else if(data_out_vld) begin
            received_data <= received_data + 'd1;
        end
    end
end


endmodule