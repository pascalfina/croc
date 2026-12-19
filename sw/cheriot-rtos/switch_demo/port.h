// SPDX-License-Identifier: SHL-0.51
//
// The same app code is built twice: as CHERIoT-RTOS compartments (SW0 up) and
// as a plain RV32 bare-metal program (SW0 down). This file hides the difference.

#pragma once

#include <stddef.h>
#include <stdint.h>

#ifdef __CHERI_PURE_CAPABILITY__

#include <cheri.hh>
#include <compartment.h>
#include <platform-uart.hh>
#include <thread.h>

#define HAS_CHERI 1
#define COMPARTMENT(name) __cheri_compartment(name)
#define PLACE(sec)

static inline void put(char c)
{
	MMIO_CAPABILITY(Uart, uart)->blocking_write(c);
}

static inline int can_get()
{
	return MMIO_CAPABILITY(Uart, uart)->can_read();
}

static inline char get()
{
	return MMIO_CAPABILITY(Uart, uart)->blocking_read();
}

static inline void sleep_ms(int ms)
{
	thread_millisecond_wait(ms);
}

#else

#define HAS_CHERI 0
#define COMPARTMENT(name)
// rv32.ld puts .demo.buf directly below .demo.ptr, like two neighbouring
// globals in a flat address space.
#define PLACE(sec) __attribute__((section(".demo." #sec)))

void    uart_init(void);
void    uart_write(uint8_t byte);
uint8_t uart_read(void);
int     uart_read_ready(void);

static inline void put(char c)
{
	uart_write(c);
}

static inline int can_get(void)
{
	return uart_read_ready();
}

static inline char get(void)
{
	return uart_read();
}

static inline void sleep_ms(int ms)
{
	for (volatile uint32_t i = 0; i < (uint32_t)ms * 2000; i++)
	{
	}
}

#endif

#define ADDR(p) ((uint32_t)(uintptr_t)(p))

static inline void print(const char *s)
{
	while (*s)
	{
		put(*s++);
	}
}

static inline void hexn(uint32_t v, int digits)
{
	print("0x");
	for (int i = 4 * digits - 4; i >= 0; i -= 4)
	{
		put("0123456789abcdef"[(v >> i) & 15]);
	}
}

static inline void hex(uint32_t v)
{
	hexn(v, 8);
}

// v < 100, no division (rv32i has none)
static inline void dec(uint32_t v)
{
	char tens = '0';
	for (; v >= 10; v -= 10)
	{
		tens++;
	}
	if (tens > '0')
	{
		put(tens);
	}
	put('0' + v);
}

static inline void nl(void)
{
	print("\r\n");
}
