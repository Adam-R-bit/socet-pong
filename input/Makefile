VERILATE := verilator
VERILATE_FLAGS := --binary --trace-fst

SRCS := src/sync_2ff.sv src/button_debounce.sv

button_debounce: $(SRCS) tb/tb_button_debounce.sv
	$(VERILATE) $(VERILATE_FLAGS) --top-module tb_button_debounce $^
	cp obj_dir/Vtb_button_debounce .

lint: $(SRCS)
	$(VERILATE) --lint-only -Wall --top-module button_debounce $^

clean:
	rm -rf obj_dir
	rm -rf waveform.fst
	rm -f Vtb_button_debounce
