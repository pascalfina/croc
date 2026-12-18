-- SPDX-License-Identifier: SHL-0.51

set_project("Croc CHERIoT Switch Demo")
sdkdir = path.join(os.scriptdir(), "../../../cheriot-rtos/sdk")
includes(sdkdir)
set_toolchains("cheriot-clang")

option("board")
	set_default("sail")

compartment("main")
	add_files("main.cc")

compartment("app1")
	add_files("app1.cc")

compartment("app2")
	add_files("app2.cc")

firmware("switch_demo")
	add_deps("freestanding")
	add_deps("main", "app1", "app2")
	on_load(function(target)
		target:values_set("threads", {
			{
				compartment = "main",
				priority = 2,
				entry_point = "entry",
				stack_size = 0x800,
				trusted_stack_frames = 6
			}
		}, {expand = false})
	end)
