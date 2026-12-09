`timescale 1ns/1ps

module sync_fifo #(
    parameter DATA_W = 8,
    parameter DEPTH  = 16, // power of 2 (>= 2)
    parameter ADDR_W = $clog2(DEPTH)
)(
    input  wire              clk,
    input  wire              rst_n,
    input  wire              wr_en,
    input  wire [DATA_W-1:0] wr_data,
    input  wire              rd_en,
    output reg  [DATA_W-1:0] rd_data,
    output wire              full,
    output wire              empty,
    output wire [ADDR_W:0]   count
);

    reg [DATA_W-1:0] mem [0:DEPTH-1];
    reg [ADDR_W:0]   wr_ptr;
    reg [ADDR_W:0]   rd_ptr;

    assign empty = (wr_ptr[ADDR_W:0] == rd_ptr[ADDR_W:0]);
`ifdef BUG_3
    // Deliberate mutation: same MSB check breaks full flag detection
    assign full  = (wr_ptr[ADDR_W-1:0] == rd_ptr[ADDR_W-1:0]) &&
                   (wr_ptr[ADDR_W]     == rd_ptr[ADDR_W]);
`else
    assign full  = (wr_ptr[ADDR_W-1:0] == rd_ptr[ADDR_W-1:0]) &&
                   (wr_ptr[ADDR_W]     != rd_ptr[ADDR_W]);
`endif
    assign count = wr_ptr - rd_ptr;

`ifdef BUG_1
    wire do_wr = wr_en; // Deliberate mutation: ignores full
`else
    wire do_wr = wr_en && !full;
`endif

`ifdef BUG_2
    wire do_rd = rd_en; // Deliberate mutation: ignores empty
`else
    wire do_rd = rd_en && !empty;
`endif

    always @(posedge clk) begin
        if (!rst_n) begin
            wr_ptr  <= {(ADDR_W+1){1'b0}};
            rd_ptr  <= {(ADDR_W+1){1'b0}};
            rd_data <= {DATA_W{1'b0}};
        end else begin
`ifdef BUG_4
            // Deliberate mutation: simultaneous write+read drops the read
            if (do_wr) begin
                mem[wr_ptr[ADDR_W-1:0]] <= wr_data;
                wr_ptr                  <= wr_ptr + 1'b1;
            end else if (do_rd) begin
                rd_data <= mem[rd_ptr[ADDR_W-1:0]];
                rd_ptr  <= rd_ptr + 1'b1;
            end
`else
            if (do_wr && do_rd) begin
                mem[wr_ptr[ADDR_W-1:0]] <= wr_data;
                wr_ptr                  <= wr_ptr + 1'b1;

                rd_data <= mem[rd_ptr[ADDR_W-1:0]];
                rd_ptr  <= rd_ptr + 1'b1;
            end else if (do_wr) begin
                mem[wr_ptr[ADDR_W-1:0]] <= wr_data;
                wr_ptr                  <= wr_ptr + 1'b1;
            end else if (do_rd) begin
                rd_data <= mem[rd_ptr[ADDR_W-1:0]];
                rd_ptr  <= rd_ptr + 1'b1;
            end
`endif
        end
    end

endmodule
