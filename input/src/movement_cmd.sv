`timescale 1ns / 1ps

// Movement command generator: combines the up/down classifier outputs into
// the movement_up / movement_down levels paddle_logic samples on `frame`.
//
// - A step pulse is latched until the next frame tick, so a tap always moves
//   the paddle for exactly one frame, no matter when in the frame it came.
//   A step on the same cycle as `frame` carries over to the next frame.
// - hold requests movement every frame while it is high.
// - Up and down requested together cancel out (no move).
// - Outputs only change when a step/hold changes or a frame consumes a step,
//   so they are steady across the cycle where paddle_logic samples them.
module movement_cmd (
    input  logic clk,
    input  logic rst_n,
    input  logic frame,          // frame tick (same one paddle_logic uses)
    input  logic up_step,
    input  logic up_hold,
    input  logic down_step,
    input  logic down_hold,
    output logic movement_up,
    output logic movement_down
);
    logic pending_up, pending_down;
    logic up_req, down_req;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pending_up   <= 1'b0;
            pending_down <= 1'b0;
        end
        else if (frame) begin
            // this frame consumed any pending step; keep one that arrives now
            pending_up   <= up_step;
            pending_down <= down_step;
        end
        else begin
            pending_up   <= pending_up   | up_step;
            pending_down <= pending_down | down_step;
        end
    end

    assign up_req   = pending_up   | up_hold;
    assign down_req = pending_down | down_hold;

    assign movement_up   = up_req   & ~down_req;
    assign movement_down = down_req & ~up_req;

endmodule
