-- SPDX-License-Identifier: SHL-0.51

set_project("Croc CHERIoT Attack Demo")
sdkdir = path.join(os.scriptdir(), "../../../cheriot-rtos/sdk")
includes(sdkdir)
set_toolchains("cheriot-clang")

option("board")
	set_default("sail")

compartment("main")
	add_files("main.cc")

compartment("net")
	add_files("net.cc")

firmware("attack_demo")
	add_deps("freestanding", "debug", "stdio")
	add_deps("main", "net")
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
