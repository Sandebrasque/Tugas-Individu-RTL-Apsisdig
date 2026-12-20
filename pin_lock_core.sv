`timescale 1ns/1ps

module pin_lock_core #(
    parameter integer PIN_LEN        = 4,
    parameter integer MAX_TRIES      = 3,
    parameter integer TICK_DIV       = 50000,
    parameter integer DEBOUNCE_TICKS = 10,
    parameter integer LOCKOUT_TICKS  = 30000,
    parameter integer RELOCK_TICKS   = 10000,
    parameter DEFAULT_PIN            = 16'h1234
) (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       key_down,
    input  logic [3:0] key_code,
    input  logic       lock_cmd,
    input  logic       set_pin_req,
    input  logic       admin_reset,

    output logic       unlocked,
    output logic       locked_out,
    output logic       error_pulse,
    output logic       valid,
    output logic       busy,
    output logic       programming,
    output logic [3:0] digits,
    output logic [3:0] fail_count
);

    // Parameter internal
    localparam integer W  = 4 * PIN_LEN;
    localparam integer DW = $clog2(PIN_LEN + 1);

    localparam integer FW =
        (MAX_TRIES > 1) ? $clog2(MAX_TRIES) : 1;

    localparam integer MAX_TICKS =
        (LOCKOUT_TICKS > RELOCK_TICKS) ?
        LOCKOUT_TICKS : RELOCK_TICKS;

    localparam integer TW =
        (MAX_TICKS > 1) ? $clog2(MAX_TICKS + 1) : 1;

    localparam logic [W-1:0] DEFAULT_PIN_W =
        W'(DEFAULT_PIN);

    localparam logic [DW-1:0] PIN_LEN_M1 =
        DW'(PIN_LEN - 1);

    localparam logic [FW-1:0] FAIL_MAX =
        FW'(MAX_TRIES - 1);

    localparam logic [TW-1:0] TIMER_LOCKOUT =
        TW'(LOCKOUT_TICKS);

    localparam logic [TW-1:0] TIMER_RELOCK =
        TW'(RELOCK_TICKS);

    // Definisi state FSM
    typedef enum logic [2:0] {
        S_IDLE     = 3'b000,
        S_COLLECT  = 3'b001,
        S_CHECK    = 3'b010,
        S_UNLOCKED = 3'b011,
        S_LOCKOUT  = 3'b100,
        S_SETPIN   = 3'b101
    } state_t;

    state_t state, next_state;

    // Sinyal internal
    logic tick;
    logic key_press;

    logic [W-1:0]  entry;
    logic [W-1:0]  pin_reg;
    logic [DW-1:0] digit_cnt;
    logic [FW-1:0] fails;
    logic [TW-1:0] timer;

    logic valid_q;
    logic error_q;

    logic is_digit;
    logic is_clear;
    logic timer_expire;

    // Sinyal kendali datapath
    logic shift_digit;
    logic clear_entry;
    logic save_pin;
    logic inc_fail;
    logic clr_fail;
    logic load_lockout;
    logic load_relock;
    logic clr_timer;
    logic set_valid;
    logic set_error;

    // Instansiasi pembangkit tick
    tick_gen #(
        .DIV(TICK_DIV)
    ) u_tick (
        .clk   (clk),
        .rst_n (rst_n),
        .tick  (tick)
    );

    // Instansiasi debouncer
    key_debouncer #(
        .TICKS(DEBOUNCE_TICKS)
    ) u_deb (
        .clk   (clk),
        .rst_n (rst_n),
        .tick  (tick),
        .din   (key_down),
        .press (key_press)
    );

    // Identifikasi tombol
    assign is_digit =
        key_press && (key_code <= 4'd9);

    assign is_clear =
        key_press && (key_code == 4'hA);

    assign timer_expire =
        tick && (timer == 1);

    // Logika kombinasi FSM
    always_comb begin
        next_state   = state;
        shift_digit  = 1'b0;
        clear_entry  = 1'b0;
        save_pin     = 1'b0;
        inc_fail     = 1'b0;
        clr_fail     = 1'b0;
        load_lockout = 1'b0;
        load_relock  = 1'b0;
        clr_timer    = 1'b0;
        set_valid    = 1'b0;
        set_error    = 1'b0;

        case (state)

            // Menunggu digit pertama
            S_IDLE: begin
                if (is_digit) begin
                    shift_digit = 1'b1;
                    next_state  = S_COLLECT;
                end
            end

            // Mengumpulkan digit PIN
            S_COLLECT: begin
                if (is_digit) begin
                    shift_digit = 1'b1;

                    if (digit_cnt == PIN_LEN_M1)
                        next_state = S_CHECK;
                    else
                        next_state = S_COLLECT;

                end else if (is_clear) begin
                    clear_entry = 1'b1;
                    next_state  = S_IDLE;
                end
            end

            // Memeriksa kecocokan PIN
            S_CHECK: begin
                set_valid   = 1'b1;
                clear_entry = 1'b1;

                if (entry == pin_reg) begin
                    clr_fail    = 1'b1;
                    load_relock = 1'b1;
                    next_state  = S_UNLOCKED;

                end else begin
                    set_error = 1'b1;

                    if (fails == FAIL_MAX) begin
                        clr_fail     = 1'b1;
                        load_lockout = 1'b1;
                        next_state   = S_LOCKOUT;
                    end else begin
                        inc_fail   = 1'b1;
                        next_state = S_IDLE;
                    end
                end
            end

            // Kunci terbuka
            S_UNLOCKED: begin
                if (lock_cmd) begin
                    clr_timer  = 1'b1;
                    next_state = S_IDLE;

                end else if (set_pin_req) begin
                    clear_entry = 1'b1;
                    load_relock = 1'b1;
                    next_state  = S_SETPIN;

                end else if (timer_expire) begin
                    clr_timer  = 1'b1;
                    next_state = S_IDLE;
                end
            end

            // Mode penggantian PIN
            S_SETPIN: begin
                if (lock_cmd || timer_expire) begin
                    clear_entry = 1'b1;
                    clr_timer   = 1'b1;
                    next_state  = S_IDLE;

                end else if (is_digit) begin
                    load_relock = 1'b1;

                    if (digit_cnt == PIN_LEN_M1) begin
                        save_pin    = 1'b1;
                        clear_entry = 1'b1;
                        next_state  = S_UNLOCKED;
                    end else begin
                        shift_digit = 1'b1;
                        next_state  = S_SETPIN;
                    end

                end else if (is_clear) begin
                    clear_entry = 1'b1;
                    load_relock = 1'b1;
                    next_state  = S_UNLOCKED;
                end
            end

            // Pemblokiran sementara
            S_LOCKOUT: begin
                if (timer_expire) begin
                    clr_timer  = 1'b1;
                    next_state = S_IDLE;
                end
            end

            default: begin
                clear_entry = 1'b1;
                clr_timer   = 1'b1;
                next_state  = S_IDLE;
            end

        endcase
    end

    // Register FSM dan datapath
    always_ff @(posedge clk) begin
        if (!rst_n || admin_reset) begin
            state     <= S_IDLE;
            entry     <= '0;
            pin_reg   <= DEFAULT_PIN_W;
            digit_cnt <= '0;
            fails     <= '0;
            timer     <= '0;
            valid_q   <= 1'b0;
            error_q   <= 1'b0;

        end else begin
            state   <= next_state;
            valid_q <= set_valid;
            error_q <= set_error;

            // Menyimpan PIN baru
            if (save_pin)
                pin_reg <= {entry[W-5:0], key_code};

            // Register masukan digit
            if (clear_entry) begin
                entry     <= '0;
                digit_cnt <= '0;

            end else if (shift_digit) begin
                entry     <= {entry[W-5:0], key_code};
                digit_cnt <= digit_cnt + 1'b1;
            end

            // Penghitung kesalahan PIN
            if (clr_fail)
                fails <= '0;
            else if (inc_fail)
                fails <= fails + 1'b1;

            // Timer lockout dan auto-relock
            if (load_lockout)
                timer <= TIMER_LOCKOUT;
            else if (load_relock)
                timer <= TIMER_RELOCK;
            else if (clr_timer)
                timer <= '0;
            else if (tick && (timer != 0))
                timer <= timer - 1'b1;
        end
    end

    // Keluaran sistem
    assign unlocked =
        (state == S_UNLOCKED) || (state == S_SETPIN);

    assign locked_out  = (state == S_LOCKOUT);
    assign error_pulse = error_q;
    assign valid       = valid_q;

    assign busy =
        (state == S_CHECK) || (state == S_LOCKOUT);

    assign programming = (state == S_SETPIN);

    assign digits =
        {{(4-DW){1'b0}}, digit_cnt};

    assign fail_count =
        {{(4-FW){1'b0}}, fails};

endmodule
