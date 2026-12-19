// SPDX-License-Identifier: SHL-0.51

#include "apps.h"

static void phase(const char *name)
{
	print("main: ");
	print(name);
	print("()\r\n");
}

static void run(void)
{
	print(HAS_CHERI ? "CHERIoT on\r\n" : "CHERIoT off\r\n");
	while (1)
	{
		phase("app1_init");
		app1_init();
		sleep_ms(400);
		phase("app2_init");
		app2_init();
		sleep_ms(400);
		phase("app2_packet");
		app2_packet();
		sleep_ms(400);
		phase("app1_run");
		app1_run();
		sleep_ms(1500);
	}
}

#if HAS_CHERI
void COMPARTMENT("main") entry()
{
	run();
}
#else
int main(void)
{
	uart_init();
	run();
	return 0;
}
#endif
