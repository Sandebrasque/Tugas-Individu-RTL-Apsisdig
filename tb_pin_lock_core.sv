`timescale 1ns/1ps

module tb_pin_lock_core;

    // Parameter simulasi
    localparam integer PIN_LEN        = 4;
    localparam integer MAX_TRIES      = 3;
    localparam integer TICK_DIV       = 2;
    localparam integer DEBOUNCE_TICKS = 2;
    localparam integer LOCKOUT_TICKS  = 40;
    localparam integer RELOCK_TICKS   = 160;

    localparam logic [15:0] DEFAULT_PIN = 16'h1234;

    // Sinyal input
    logic clk;
    logic rst_n;
    logic key_down;
    logic [3:0] key_code;
    logic lock_cmd;
    logic set_pin_req;
    logic admin_reset;

    // Sinyal output
    wire unlocked;
    wire locked_out;
    wire error_pulse;
    wire valid;
    wire busy;
    wire programming;
    wire [3:0] digits;
    wire [3:0] fail_count;

    // Variabel pembacaan file
    integer fd;
    integer result;
    integer total_test;
    integer total_pass;
    integer total_error;

    integer test_id;
    integer command;
    integer data_in;

    integer exp_unlocked;
    integer exp_locked_out;
    integer exp_programming;
    integer exp_digits;
    integer exp_fail_count;
    integer exp_valid;
    integer exp_error;
    integer exp_busy;

    logic seen_valid;
    logic seen_error;

    // Instansiasi Device Under Test
    pin_lock_core #(
        .PIN_LEN        (PIN_LEN),
        .MAX_TRIES      (MAX_TRIES),
        .TICK_DIV       (TICK_DIV),
        .DEBOUNCE_TICKS (DEBOUNCE_TICKS),
        .LOCKOUT_TICKS  (LOCKOUT_TICKS),
        .RELOCK_TICKS   (RELOCK_TICKS),
        .DEFAULT_PIN    (DEFAULT_PIN)
    ) u_dut (
        .clk         (clk),
        .rst_n       (rst_n),
        .key_down    (key_down),
        .key_code    (key_code),
        .lock_cmd    (lock_cmd),
        .set_pin_req (set_pin_req),
        .admin_reset (admin_reset),
        .unlocked    (unlocked),
        .locked_out  (locked_out),
        .error_pulse (error_pulse),
        .valid       (valid),
        .busy        (busy),
        .programming (programming),
        .digits      (digits),
        .fail_count  (fail_count)
    );

    // Clock 50 MHz
    initial begin
        clk = 1'b0;
        forever #10 clk = ~clk;
    end

    // Menunggu sejumlah siklus clock
    // sekaligus mencatat pulsa valid dan error
    task automatic step_cycles(input integer n);
        integer i;
        begin
            for (i = 0; i < n; i = i + 1) begin
                @(negedge clk);

                if (valid)
                    seen_valid = 1'b1;

                if (error_pulse)
                    seen_error = 1'b1;
            end
        end
    endtask

    // Reset sistem
    task automatic reset_system;
        begin
            rst_n       = 1'b0;
            key_down    = 1'b0;
            key_code    = 4'hF;
            lock_cmd    = 1'b0;
            set_pin_req = 1'b0;
            admin_reset = 1'b0;

            step_cycles(5);

            rst_n = 1'b1;

            step_cycles(5);
        end
    endtask

    // Simulasi penekanan tombol
    task automatic press_key(input logic [3:0] code);
        begin
            key_code = code;
            key_down = 1'b1;

            step_cycles(10);

            key_down = 1'b0;

            step_cycles(10);

            key_code = 4'hF;
        end
    endtask

    // Memasukkan empat digit PIN
    task automatic enter_pin(input logic [15:0] pin);
        begin
            press_key(pin[15:12]);
            press_key(pin[11:8]);
            press_key(pin[7:4]);
            press_key(pin[3:0]);
        end
    endtask

    // Perintah mengunci kembali
    task automatic manual_lock;
        begin
            lock_cmd = 1'b1;
            step_cycles(1);

            lock_cmd = 1'b0;
            step_cycles(2);
        end
    endtask

    // Permintaan penggantian PIN
    task automatic request_new_pin;
        begin
            set_pin_req = 1'b1;
            step_cycles(1);

            set_pin_req = 1'b0;
            step_cycles(2);
        end
    endtask

    // Reset administrator
    task automatic administrator_reset;
        begin
            admin_reset = 1'b1;
            step_cycles(1);

            admin_reset = 1'b0;
            step_cycles(3);
        end
    endtask

    // Simulasi bouncing tombol
    task automatic bounce_key(input logic [3:0] code);
        begin
            key_code = code;

            key_down = 1'b1;
            step_cycles(1);

            key_down = 1'b0;
            step_cycles(10);

            key_code = 4'hF;
        end
    endtask

    // Pemeriksaan output
    task automatic check_result;
        begin
            total_test = total_test + 1;

            if (
                (unlocked    === exp_unlocked[0]) &&
                (locked_out  === exp_locked_out[0]) &&
                (programming === exp_programming[0]) &&
                (digits      === exp_digits[3:0]) &&
                (fail_count  === exp_fail_count[3:0]) &&
                (seen_valid  === exp_valid[0]) &&
                (seen_error  === exp_error[0]) &&
                (busy        === exp_busy[0])
            ) begin

                total_pass = total_pass + 1;

                $display(
                    "[PASS] Test %0d | Command=%0d | Data=%h",
                    test_id, command, data_in[15:0]
                );

            end else begin

                total_error = total_error + 1;

                $display("[FAIL] Test %0d", test_id);

                $display(
                    "unlocked    : actual=%b expected=%0d",
                    unlocked, exp_unlocked
                );

                $display(
                    "locked_out  : actual=%b expected=%0d",
                    locked_out, exp_locked_out
                );

                $display(
                    "programming : actual=%b expected=%0d",
                    programming, exp_programming
                );

                $display(
                    "digits      : actual=%0d expected=%0d",
                    digits, exp_digits
                );

                $display(
                    "fail_count  : actual=%0d expected=%0d",
                    fail_count, exp_fail_count
                );

                $display(
                    "valid       : actual=%b expected=%0d",
                    seen_valid, exp_valid
                );

                $display(
                    "error_pulse : actual=%b expected=%0d",
                    seen_error, exp_error
                );

                $display(
                    "busy        : actual=%b expected=%0d",
                    busy, exp_busy
                );

            end
        end
    endtask

    // Proses simulasi utama
    initial begin

        $dumpfile("tb/pin_lock_core.vcd");
        $dumpvars(0, tb_pin_lock_core);

        rst_n       = 1'b0;
        key_down    = 1'b0;
        key_code    = 4'hF;
        lock_cmd    = 1'b0;
        set_pin_req = 1'b0;
        admin_reset = 1'b0;

        total_test  = 0;
        total_pass  = 0;
        total_error = 0;

        seen_valid = 1'b0;
        seen_error = 1'b0;

        $display("==========================================");
        $display("        PIN LOCK CORE TESTBENCH");
        $display("==========================================");
        $display("Nama : Rio Ferdy Himawan Rachim");
        $display("NIM  : 101032300187");
        $display("Prodi: S1 Teknik Komputer");
        $display("Universitas Telkom");
        $display("==========================================");

        fd = $fopen("tb/vectors.txt", "r");

        if (fd == 0) begin
            $fatal(1, "File vectors.txt tidak ditemukan");
        end

        reset_system();

        // Membaca setiap baris test vector
        while (!$feof(fd)) begin

            result = $fscanf(
                fd,
                "%d %d %h %d %d %d %d %d %d %d %d",
                test_id,
                command,
                data_in,
                exp_unlocked,
                exp_locked_out,
                exp_programming,
                exp_digits,
                exp_fail_count,
                exp_valid,
                exp_error,
                exp_busy
            );

            if (result == 11) begin

                seen_valid = 1'b0;
                seen_error = 1'b0;

                case (command)

                    0: reset_system();

                    1: press_key(data_in[3:0]);

                    2: enter_pin(data_in[15:0]);

                    3: manual_lock();

                    4: request_new_pin();

                    5: administrator_reset();

                    6: step_cycles(data_in);

                    7: bounce_key(data_in[3:0]);

                    default: begin
                        $fatal(1, "Command tidak valid");
                    end

                endcase

                check_result();

            end else if (result != -1) begin
                $fatal(1, "Format vectors.txt tidak valid");
            end

        end

        $fclose(fd);

        $display("==========================================");
        $display("          SIMULATION SUMMARY");
        $display("==========================================");
        $display("Total Test  : %0d", total_test);
        $display("Total PASS  : %0d", total_pass);
        $display("Total Error : %0d", total_error);
        $display("==========================================");

        if ((total_error == 0) && (total_test > 0)) begin
            $display("TESTBENCH RESULT: PASS");
        end else begin
            $fatal(1, "TESTBENCH RESULT: FAIL");
        end

        $display("==========================================");

        $finish;

    end

endmodule
