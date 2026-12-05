`timescale 1ns / 1ps

// End-to-end: raw bouncy active-low keys -> movement_up / movement_down,
// counted on frame ticks the same way paddle_logic uses them.
module tb_button_input;

    localparam int CLK_FREQ_HZ = 1000;
    localparam int DEBOUNCE_MS = 4;    // 4-cycle debounce window
    localparam int HOLD_MS     = 40;   // 40-cycle hold threshold
    localparam int FRAME_LEN   = 16;   // frame tick every 16 cycles

    logic CLK = 0;
    logic nRST;
    logic frame;
    logic key_up_n, key_down_n;
    logic movement_up, movement_down;

    int test_number;
    int num_passed;
    int up_moves;
    int down_moves;
    int frame_cnt;
    int up_before;

    button_input #(
        .CLK_FREQ_HZ (CLK_FREQ_HZ),
        .DEBOUNCE_MS (DEBOUNCE_MS),
        .HOLD_MS     (HOLD_MS),
        .ACTIVE_LOW  (1'b1)
    ) dut (
        .clk           (CLK),
        .rst_n         (nRST),
        .frame         (frame),
        .key_up_n      (key_up_n),
        .key_down_n    (key_down_n),
        .movement_up   (movement_up),
        .movement_down (movement_down)
    );

    always #5 CLK = ~CLK; // making clock

    // free-running frame tick
    always @(posedge CLK or negedge nRST) begin
        if (!nRST) begin
            frame_cnt <= 0;
            frame     <= 1'b0;
        end
        else begin
            frame_cnt <= (frame_cnt == FRAME_LEN - 1) ? 0 : frame_cnt + 1;
            frame     <= (frame_cnt == FRAME_LEN - 1);
        end
    end

    always @(posedge CLK) begin
        if (nRST && frame) begin
            if (movement_up)   up_moves   += 1;
            if (movement_down) down_moves += 1;
        end
    end

    task reset();
    begin
        nRST = 1'b0;
        repeat(2) @(posedge CLK);
        @(posedge CLK);
        nRST = 1'b1;
        @(posedge CLK);
        #(1);
    end
    endtask

    task clear_counts();
    begin
        up_moves   = 0;
        down_moves = 0;
    end
    endtask

    task keys(input logic up_n, input logic down_n, input int n);
    begin
        key_up_n   = up_n;
        key_down_n = down_n;
        repeat(n) @(posedge CLK);
        #1;
    end
    endtask

    // contact bounce on one or both keys (press = 0)
    task bounce(input logic on_up, input logic on_down);
    begin
        for (int i = 0; i < 4; i++) begin
            keys(on_up ? 1'b0 : 1'b1, on_down ? 1'b0 : 1'b1, 1);
            keys(1'b1, 1'b1, 1 + (i % 2));
        end
    end
    endtask

    task check(input string name, input logic ok);
    begin
        test_number += 1;
        if (ok) num_passed += 1;
        else $display("[Time %0t] FAIL %s: up=%0d down=%0d", $time, name, up_moves, down_moves);
    end
    endtask

    initial begin
        $dumpfile("waveform.fst");
        $dumpvars;

        nRST = 1; key_up_n = 1; key_down_n = 1;
        test_number = 0;
        num_passed  = 0;
        clear_counts();

        // 1) nothing pressed
        reset();
        keys(1, 1, 5 * FRAME_LEN);
        check("idle: no movement", up_moves == 0 && down_moves == 0);

        // 2) bouncy tap on up (shorter than the hold threshold) -> one frame
        clear_counts();
        bounce(1, 0);
        keys(0, 1, 12);
        bounce(1, 0);
        keys(1, 1, 5 * FRAME_LEN);
        check("tap up -> exactly 1 frame of movement", up_moves == 1 && down_moves == 0);

        // 3) tap on down
        clear_counts();
        bounce(0, 1);
        keys(1, 0, 12);
        keys(1, 1, 5 * FRAME_LEN);
        check("tap down -> exactly 1 frame of movement", up_moves == 0 && down_moves == 1);

        // 4) long hold on up: one step, then every frame once held past 40
        //    cycles. Held 200 cycles -> step + roughly (200-40)/16 = 10 frames.
        clear_counts();
        bounce(1, 0);
        keys(0, 1, 200);
        $display("  long hold: %0d up moves", up_moves);
        check("long hold moves every frame", up_moves >= 9 && up_moves <= 12 && down_moves == 0);
        keys(1, 1, 5 * FRAME_LEN);
        check("movement stops after release", up_moves <= 12);
        up_before = up_moves;
        keys(1, 1, 5 * FRAME_LEN);
        check("no movement long after release", up_moves == up_before);

        // 5) both keys held together -> never moves
        clear_counts();
        keys(0, 0, 200);
        keys(1, 1, 5 * FRAME_LEN);
        check("both keys held -> no movement", up_moves == 0 && down_moves == 0);

        // 6) both keys tapped together -> no movement
        clear_counts();
        keys(0, 0, 12);
        keys(1, 1, 5 * FRAME_LEN);
        check("both keys tapped -> no movement", up_moves == 0 && down_moves == 0);

        // 7) glitch shorter than the debounce window -> nothing
        clear_counts();
        keys(0, 1, 2);
        keys(1, 1, 5 * FRAME_LEN);
        check("glitch on key -> no movement", up_moves == 0 && down_moves == 0);

        $display("Passed %0d/%0d tests.", num_passed, test_number);
        $finish();
    end

endmodule
