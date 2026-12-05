VERILATE := verilator
VERILATE_FLAGS := --binary --trace-fst

DEBOUNCE_SRCS := src/sync_2ff.sv src/button_debounce.sv
ALL_SRCS      := $(DEBOUNCE_SRCS) src/press_classifier.sv src/movement_cmd.sv src/button_input.sv

TESTS := button_debounce press_classifier movement_cmd button_input

.PHONY: all lint clean

# build every testbench and run it
all: $(TESTS)
	@for t in $(TESTS); do echo "== $$t"; ./Vtb_$$t | grep -v finish || exit 1; done

button_debounce: $(DEBOUNCE_SRCS) tb/tb_button_debounce.sv
	@mkdir -p obj_dir/$@
	$(VERILATE) $(VERILATE_FLAGS) --Mdir obj_dir/$@ --top-module tb_$@ $^
	cp obj_dir/$@/Vtb_$@ .

press_classifier: src/press_classifier.sv tb/tb_press_classifier.sv
	@mkdir -p obj_dir/$@
	$(VERILATE) $(VERILATE_FLAGS) --Mdir obj_dir/$@ --top-module tb_$@ $^
	cp obj_dir/$@/Vtb_$@ .

movement_cmd: src/movement_cmd.sv tb/tb_movement_cmd.sv
	@mkdir -p obj_dir/$@
	$(VERILATE) $(VERILATE_FLAGS) --Mdir obj_dir/$@ --top-module tb_$@ $^
	cp obj_dir/$@/Vtb_$@ .

button_input: $(ALL_SRCS) tb/tb_button_input.sv
	@mkdir -p obj_dir/$@
	$(VERILATE) $(VERILATE_FLAGS) --Mdir obj_dir/$@ --top-module tb_$@ $^
	cp obj_dir/$@/Vtb_$@ .

# -Wall lint of the whole input path (button_input instantiates every module)
lint: $(ALL_SRCS)
	$(VERILATE) --lint-only -Wall --top-module button_input $^

clean:
	rm -rf obj_dir
	rm -rf waveform.fst
	rm -f $(addprefix Vtb_,$(TESTS))
