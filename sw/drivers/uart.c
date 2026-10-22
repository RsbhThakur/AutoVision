// ==============================================================================
// AutoVision-RISC-V: Low-Level UART Device Driver Implementation
// Module: uart.c
// Work Package: [WP-18][FW] Embedded ADAS Serial Driver
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
// ==============================================================================

#include "uart.h"

void uart_init(uint16_t baud_div) {
    if (baud_div == 0) {
        baud_div = UART_DEFAULT_BAUD_DIV;
    }
    REG_UART_BAUD_DIV = (uint32_t)baud_div;
}

int uart_tx_ready(void) {
    return (REG_UART_STATUS & UART_STATUS_TX_READY) ? 1 : 0;
}

int uart_rx_valid(void) {
    return (REG_UART_STATUS & UART_STATUS_RX_VALID) ? 1 : 0;
}

void uart_putc(char c) {
    // Spin-wait until hardware TX transmitter FIFO is ready
    while (!uart_tx_ready()) {
        // busy wait
    }
    REG_UART_DATA = (uint32_t)(uint8_t)c;
}

char uart_getc(void) {
    // Spin-wait until a complete valid byte is received
    while (!uart_rx_valid()) {
        // busy wait
    }
    return (char)(REG_UART_DATA & 0xFFU);
}

int uart_getc_nonblocking(uint8_t *byte_out) {
    if (uart_rx_valid()) {
        *byte_out = (uint8_t)(REG_UART_DATA & 0xFFU);
        return 1;
    }
    return 0;
}

void uart_puts(const char *str) {
    if (!str) return;
    while (*str) {
        if (*str == '\n') {
            uart_putc('\r');
        }
        uart_putc(*str++);
    }
}

void uart_print_hex(uint32_t val, int num_digits) {
    const char hex_chars[] = "0123456789ABCDEF";
    if (num_digits > 8) num_digits = 8;
    if (num_digits <= 0) num_digits = 8;
    for (int i = num_digits - 1; i >= 0; i--) {
        uint32_t nibble = (val >> (i * 4)) & 0x0FU;
        uart_putc(hex_chars[nibble]);
    }
}

void uart_print_dec(uint32_t val) {
    char buf[12];
    int idx = 0;
    if (val == 0) {
        uart_putc('0');
        return;
    }
    while (val > 0) {
        buf[idx++] = (char)('0' + (val % 10));
        val /= 10;
    }
    for (int i = idx - 1; i >= 0; i--) {
        uart_putc(buf[i]);
    }
}

void uart_send_buffer(const uint8_t *buf, uint32_t len) {
    for (uint32_t i = 0; i < len; i++) {
        uart_putc((char)buf[i]);
    }
}
