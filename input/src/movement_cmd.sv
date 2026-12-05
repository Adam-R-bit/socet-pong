`timescale 1ns / 1ps

// makes movement_up/movement_down for paddle_logic
// a tap is saved until the next frame so it doesnt get missed (1 frame of movement)
// hold = move every frame, up and down at the same time = no move
module movement_cmd (
    input  logic clk,
    input  logic rst_n,
    input  logic frame,          // same frame signal as paddle_logic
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
            // frame used the step, but keep one that comes in on this cycle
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
