// SPDX-License-Identifier: SHL-0.51

#include "apps.h"

#define MAX_PKT 64

PLACE(buf) static char rec_buf[REC_LEN];

static int nib(char c)
{
	return c <= '9' ? c - '0' : (c | 0x20) - 'a' + 10;
}

static int is_hex(char c)
{
	return (c >= '0' && c <= '9') || ((c | 0x20) >= 'a' && (c | 0x20) <= 'f');
}

#if HAS_CHERI
extern "C" ErrorRecoveryBehaviour
compartment_error_handler(ErrorState *frame, size_t mcause, size_t mtval)
{
	auto [code, reg] = CHERI::extract_cheri_mtval(mtval);
	void **cap       = frame->get_register_value(reg);

	print("@@TRAP ");
	hex((uint32_t)code);
	put(' ');
	hex(ADDR(frame->pcc));
	if (cap != nullptr)
	{
		put(' ');
		hex(__builtin_cheri_address_get(*cap));
		put(' ');
		hex(__builtin_cheri_base_get(*cap));
		put(' ');
		hex(__builtin_cheri_length_get(*cap));
	}
	nl();
	return ErrorRecoveryBehaviour::ForceUnwind;
}
#endif

int COMPARTMENT("app2") app2_init(void)
{
	volatile char *dst = rec_buf;
	for (int i = 0; i < REC_LEN; i++)
	{
		dst[i] = 0;
	}
	print("@@BUF ");
	hex(ADDR(rec_buf));
	put(' ');
	hex(REC_LEN);
	nl();
	return 0;
}

int COMPARTMENT("app2") app2_packet(void)
{
	char pkt[MAX_PKT];
	int  len = 0;
	int  hi  = -1;
	char c;

	while (len == 0)
	{
		do
		{
			while (!can_get())
			{
				sleep_ms(10);
			}
			c = get();
			if (is_hex(c) && len < MAX_PKT)
			{
				if (hi < 0)
				{
					hi = nib(c);
				}
				else
				{
					pkt[len++] = (char)(hi << 4 | nib(c));
					hi         = -1;
				}
			}
		} while (c != '\n' && c != '\r');
	}

	print("@@RX ");
	hex(len);
	nl();

	volatile char *dst = rec_buf;
	for (int i = 0; i < len; i++)
	{
		dst[i] = pkt[i];
		print("@@W ");
		hex(i);
		put(' ');
		hex((uint8_t)pkt[i]);
		nl();
		sleep_ms(150);
	}
	return 0;
}
