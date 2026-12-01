# 若目前已在模擬中，先結束前一次模擬
quit -sim

# 建立並對應 work library
if {[file exists work]} {
    vdel -all -lib work
}
vlib work
vmap work work

# 編譯 RTL、Interface、Package（含所有 SV Class）與 Top
vlog -sv -work work +acc \
    ../../RTL/sync_fifo.v \
    ../interface/fifo_if.sv \
    ../sv/fifo_pkg.sv \
    ../sv/tb_top.sv

# 啟動模擬
vsim -voptargs=+acc work.tb_top

# 加入頂層與 DUT 訊號到 Wave 視窗
add wave -group "tb_top" /tb_top/*
add wave -group "Interface" /tb_top/top_io/*
add wave -group "DUT (sync_fifo)" -recursive /tb_top/dut/*

run -all