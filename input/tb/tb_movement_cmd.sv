`timescale 1ns / 1ps

module tb_movement_cmd;

    localparam int FRAME_LEN = 8;

    logic CLK = 0;
    logic nRST;
    logic frame;
    logic up_step, up_hold, down_step, down_hold;
    logic movement_up, movement_down;

    int test_number;
    int num_passed;
    int up_moves;
    int down_moves;

    movement_cmd dut (
        .clk           (CLK),
        .rst_n         (nRST),
        .frame         (frame),
        .up_step       (up_step),
        .up_hold       (up_hold),
        .down_step     (down_step),
        .down_hold     (down_hold),
        .movement_up   (movement_up),
        .movement_down (movement_down)
    );

    always #5 CLK = ~CLK; // making clock

    // count moves on frame like paddle_logic does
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

    // one cycle of inputs
    task cycle(input logic f, input logic us, input logic ds);
    begin
        frame = f; up_step = us; down_step = ds;
        @(posedge CLK);
        #1;
        frame = 1'b0; up_step = 1'b0; down_step = 1'b0;
    end
    endtask

    // run n frames
    task frames(input int n);
    begin
        for (int i = 0; i < n; i++) begin
            for (int j = 0; j < FRAME_LEN - 1; j++) cycle(1'b0, 1'b0, 1'b0);
            cycle(1'b1, 1'b0, 1'b0);
        end
    end
    endtask

    task check(input string name, input int exp_up, input int exp_down);
    begin
        test_number += 1;
        if (up_moves == exp_up && down_moves == exp_down) num_passed += 1;
        else $display("[Time %0t] FAIL %s: up=%0d (exp %0d) down=%0d (exp %0d)",
                      $time, name, up_moves, exp_up, down_moves, exp_down);
    end
    endtask

    task check_level(input string name, input logic exp_up, input logic exp_down);
    begin
        test_number += 1;
        if (movement_up === exp_up && movement_down === exp_down) num_passed += 1;
        else $display("[Time %0t] FAIL %s: movement_up=%0b (exp %0b) movement_down=%0b (exp %0b)",
                      $time, name, movement_up, exp_up, movement_down, exp_down);
    end
    endtask

    initial begin
        $dumpfile("waveform.fst");
        $dumpvars;

        nRST = 1; frame = 0;
        up_step = 0; up_hold = 0; down_step = 0; down_hold = 0;
        test_number = 0;
        num_passed  = 0;
        clear_counts();

        // test 1: after reset
        reset();
        frames(3);
        check("idle after reset", 0, 0);

        // test 2: tap in the middle of a frame
        clear_counts();
        cycle(1'b0, 1'b1, 1'b0);
        check_level("step held after pulse ends", 1'b1, 1'b0);
        repeat(3) cycle(1'b0, 1'b0, 1'b0);
        check_level("step still held mid-frame", 1'b1, 1'b0);
        frames(3);
        check("one step = one frame of movement", 1, 0);
        check_level("step cleared after frame", 1'b0, 1'b0);

        // test 3: tap on the same cycle as frame
        clear_counts();
        cycle(1'b1, 1'b1, 1'b0);
        check("same-cycle step not used by that frame", 0, 0);
        check_level("same-cycle step carried over", 1'b1, 1'b0);
        frames(2);
        check("same-cycle step used by next frame", 1, 0);

        // test 4: two taps in one frame
        clear_counts();
        cycle(1'b0, 1'b1, 1'b0);
        cycle(1'b0, 1'b0, 1'b0);
        cycle(1'b0, 1'b1, 1'b0);
        frames(2);
        check("two steps in one frame -> one move", 1, 0);

        // test 5: hold
        clear_counts();
        up_hold = 1'b1;
        frames(4);
        up_hold = 1'b0;
        frames(2);
        check("hold moves every frame", 4, 0);

        // test 6: down
        clear_counts();
        cycle(1'b0, 1'b0, 1'b1);
        frames(2);
        down_hold = 1'b1;
        frames(3);
        down_hold = 1'b0;
        frames(1);
        check("down step + hold", 0, 4);

        // test 7: up and down together
        clear_counts();
        up_hold = 1'b1; down_hold = 1'b1;
        frames(3);
        check_level("both held -> no output", 1'b0, 1'b0);
        up_hold = 1'b0; down_hold = 1'b0;
        cycle(1'b0, 1'b1, 1'b1);
        frames(2);
        check("both held or both stepped -> no move", 0, 0);

        // test 8: hold up, tap down
        clear_counts();
        up_hold = 1'b1;
        cycle(1'b0, 1'b0, 1'b1);
        frames(1);
        check("hold vs tap cancels for one frame", 0, 0);
        frames(2);
        up_hold = 1'b0;
        frames(1);
        check("up resumes after the tap frame", 2, 0);

        // test 9: reset
        clear_counts();
        cycle(1'b0, 1'b1, 1'b0);
        #2 nRST = 1'b0;
        #1;
        check_level("reset clears pending step", 1'b0, 1'b0);
        @(posedge CLK); #1;
        nRST = 1'b1;
        frames(2);
        check("no move after reset", 0, 0);

        $display("Passed %0d/%0d tests.", num_passed, test_number);
        $finish();
    end

endmodule
