# 若目前已在模擬中，先結束前一次模擬
quit -sim

# 建立並對應 work library
if {[file exists work]} {
    vdel -all -lib work
}
vlib work
vmap work work

# 編譯 RTL 與 Testbench
vlog -work work +acc \
    ../../RTL/syn_fifo.v \
    ../../verilog_testbench/tb_simple_syn_fifo.v \
    ../../verilog_testbench/fifo_ref_model.v

# 啟動模擬（-voptargs=+acc 保留訊號方便看波形）
vsim -voptargs=+acc work.tb_simple_syn_fifo

# 加入頂層與 DUT 訊號到 Wave 視窗（使用 -group 分群）
add wave -group "Testbench" /tb_simple_syn_fifo/*
add wave -group "DUT (syn_fifo)" -recursive /tb_simple_syn_fifo/dut/*


add wave -group "DUT (syn_fifo)" -group "mem_ram" /tb_simple_syn_fifo/dut/mem_ram

# 執行模擬（若 TB 內有 $finish / $stop 會自動停下）
run -all