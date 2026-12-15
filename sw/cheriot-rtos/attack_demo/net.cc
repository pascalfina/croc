#include "attack_demo.h"

#define MAX_LENGTH (256 * sizeof(char))

using Debug = ConditionalDebug<true, "net">;

#define WINDOW (128)

extern "C" ErrorRecoveryBehaviour
compartment_error_handler(ErrorState *frame, size_t mcause, size_t mtval)
{
    auto [exceptionCode, registerNumber] = CHERI::extract_cheri_mtval(mtval);
    void **faultingRegister = frame->get_register_value(registerNumber);

    if (faultingRegister != nullptr)
    {
        Debug::log("@@TRAP {} {} {}", exceptionCode, frame->pcc, *faultingRegister);
    }
    else
    {
        Debug::log("@@TRAP {} {}", exceptionCode, frame->pcc);
    }

    return ErrorRecoveryBehaviour::ForceUnwind;
}

__attribute__((noinline)) static void report_stack(volatile char* arr, int tag, ptraddr_t ret)
{
    char *sp     = (char *)__builtin_cheri_stack_get();
    char *window = (char *)__builtin_cheri_address_set(sp, (ptraddr_t)arr);

    int off = 0;
    char line[2 * WINDOW + 1];

    while (*(uint32_t *)(window + off - 8) != ret)
    {
        snprintf(&line[2 * off], 3, "%02x", (uint8_t)window[off]);
        off ++;
    }
    
    Debug::log("@@STEP {} {} {}", (const char *)line, tag, (ptraddr_t)arr);


}

__attribute__((noinline)) static void handle_packet(char* string, int len)
{
    volatile char out[8];
    volatile struct { char buf[32]; volatile char *ptr; } s;
    s.ptr = out;

    for (size_t i = 0; i < len; i++)
    {
        s.buf[i] = string[i];
        thread_millisecond_wait(150);
        ptraddr_t ret = (ptraddr_t)__builtin_return_address(0);
        report_stack(s.buf, __builtin_cheri_tag_get(s.ptr), ret);
    }

    for (size_t i = 0; i < len && i < sizeof(out); i++)
    {
        s.ptr[i] = string[i];
    }
}

static char hex(char c)
{
    return c <= '9' ? c - '0' : (c | 0x20) - 'a' + 10;
}


int __cheri_compartment("net") net_poll() {

    auto uart = MMIO_CAPABILITY(Uart, uart); 

    char input_arr[MAX_LENGTH];
    char c;

    int len = 0;

    do {

        while (!uart->can_read()) 
        {
            thread_millisecond_wait(10); 
        }
        c = uart->blocking_read();

        input_arr[len] = c;

        len++;

    } while (!(c == '\n' || c == '\r' || len >= MAX_LENGTH));

    len /= 2;
    for (int i = 0; i < len; i++)
    {
        input_arr[i] = hex(input_arr[2 * i]) << 4 | hex(input_arr[2 * i + 1]);
    }

    Debug::log("@@RX {}", len);
    handle_packet(input_arr, len);

    return 0;


}


