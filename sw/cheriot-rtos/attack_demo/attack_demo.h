// SPDX-License-Identifier: SHL-0.51

#pragma once

#include <cdefs.h>
#include <string.h>
#include <debug.hh>
#include <platform-uart.hh>
#include <thread.h>
#include <stdio.h>
#include <cheri.hh>


int __cheri_compartment("net") net_poll();


