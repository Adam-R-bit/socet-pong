`timescale 1ns / 1ps

// 2 flip flop synchronizer for the button input (avoids metastability)
module sync_2ff #(
    parameter logic RESET_VAL = 1'b0  // reset value for both flops
)(
    input  logic clk,
    input  logic rst_n,
    input  logic async_in,
    output logic sync_out
);
    logic meta;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            meta     <= RESET_VAL;
            sync_out <= RESET_VAL;
        end
        else begin
            meta     <= async_in;
            sync_out <= meta;
        end
    end

endmodule
