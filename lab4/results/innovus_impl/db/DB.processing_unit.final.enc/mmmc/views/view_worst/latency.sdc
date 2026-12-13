set_clock_latency -source -early -max   -0.016 [get_ports {clk}] -clock clk 
set_clock_latency -source -late -max   -0.016 [get_ports {clk}] -clock clk 
