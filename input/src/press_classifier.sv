`timescale 1ns / 1ps

// short press vs long hold for one button
// step = pulse when pressed, hold = high after button held for HOLD_MS
// states: IDLE -> PRESSED -> HOLDING, back to IDLE on release
module press_classifier #(
    parameter int CLK_FREQ_HZ = 50_000_000,
    parameter int HOLD_MS     = 300
)(
    input  logic clk,
    input  logic rst_n,
    input  logic btn_pressed,   // from button_debounce
    input  logic btn_level,     // from button_debounce
    output logic step,
    output logic hold
);
    localparam int HOLD_CYCLES = (CLK_FREQ_HZ / 1000) * HOLD_MS;
    localparam int CNT_W = (HOLD_CYCLES > 1) ? $clog2(HOLD_CYCLES) : 1;
    localparam logic [CNT_W-1:0] CNT_MAX = CNT_W'(HOLD_CYCLES - 1);

    typedef enum logic [1:0] {IDLE, PRESSED, HOLDING} state_t;

    state_t           state, next_state;
    logic [CNT_W-1:0] count, next_count;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            count <= '0;
        end
        else begin
            state <= next_state;
            count <= next_count;
        end
    end

    always_comb begin
        next_state = state;
        next_count = '0;

        case (state)
            IDLE: begin
                if (btn_pressed) begin
                    next_state = PRESSED;
                    next_count = CNT_W'(1);      // press cycle counts as 1
                end
            end
            PRESSED: begin
                if (!btn_level)
                    next_state = IDLE;           // let go early, just a tap
                else if (count == CNT_MAX)
                    next_state = HOLDING;        // long hold
                else
                    next_count = count + 1'b1;
            end
            HOLDING: begin
                if (!btn_level)
                    next_state = IDLE;
            end
            default: next_state = IDLE;
        endcase
    end

    assign step = btn_pressed && (state == IDLE);
    assign hold = (state == HOLDING);

endmodule
