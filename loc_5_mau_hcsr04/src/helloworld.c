#include "xparameters.h"
#include "xil_io.h"
#include "xil_types.h"
#include "xil_printf.h"
#include "sleep.h"

/* Neu build bao thieu macro thi kiem tra ten trong xparameters.h */
#define MED_BASE       XPAR_MEDIAN_IP_0_S00_AXI_BASEADDR
#define MED_DATA_IN    (MED_BASE + 0x00)
#define MED_DATA_OUT   (MED_BASE + 0x04)
#define MED_STATUS     (MED_BASE + 0x08)

/* axi_gpio_0: LED + nut nhan (board interface) */
#define GPIO_BASE      XPAR_AXI_GPIO_0_BASEADDR
#define GPIO_LED_DATA  (GPIO_BASE + 0x00)
#define GPIO_LED_TRI   (GPIO_BASE + 0x04)
#define GPIO_BTN_DATA  (GPIO_BASE + 0x08)
#define GPIO_BTN_TRI   (GPIO_BASE + 0x0C)

/* axi_gpio_1: kenh 1 = Trig (out), kenh 2 = Echo (in) */
#define SR_BASE        XPAR_AXI_GPIO_1_BASEADDR
#define SR_TRIG_DATA   (SR_BASE + 0x00)
#define SR_TRIG_TRI    (SR_BASE + 0x04)
#define SR_ECHO_DATA   (SR_BASE + 0x08)
#define SR_ECHO_TRI    (SR_BASE + 0x0C)

/* axi_timer_0: dung lam bo dem tu chay 100 MHz */
#define TMR_BASE       XPAR_AXI_TIMER_0_BASEADDR
#define TMR_TCSR0      (TMR_BASE + 0x00)
#define TMR_TLR0       (TMR_BASE + 0x04)
#define TMR_TCR0       (TMR_BASE + 0x08)

#define TIMEOUT_CLK    3000000u   /* 30 ms, khong co vat can thi coi nhu xa nhat */
#define BTN_MASK       0x1        /* BTN0 */
#define POLL_MS        10
#define SAMPLE_EVERY   20         /* 20 x 10 ms = 200 ms / mau (HC-SR04 can >= 60 ms) */

static inline u32 now(void) { return Xil_In32(TMR_TCR0); }

static void timer_start(void)
{
    Xil_Out32(TMR_TLR0, 0);
    Xil_Out32(TMR_TCSR0, 0x20);   /* LOAD0: nap 0 */
    Xil_Out32(TMR_TCSR0, 0x80);   /* ENT0: bat dau dem len */
}

/* Tra ve khoang cach (cm), gioi han 0..255. Khong thay echo -> 255 */
static u8 sr04_read_cm(void)
{
    u32 t, t0;

    /* xung Trig 15 us */
    Xil_Out32(SR_TRIG_DATA, 1);
    t = now();
    while ((now() - t) < 1500) { }
    Xil_Out32(SR_TRIG_DATA, 0);

    /* cho Echo len muc cao */
    t = now();
    while ((Xil_In32(SR_ECHO_DATA) & 1) == 0)
        if ((now() - t) > TIMEOUT_CLK) return 255;

    /* do thoi gian Echo o muc cao */
    t0 = now();
    while (Xil_In32(SR_ECHO_DATA) & 1)
        if ((now() - t0) > TIMEOUT_CLK) return 255;

    u32 cm = ((now() - t0) + 2900) / 5800;   /* 100 MHz: us = clk/100, cm = us/58 */
    return (cm > 255) ? 255 : (u8)cm;
}

int main(void)
{
    u8  w[5] = {0};     /* cua so de in, w[0] cu nhat */
    int n = 0, paused = 0, prev_btn = 0, tick = 0;

    Xil_Out32(GPIO_BTN_TRI, 0xF);
    Xil_Out32(GPIO_LED_TRI, 0x0);
    Xil_Out32(GPIO_LED_DATA, 0x0);
    Xil_Out32(SR_TRIG_TRI, 0x0);     /* Trig: output */
    Xil_Out32(SR_ECHO_TRI, 0x1);     /* Echo: input */
    Xil_Out32(SR_TRIG_DATA, 0);
    timer_start();

    for (int i = 0; i < 5; i++) Xil_Out32(MED_DATA_IN, 0);   /* xoa cua so trong IP */

    xil_printf("\r\n--- HC-SR04 + median 5 mau | BTN0: tam dung / tiep tuc ---\r\n");

    while (1) {
        /* nut BTN0: bat canh len de dao trang thai */
        int btn = (Xil_In32(GPIO_BTN_DATA) & BTN_MASK) ? 1 : 0;
        if (btn && !prev_btn) {
            paused = !paused;
            Xil_Out32(GPIO_LED_DATA, paused ? 0x1 : 0x0);
            xil_printf(paused ? "--- TAM DUNG ---\r\n" : "--- TIEP TUC ---\r\n");
            usleep(50000);
        }
        prev_btn = btn;

        if (!paused && ++tick >= SAMPLE_EVERY) {
            tick = 0;

            u8 s = sr04_read_cm();
            Xil_Out32(MED_DATA_IN, s);

            for (int i = 0; i < 4; i++) w[i] = w[i + 1];
            w[4] = s;
            n++;

            if (n < 5) {
                xil_printf("mau %d: %d cm\r\n", n, s);
            } else {
                (void)Xil_In32(MED_STATUS);
                u32 med = Xil_In32(MED_DATA_OUT) & 0xFF;
                xil_printf("%d %d %d %d %d  ->  median: %d cm\r\n",
                           w[0], w[1], w[2], w[3], w[4], med);
            }
        }
        usleep(POLL_MS * 1000);
    }
    return 0;
}
