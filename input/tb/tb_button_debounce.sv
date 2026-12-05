`timescale 1ns / 1ps

module tb_button_debounce;

    // 1000 Hz * 8 ms -> 8-cycle stability window (keeps the sim short)
    localparam int CLK_FREQ_HZ = 1000;
    localparam int DEBOUNCE_MS = 8;
    localparam int WINDOW      = (CLK_FREQ_HZ / 1000) * DEBOUNCE_MS;
    localparam int SYNC_DELAY  = 2;

    logic CLK = 0;
    logic nRST;
    logic btn_raw;          // active-low, like DE10-Lite KEY
    logic btn_level;
    logic btn_pressed;
    logic btn_released;

    int test_number;
    int num_passed;
    int press_pulses;
    int release_pulses;

    button_debounce #(
        .CLK_FREQ_HZ (CLK_FREQ_HZ),
        .DEBOUNCE_MS (DEBOUNCE_MS),
        .ACTIVE_LOW  (1'b1)
    ) dut (
        .clk          (CLK),
        .rst_n        (nRST),
        .btn_raw      (btn_raw),
        .btn_level    (btn_level),
        .btn_pressed  (btn_pressed),
        .btn_released (btn_released)
    );

    always #5 CLK = ~CLK; // making clock

    // count pulses so we can check "exactly one"
    always @(posedge CLK) begin
        if (btn_pressed)  press_pulses   += 1;
        if (btn_released) release_pulses += 1;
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
        press_pulses   = 0;
        release_pulses = 0;
    end
    endtask

    // drive btn_raw to a value for n clock cycles
    task drive(input logic val, input int n);
    begin
        btn_raw = val;
        repeat(n) @(posedge CLK);
        #1;
    end
    endtask

    // pressed = 0 on an active-low pin; toggle it to fake contact bounce
    task bounce(input int n);
    begin
        for (int i = 0; i < n; i++) begin
            drive(1'b0, 1 + (i % 3));
            drive(1'b1, 1 + (i % 2));
        end
    end
    endtask

    task check(input string name, input logic exp_level,
               input int exp_press, input int exp_release);
    begin
        test_number += 1;
        if (btn_level !== exp_level || press_pulses != exp_press ||
            release_pulses != exp_release) begin
            $display("[Time %0t] FAIL %s: level=%0b (exp %0b) press=%0d (exp %0d) release=%0d (exp %0d)",
                     $time, name, btn_level, exp_level, press_pulses, exp_press,
                     release_pulses, exp_release);
        end else begin
            num_passed += 1;
        end
    end
    endtask

    initial begin
        $dumpfile("waveform.fst");
        $dumpvars;

        nRST    = 1;
        btn_raw = 1'b1;  // released
        test_number = 0;
        num_passed  = 0;
        clear_counts();

        // 1) reset: idle, no pulses
        reset();
        drive(1'b1, 2 * WINDOW);
        check("idle after reset", 1'b0, 0, 0);

        // 2) short glitches (each < WINDOW) must be ignored
        clear_counts();
        bounce(6);
        drive(1'b0, WINDOW - 2);  // longest glitch, still too short
        drive(1'b1, 2 * WINDOW);
        check("glitches ignored", 1'b0, 0, 0);

        // 3) bouncy press then stable hold -> one press pulse
        clear_counts();
        bounce(5);
        drive(1'b0, WINDOW + SYNC_DELAY + 2);
        check("press accepted", 1'b1, 1, 0);

        // 4) long hold -> still one pulse, level stays high
        drive(1'b0, 20 * WINDOW);
        check("long hold, no extra pulses", 1'b1, 1, 0);

        // 4b) short release-glitches while held are ignored
        drive(1'b1, 2);
        drive(1'b0, 2);
        drive(1'b1, WINDOW - 2);
        drive(1'b0, 2 * WINDOW);
        check("glitches while held ignored", 1'b1, 1, 0);

        // 5) bouncy release -> one release pulse
        clear_counts();
        for (int i = 0; i < 5; i++) begin
            drive(1'b1, 1 + (i % 3));
            drive(1'b0, 1 + (i % 2));
        end
        drive(1'b1, WINDOW + SYNC_DELAY + 2);
        check("release accepted", 1'b0, 0, 1);

        // 5b) exact window boundary, press side:
        //     WINDOW-1 cycles low is ignored, exactly WINDOW cycles is accepted
        clear_counts();
        drive(1'b1, 2 * WINDOW);
        drive(1'b0, WINDOW - 1);
        drive(1'b1, 2 * WINDOW);
        check("press of WINDOW-1 cycles ignored", 1'b0, 0, 0);
        drive(1'b0, WINDOW);
        drive(1'b1, SYNC_DELAY + 2);   // back high, but far short of a release
        check("press of exactly WINDOW cycles accepted", 1'b1, 1, 0);
        drive(1'b0, 2 * WINDOW);       // settle in the pressed state

        // 5c) exact window boundary, release side
        clear_counts();
        drive(1'b1, WINDOW - 1);
        drive(1'b0, 2 * WINDOW);
        check("release of WINDOW-1 cycles ignored", 1'b1, 0, 0);
        drive(1'b1, WINDOW);
        drive(1'b0, SYNC_DELAY + 2);
        check("release of exactly WINDOW cycles accepted", 1'b0, 0, 1);
        drive(1'b1, 2 * WINDOW);       // settle in the released state

        // 6) async reset in the middle of a held press clears output
        clear_counts();
        drive(1'b0, WINDOW + SYNC_DELAY + 2);
        check("pressed before reset", 1'b1, 1, 0);
        #2 nRST = 1'b0;
        #1;
        test_number += 1;
        if (btn_level === 1'b0) num_passed += 1;
        else $display("[Time %0t] FAIL async reset did not clear btn_level", $time);
        @(posedge CLK); #1;
        nRST = 1'b1;
        // button still held after reset -> re-accepted cleanly, one pulse
        clear_counts();
        drive(1'b0, WINDOW + SYNC_DELAY + 2);
        check("held button re-accepted after reset", 1'b1, 1, 0);

        $display("Passed %0d/%0d tests.", num_passed, test_number);
        $finish();
    end

endmodule
