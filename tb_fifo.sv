`timescale 1ns/1ps

module tb_fifo #(
    parameter DATA_WIDTH = 32,
    parameter DEPTH      = 8
) ();
    logic clk = 0;
    logic rst_n;

    // Имя экземпляра строго совпадает с именем порта в RTL модуле
    fifo_if #(.DATA_WIDTH(DATA_WIDTH)) sync_fifo (
        .clk(clk),
        .rst_n(rst_n)
    );

    sync_fifo_core #(
        .DATA_WIDTH(DATA_WIDTH),
        .DEPTH(DEPTH)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .sync_fifo(sync_fifo.fifo)
    );

    always #5 clk = ~clk;

    // Scoreboard: очередь для эталонной проверки
    logic [DATA_WIDTH-1:0] expected_q [$];
    logic [DATA_WIDTH-1:0] exp_data;

    // --- TASKS: Back-to-Back транзакции через Clocking Block ---
    task write_data(input logic [DATA_WIDTH-1:0] data);
        sync_fifo.cb.wr_en   <= 1'b1;
        sync_fifo.cb.wr_data <= data;
        expected_q.push_back(data);
        @(sync_fifo.cb);
        sync_fifo.cb.wr_en   <= 1'b0; // Снимется, только если не будет следующего вызова
    endtask

    task read_data();
        sync_fifo.cb.rd_en <= 1'b1;
        @(sync_fifo.cb);
        sync_fifo.cb.rd_en <= 1'b0;
        
        // Проверяем данные ПОСЛЕ фронта клока.
        // CB содержит именно те данные, которые мы только что "проглотили".
        if (expected_q.size() > 0) begin
            exp_data = expected_q.pop_front();
            if (sync_fifo.cb.rd_data !== exp_data) begin
                $error("Mismatch! Exp: %0h, Act: %0h", exp_data, sync_fifo.cb.rd_data);
            end
        end
    endtask

    // --- СЦЕНАРИЙ ---
    initial begin
        rst_n = 0;
        sync_fifo.cb.wr_en   <= 0;
        sync_fifo.cb.rd_en   <= 0;
        sync_fifo.cb.wr_data <= 0;

        #22 rst_n = 1;
        @(sync_fifo.cb);

        $display("Start test Sync_FIFO (FWFT + Scoreboard)");

        // [Test 1] Проверка empty
        if (sync_fifo.cb.empty !== 1'b1) $error("Error: empty != 1 after reset!");
        read_data(); // Ожидается защита от нелегального чтения
        if (sync_fifo.cb.empty !== 1'b1) $error("Error: empty has broken after reading!");

        // [Test 3] Проверка almost_empty
        write_data(32'hAAAA_1111);
        @(sync_fifo.cb);
        if (sync_fifo.cb.almost_empty !== 1'b1) $error("Error: almost_empty != 1!");
        if (sync_fifo.cb.empty === 1'b1)        $error("Error: empty yet 1!");

        // [Test 4] Заполнение до almost_full
        for (int i = 0; i < DEPTH - 2; i++) begin
            write_data(i);
        end
        @(sync_fifo.cb);
        if (sync_fifo.cb.almost_full !== 1'b1) $error("Error: almost_full != 1!");

        // [Test 2] Проверка full
        write_data(32'hDEAD_BEEF);
        @(sync_fifo.cb);
        if (sync_fifo.cb.full !== 1'b1) $error("Error: full != 1 after full pulling!");
        
        // Нелегальная запись (не пушим в Scoreboard)
        sync_fifo.cb.wr_en   <= 1'b1;
        sync_fifo.cb.wr_data <= 32'hBAD_C0DE;
        @(sync_fifo.cb);
        sync_fifo.cb.wr_en   <= 1'b0;
        if (sync_fifo.cb.full !== 1'b1) $error("Error: full has broken after overflow!");

        // Опустошение и финальная проверка Scoreboard
        while (expected_q.size() > 0) begin
            read_data();
        end

        $display("End");
        $finish();
    end
endmodule