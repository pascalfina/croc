# Test of a second hold repair pass after the post-GRT repair of stage 04.
# Loads 04-01_croc.grt_repaired and writes only reports/test_hold2_*.rpt and logs/test_hold2.log,
# the files of a running flow are not touched.

source scripts/startup.tcl
# The flow running in parallel already uses the other cores
set_thread_count 2

load_checkpoint 04-01_${proj_name}.grt_repaired

setDefaultParasitics
set_dont_use $dont_use_cells

# The checkpoint holds no global routes, route again with the settings of 04_routing.tcl
set_global_routing_layer_adjustment TopMetal1 0.0
set_routing_layers -signal Metal2-TopMetal1 -clock Metal2-TopMetal1
global_route -allow_congestion
estimate_parasitics -global_routing
report_metrics "test_hold2_before"

grt::set_verbose 0

utl::report "Second hold repair"
repair_timing -hold -hold_margin 0.1 -verbose -repair_tns 100

global_route -start_incremental -allow_congestion
detailed_placement
global_route -end_incremental -allow_congestion -verbose

estimate_parasitics -global_routing
report_metrics "test_hold2_after"
