// ==============================================================================
// AutoVision-RISC-V: Low-Level UART Device Driver Interface
// Header: uart.h
// Work Package: [WP-18][FW] Embedded ADAS Serial Driver
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
// ==============================================================================

#ifndef UART_H
#define UART_H

#include "../include/autovision_mmio.h"

#ifdef __cplusplus
extern "C" {
#endif

void     uart_init(uint16_t baud_div);
int      uart_tx_ready(void);
int      uart_rx_valid(void);
void     uart_putc(char c);
char     uart_getc(void);
int      uart_getc_nonblocking(uint8_t *byte_out);
void     uart_puts(const char *str);
void     uart_print_hex(uint32_t val, int num_digits);
void     uart_print_dec(uint32_t val);
void     uart_send_buffer(const uint8_t *buf, uint32_t len);

#ifdef __cplusplus
}
#endif

#endif // UART_H
