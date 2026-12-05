`timescale 1ns / 1ps

// Button synchronizer + debouncer (one button).
//
//   btn_raw --> sync_2ff --> polarity fix --> stable-count filter --> btn_level
//                                                                  \-> btn_pressed / btn_released (1-cycle pulses)
//
// The output only changes after the synchronized input has held a new value
// for STABLE_CYCLES consecutive clocks; any bounce back restarts the count.
//
// DE10-Lite: KEY[1:0] are active-low (0 when pressed), clock is 50 MHz.
//
// Don't wire btn_level straight to paddle_logic: that only gives hold-to-move.
// Instantiate button_input instead, which chains
// button_debounce -> press_classifier -> movement_cmd for both buttons and
// gives tap = one-frame step, long hold = continuous movement.
module button_debounce #(
    parameter int   CLK_FREQ_HZ = 50_000_000,
    parameter int   DEBOUNCE_MS = 10,
    parameter logic ACTIVE_LOW  = 1'b1   // 1: raw input reads 0 when pressed
)(
    input  logic clk,
    input  logic rst_n,
    input  logic btn_raw,       // straight from the pin (asynchronous)
    output logic btn_level,     // clean level, 1 = pressed
    output logic btn_pressed,   // 1-cycle pulse when press is accepted
    output logic btn_released   // 1-cycle pulse when release is accepted
);
    localparam int STABLE_CYCLES = (CLK_FREQ_HZ / 1000) * DEBOUNCE_MS;
    localparam int CNT_W = (STABLE_CYCLES > 1) ? $clog2(STABLE_CYCLES) : 1;
    localparam logic [CNT_W-1:0] CNT_MAX = CNT_W'(STABLE_CYCLES - 1);

    logic             btn_sync_raw;
    logic             btn_sync;     // synchronized, active-high
    logic [CNT_W-1:0] count;
    logic             btn_level_q;

    // 1) synchronize; reset to the idle (not pressed) level so reset
    //    never looks like a press
    sync_2ff #(.RESET_VAL(ACTIVE_LOW)) u_sync (
        .clk      (clk),
        .rst_n    (rst_n),
        .async_in (btn_raw),
        .sync_out (btn_sync_raw)
    );

    // 2) normalize polarity so everything downstream is active-high
    assign btn_sync = ACTIVE_LOW ? ~btn_sync_raw : btn_sync_raw;

    // 3) stable-count filter
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count     <= '0;
            btn_level <= 1'b0;
        end
        else if (btn_sync == btn_level) begin
            count <= '0;                // input agrees with output: nothing pending
        end
        else if (count == CNT_MAX) begin
            btn_level <= btn_sync;      // held long enough: accept new level
            count     <= '0;
        end
        else begin
            count <= count + 1'b1;
        end
    end

    // 4) edge pulses
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            btn_level_q <= 1'b0;
        else
            btn_level_q <= btn_level;
    end

    assign btn_pressed  =  btn_level & ~btn_level_q;
    assign btn_released = ~btn_level &  btn_level_q;

endmodule
