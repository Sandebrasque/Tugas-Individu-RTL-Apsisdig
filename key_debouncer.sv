`timescale 1ns/1ps

module key_debouncer #(
    parameter integer TICKS = 10
) (
    input  logic clk,
    input  logic rst_n,
    input  logic tick,
    input  logic din,
    output logic press
);

    localparam integer DEBW =
        (TICKS > 1) ? $clog2(TICKS) : 1;

    localparam logic [DEBW-1:0] DEB_MAX =
        DEBW'(TICKS - 1);

    logic sync1;
    logic sync2;
    logic key_stable;
    logic [DEBW-1:0] deb_cnt;

    // Sinkronisasi dan debounce tombol
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            sync1      <= 1'b0;
            sync2      <= 1'b0;
            key_stable <= 1'b0;
            press      <= 1'b0;
            deb_cnt    <= '0;
        end else begin
            sync1 <= din;
            sync2 <= sync1;
            press <= 1'b0;

            if (tick) begin
                if (sync2 == key_stable) begin
                    deb_cnt <= '0;
                end else if (deb_cnt == DEB_MAX) begin
                    deb_cnt    <= '0;
                    key_stable <= sync2;
                    press      <= sync2;
                end else begin
                    deb_cnt <= deb_cnt + 1'b1;
                end
            end
        end
    end

endmodule
