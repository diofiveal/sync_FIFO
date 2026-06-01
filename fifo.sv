`timescale 1ns/1ps 

module sync_fifo_core #(
    parameter DATA_WIDTH = 32,
    parameter DEPTH      = 8
) (
    input logic clk,
    input logic rst_n,
    fifo_if.fifo sync_fifo
);
    localparam ADDR_WIDTH = $clog2(DEPTH);

    logic [DATA_WIDTH - 1:0] mem [0: DEPTH - 1];
    
    logic [ADDR_WIDTH : 0] write_ptr;
    logic [ADDR_WIDTH : 0] read_ptr;
    logic [ADDR_WIDTH : 0] fill_count;

    // Логика записи (независимая)
    always_ff @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            write_ptr <= '0;
        end
        else if (sync_fifo.wr_en && !sync_fifo.full) begin
            mem[write_ptr[ADDR_WIDTH - 1:0]] <= sync_fifo.wr_data;
            write_ptr <= write_ptr + 1;
        end
    end

    // Логика чтения (независимая)
    always_ff @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            read_ptr <= '0;
        end
        else if (sync_fifo.rd_en && !sync_fifo.empty) begin
            read_ptr <= read_ptr + 1;
        end
    end

    // FWFT: Моментальная выдача данных
    assign sync_fifo.rd_data = mem[read_ptr[ADDR_WIDTH - 1:0]];
    
    // Статусные флаги
    assign fill_count = write_ptr - read_ptr;
    assign sync_fifo.empty = (write_ptr == read_ptr);
    assign sync_fifo.full  = (write_ptr[ADDR_WIDTH] != read_ptr[ADDR_WIDTH]) && 
                             (write_ptr[ADDR_WIDTH - 1:0] == read_ptr[ADDR_WIDTH-1:0]);
    assign sync_fifo.almost_empty = (fill_count == 1);
    assign sync_fifo.almost_full  = (fill_count == (DEPTH - 1));
endmodule