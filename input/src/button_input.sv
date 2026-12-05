`timescale 1ns / 1ps

// Complete button input path for one paddle:
//   raw key --> button_debounce --> press_classifier --+
//   raw key --> button_debounce --> press_classifier --+--> movement_cmd --> movement_up/down
//
// Top-level hookup on the DE10-Lite (KEY buttons are active-low):
//
//   button_input u_buttons (
//       .clk           (MAX10_CLK1_50),
//       .rst_n         (rst_n),
//       .frame         (frame),          // same frame tick paddle_logic uses
//       .key_up_n      (KEY[1]),
//       .key_down_n    (KEY[0]),
//       .movement_up   (movement_up),
//       .movement_down (movement_down)
//   );
//   paddle_logic u_paddle (
//       .clk(MAX10_CLK1_50), .frame(frame), .rst_n(rst_n),
//       .movement_up(movement_up), .movement_down(movement_down),
//       .next_pos(paddle_pos)
//   );
module button_input #(
    parameter int   CLK_FREQ_HZ = 50_000_000,
    parameter int   DEBOUNCE_MS = 10,
    parameter int   HOLD_MS     = 300,
    parameter logic ACTIVE_LOW  = 1'b1
)(
    input  logic clk,
    input  logic rst_n,
    input  logic frame,
    input  logic key_up_n,
    input  logic key_down_n,
    output logic movement_up,
    output logic movement_down
);
    logic up_level,   up_pressed,   up_step,   up_hold;
    logic down_level, down_pressed, down_step, down_hold;

    button_debounce #(
        .CLK_FREQ_HZ (CLK_FREQ_HZ), .DEBOUNCE_MS (DEBOUNCE_MS), .ACTIVE_LOW (ACTIVE_LOW)
    ) u_db_up (
        .clk (clk), .rst_n (rst_n), .btn_raw (key_up_n),
        .btn_level (up_level), .btn_pressed (up_pressed),
        /* verilator lint_off PINCONNECTEMPTY */
        .btn_released ()
        /* verilator lint_on PINCONNECTEMPTY */
    );

    button_debounce #(
        .CLK_FREQ_HZ (CLK_FREQ_HZ), .DEBOUNCE_MS (DEBOUNCE_MS), .ACTIVE_LOW (ACTIVE_LOW)
    ) u_db_down (
        .clk (clk), .rst_n (rst_n), .btn_raw (key_down_n),
        .btn_level (down_level), .btn_pressed (down_pressed),
        /* verilator lint_off PINCONNECTEMPTY */
        .btn_released ()
        /* verilator lint_on PINCONNECTEMPTY */
    );

    press_classifier #(.CLK_FREQ_HZ (CLK_FREQ_HZ), .HOLD_MS (HOLD_MS)) u_pc_up (
        .clk (clk), .rst_n (rst_n),
        .btn_pressed (up_pressed), .btn_level (up_level),
        .step (up_step), .hold (up_hold)
    );

    press_classifier #(.CLK_FREQ_HZ (CLK_FREQ_HZ), .HOLD_MS (HOLD_MS)) u_pc_down (
        .clk (clk), .rst_n (rst_n),
        .btn_pressed (down_pressed), .btn_level (down_level),
        .step (down_step), .hold (down_hold)
    );

    movement_cmd u_cmd (
        .clk (clk), .rst_n (rst_n), .frame (frame),
        .up_step (up_step), .up_hold (up_hold),
        .down_step (down_step), .down_hold (down_hold),
        .movement_up (movement_up), .movement_down (movement_down)
    );

endmodule
