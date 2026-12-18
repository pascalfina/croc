/* SPDX-License-Identifier: SHL-0.51
 *
 * RV32 (CHERIoT off) build of the switch demo. Same layout as sw/link.ld, but
 * larger, and with rec_buf placed directly below app1's ptr.
 */

OUTPUT_ARCH("riscv")
ENTRY(_start)

MEMORY
{
	APP   (rwxail) : ORIGIN = 0x80000000, LENGTH = 0x8000
	STACK (rw)     : ORIGIN = 0x80008000, LENGTH = 0x1000
}

PHDRS
{
	text PT_LOAD FLAGS(5);
	data PT_LOAD FLAGS(6);
}

SECTIONS
{
	/DISCARD/ :
	{
	*(.riscv.attributes)
	*(.comment)
	}

	. = ORIGIN(APP);

	.vectors : ALIGN(4)
	{
	KEEP(*(.vectors))
	} > APP :text

	.text._start : ALIGN(4)
	{
	*(.text._start)
	} > APP :text

	.text : ALIGN(4)
	{
	*(.text)
	*(.text.*)
	*(.rodata)
	*(.rodata.*)
	*(.srodata)
	*(.srodata.*)
	} > APP :text

	.misc : ALIGN(4)
	{
	*(.sdata)
	*(.sdata.*)
	*(.data)
	*(.data.*)
	*(.sbss)
	*(.sbss.*)
	*(.bss)
	*(.bss.*)
	*(COMMON)
	} > APP :data

	.demo : ALIGN(4)
	{
	*(.demo.buf)
	*(.demo.ptr)
	} > APP :data
}

PROVIDE(__global_pointer$ = ADDR(.misc) + SIZEOF(.misc) / 2);
PROVIDE(__stack_limit = ORIGIN(STACK));
PROVIDE(__stack_pointer$ = ORIGIN(STACK) + LENGTH(STACK));

PROVIDE(_eoc = 0x02000100);
PROVIDE(_trap_vector_base = 0x02000200);
PROVIDE(_trap_handler_wrapper = 0x02000300);
PROVIDE(_trap_exit = 0x02000400);
PROVIDE(corestatus = 0x03000008);
