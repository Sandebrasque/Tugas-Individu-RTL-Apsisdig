`timescale 1ns/1ps

module tick_gen #(
    parameter integer DIV = 50000
) (
    input  logic clk,
    input  logic rst_n,
    output logic tick
);

    localparam integer CW =
        (DIV > 1) ? $clog2(DIV) : 1;

    localparam logic [CW-1:0] TICK_MAX =
        CW'(DIV - 1);

    logic [CW-1:0] tick_cnt;

    // Pulsa tick setiap DIV siklus clock
    assign tick = (tick_cnt == TICK_MAX);

    // Penghitung siklus clock
    always_ff @(posedge clk) begin
        if (!rst_n)
            tick_cnt <= '0;
        else if (tick)
            tick_cnt <= '0;
        else
            tick_cnt <= tick_cnt + 1'b1;
    end

endmodule
