// SPDX-License-Identifier: SHL-0.51

#include "apps.h"

static const char cat_art[] = "  /\\_/\\\r\n"
                              " ( ^.^ )\r\n"
                              "  > w <\r\n"
                              " /|   |\\\r\n"
                              "(_|   |_)\r\n";

static const char skull_art[] = "   _____\r\n"
                                "  /     \\\r\n"
                                " | () () |\r\n"
                                "  \\  ^  /\r\n"
                                "   |||||\r\n";

__attribute__((noinline)) static void good(void)
{
	print("app1: good()\r\n");
	print(cat_art);
}

__attribute__((noinline)) static void bad(void)
{
	print("app1: bad()\r\n");
	print(skull_art);
}

PLACE(ptr) static void (*volatile ptr)(void);

#if HAS_CHERI
static void field(const char *name)
{
	nl();
	print("app1: ptr.");
	print(name);
	print(" = ");
}
#endif

int COMPARTMENT("app1") app1_init(void)
{
	ptr = good;
	print("app1: good() @ ");
	hex(ADDR(good));
	nl();
	print("app1: bad()  @ ");
	hex(ADDR(bad));
	nl();
	print("app1: ptr    @ ");
	hex(ADDR(&ptr));
	print(" = ");
	hex(ADDR(ptr));
#if HAS_CHERI
	static const char perms[] = "GLLGSDLMSLLDMCSREXUSSEU0";
	void             *cap     = (void *)ptr;
	field("tag  ");
	dec(__builtin_cheri_tag_get(cap));
	field("base ");
	hex(__builtin_cheri_base_get(cap));
	field("len  ");
	hex(__builtin_cheri_length_get(cap));
	field("otype");
	hexn(__builtin_cheri_type_get(cap), 1);
	field("perms");
	for (int i = 0; i < 12; i++)
	{
		if (__builtin_cheri_perms_get(cap) >> i & 1)
		{
			put(perms[2 * i]);
			put(perms[2 * i + 1]);
			put(' ');
		}
	}
#endif
	nl();
	return 0;
}

int COMPARTMENT("app1") app1_run(void)
{
	print("app1: ptr() -> ");
	hex(ADDR(ptr));
	nl();
	ptr();
	return 0;
}
