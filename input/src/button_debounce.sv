`timescale 1ns / 1ps

// debouncer for one button
// output only changes once the input has been stable for DEBOUNCE_MS
// KEY buttons on the DE10-Lite are active low, clock is 50 MHz
// use button_input in the top level, not this directly
module button_debounce #(
    parameter int   CLK_FREQ_HZ = 50_000_000,
    parameter int   DEBOUNCE_MS = 10,
    parameter logic ACTIVE_LOW  = 1'b1   // 1 if button reads 0 when pressed
)(
    input  logic clk,
    input  logic rst_n,
    input  logic btn_raw,       // from the pin
    output logic btn_level,     // debounced, 1 = pressed
    output logic btn_pressed,   // pulse on press
    output logic btn_released   // pulse on release
);
    localparam int STABLE_CYCLES = (CLK_FREQ_HZ / 1000) * DEBOUNCE_MS;
    localparam int CNT_W = (STABLE_CYCLES > 1) ? $clog2(STABLE_CYCLES) : 1;
    localparam logic [CNT_W-1:0] CNT_MAX = CNT_W'(STABLE_CYCLES - 1);

    logic             btn_sync_raw;
    logic             btn_sync;     // synced + active high
    logic [CNT_W-1:0] count;
    logic             btn_level_q;

    // sync the input. resets to not pressed so reset doesnt look like a press
    sync_2ff #(.RESET_VAL(ACTIVE_LOW)) u_sync (
        .clk      (clk),
        .rst_n    (rst_n),
        .async_in (btn_raw),
        .sync_out (btn_sync_raw)
    );

    // flip it so 1 = pressed
    assign btn_sync = ACTIVE_LOW ? ~btn_sync_raw : btn_sync_raw;

    // count how long the input has been different from the output
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count     <= '0;
            btn_level <= 1'b0;
        end
        else if (btn_sync == btn_level) begin
            count <= '0;                // no change
        end
        else if (count == CNT_MAX) begin
            btn_level <= btn_sync;      // stable long enough
            count     <= '0;
        end
        else begin
            count <= count + 1'b1;
        end
    end

    // press/release pulses
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            btn_level_q <= 1'b0;
        else
            btn_level_q <= btn_level;
    end

    assign btn_pressed  =  btn_level & ~btn_level_q;
    assign btn_released = ~btn_level &  btn_level_q;

endmodule
