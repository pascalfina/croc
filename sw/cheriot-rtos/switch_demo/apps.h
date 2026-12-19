// SPDX-License-Identifier: SHL-0.51
//
// Two apps from different vendors on one device:
//   app1 keeps a function pointer (ptr -> good) and calls it later
//   app2 receives packets into rec_buf[32] and copies them without a length check

#pragma once

#include "port.h"

#define REC_LEN 32

int COMPARTMENT("app1") app1_init(void);
int COMPARTMENT("app1") app1_run(void);
int COMPARTMENT("app2") app2_init(void);
int COMPARTMENT("app2") app2_packet(void);
