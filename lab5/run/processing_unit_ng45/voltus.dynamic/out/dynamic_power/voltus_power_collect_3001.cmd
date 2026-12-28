set_message -limit 20 
sxclDesign design /home/d.zavarnitsyn/digital_flow_2026/lab5/run/processing_unit_ng45/voltus.dynamic/out/dynamic_power
design rUseSfeDefParser  1
design rSuppressStdout  1
design calLef /home/d.zavarnitsyn/digital_flow_2026/lab5/run/processing_unit_ng45/voltus.dynamic/out/dynamic_power/voltus_dummy.lef
design calDef voltus_dummy.def
sxclPowerMeter ChipPwr design
create_result_json -dir {/home/d.zavarnitsyn/digital_flow_2026/lab5/run/processing_unit_ng45/voltus.dynamic/out/dynamic_power}