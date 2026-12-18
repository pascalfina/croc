// SPDX-License-Identifier: SHL-0.51

#include "apps.h"

static const char cat_art[] = "  /\\_/\\\r\n"
                              " ( o.o )\r\n"
                              "  > ^ <\r\n"
                              " /|   |\\\r\n"
                              "(_|   |_)\r\n";

static const char skull_art[] = "   _____\r\n"
                                "  /     \\\r\n"
                                " | () () |\r\n"
                                "  \\  ^  /\r\n"
                                "   |||||\r\n";

__attribute__((noinline)) static void cat(void)
{
	print("@@OUT cat\r\n");
	print(cat_art);
}

__attribute__((noinline)) static void bad(void)
{
	print("@@OUT bad\r\n");
	print(skull_art);
}

PLACE(ptr) static void (*volatile ptr)(void);

int COMPARTMENT("app1") app1_init(void)
{
	ptr = cat;
	print("@@MAP ");
	hex(ADDR(cat));
	put(' ');
	hex(ADDR(bad));
	put(' ');
	hex(ADDR(&ptr));
	put(' ');
	hex(sizeof(ptr));
	nl();
	return 0;
}

int COMPARTMENT("app1") app1_run(void)
{
	print("@@PTR ");
	hex(ADDR(ptr));
	nl();
	ptr();
	return 0;
}
