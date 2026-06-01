`timescale 1ns/1ps

interface fifo_if #(
    parameter DATA_WIDTH = 32
)(input logic clk, input logic rst_n);
    logic [DATA_WIDTH - 1:0] wr_data;
    logic wr_en;

    logic [DATA_WIDTH - 1:0] rd_data;
    logic rd_en;

    logic empty;
    logic full;

    logic almost_empty;
    logic almost_full;

    // Синхронизация тестбенча с тактовым доменом RTL (исключает гонку сигналов)
    clocking cb @(posedge clk);
        default input #1step output #0;
        output wr_data, wr_en, rd_en;
        input  rd_data, empty, full, almost_empty, almost_full;
    endclocking

    modport fifo(
        input  wr_data, wr_en, rd_en,
        output rd_data, empty, full, almost_empty, almost_full
    );
endinterface