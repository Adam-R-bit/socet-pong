`timescale 1ns / 1ps

module tb_press_classifier;

    // 1000 Hz * 10 ms -> 10-cycle hold threshold
    localparam int CLK_FREQ_HZ = 1000;
    localparam int HOLD_MS     = 10;
    localparam int H           = (CLK_FREQ_HZ / 1000) * HOLD_MS;

    logic CLK = 0;
    logic nRST;
    logic btn_pressed;
    logic btn_level;
    logic step;
    logic hold;

    int test_number;
    int num_passed;
    int step_pulses;
    int hold_cycles;     // cycles with hold high since last clear
    int cyc;             // cycles since the last press pulse
    int hold_rise_cyc;   // value of cyc when hold first went high (-1 = never)

    press_classifier #(
        .CLK_FREQ_HZ (CLK_FREQ_HZ),
        .HOLD_MS     (HOLD_MS)
    ) dut (
        .clk         (CLK),
        .rst_n       (nRST),
        .btn_pressed (btn_pressed),
        .btn_level   (btn_level),
        .step        (step),
        .hold        (hold)
    );

    always #5 CLK = ~CLK; // making clock

    // sample outputs mid-cycle (inputs change just after posedge)
    always @(negedge CLK) begin
        if (step) step_pulses += 1;
        if (hold) begin
            if (hold_cycles == 0) hold_rise_cyc = cyc;
            hold_cycles += 1;
        end
        cyc += 1;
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
        step_pulses   = 0;
        hold_cycles   = 0;
        hold_rise_cyc = -1;
    end
    endtask

    // one clock of inputs
    task drive(input logic pressed, input logic level);
    begin
        btn_pressed = pressed;
        btn_level   = level;
        @(posedge CLK);
        #1;
    end
    endtask

    // press (the way button_debounce does it: pulse + level on the same
    // cycle), keep level high for n cycles total, then release
    task press_for(input int n);
    begin
        cyc = 0;
        drive(1'b1, 1'b1);
        for (int i = 1; i < n; i++) drive(1'b0, 1'b1);
        drive(1'b0, 1'b0);
    end
    endtask

    task idle(input int n);
    begin
        for (int i = 0; i < n; i++) drive(1'b0, 1'b0);
    end
    endtask

    task check(input string name, input logic ok);
    begin
        test_number += 1;
        if (ok) num_passed += 1;
        else $display("[Time %0t] FAIL %s: steps=%0d hold_cycles=%0d hold_rise=%0d step=%0b hold=%0b",
                      $time, name, step_pulses, hold_cycles, hold_rise_cyc, step, hold);
    end
    endtask

    initial begin
        $dumpfile("waveform.fst");
        $dumpvars;

        nRST = 1; btn_pressed = 0; btn_level = 0; cyc = 0;
        test_number = 0;
        num_passed  = 0;
        clear_counts();

        // 1) idle after reset
        reset();
        idle(3 * H);
        check("idle after reset", step_pulses == 0 && hold_cycles == 0);

        // 2) short tap -> exactly one step, no hold
        clear_counts();
        press_for(3);
        idle(3 * H);
        check("tap gives one step, no hold", step_pulses == 1 && hold_cycles == 0);

        // 3) held H-1 cycles -> still a tap
        clear_counts();
        press_for(H - 1);
        idle(3 * H);
        check("held H-1 cycles: no hold", step_pulses == 1 && hold_cycles == 0);

        // 4) long hold: hold rises on exactly cycle H after the press,
        //    only one step, hold stays high
        clear_counts();
        cyc = 0;
        drive(1'b1, 1'b1);
        for (int i = 1; i < 5 * H; i++) drive(1'b0, 1'b1);
        check("hold rises exactly H cycles after press", hold_rise_cyc == H);
        check("long hold gives only one step", step_pulses == 1);
        check("hold high while held", hold == 1'b1);

        // 5) release drops hold right away
        drive(1'b0, 1'b0);
        check("hold drops on release", hold == 1'b0);
        idle(H);

        // 6) a second tap after a hold works again
        clear_counts();
        press_for(2);
        idle(H);
        check("tap after hold gives one step", step_pulses == 1 && hold_cycles == 0);

        // 7) async reset in the middle of a hold
        clear_counts();
        drive(1'b1, 1'b1);
        for (int i = 1; i < 2 * H; i++) drive(1'b0, 1'b1);
        check("holding before reset", hold == 1'b1);
        #2 nRST = 1'b0;
        #1;
        check("async reset clears hold", hold == 1'b0 && step == 1'b0);
        drive(1'b0, 1'b1);   // still held, but no new press pulse
        nRST = 1'b1;
        clear_counts();
        for (int i = 0; i < 3 * H; i++) drive(1'b0, 1'b1);
        check("no hold after reset without a new press", hold_cycles == 0 && step_pulses == 0);
        idle(H);

        $display("Passed %0d/%0d tests.", num_passed, test_number);
        $finish();
    end

endmodule
