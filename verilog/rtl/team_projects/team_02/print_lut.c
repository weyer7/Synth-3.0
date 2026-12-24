// #include <stdio.h>
// #include <math.h>

// long int min(long int, long int);

// int main (void) {
//     double volume_mult = 0;
//     long int out = 0;
//     printf("        16'd0: q0p16_mult_o = 0;\n");
//     for (int i = 1; i < 512; i ++) {
//         printf("        16'd%d: ", i);
//         volume_mult = pow(10, ( -(70.0 / 20.0) * (1 - (i / 511.0))));
//         out = min((long int)round(volume_mult * 65536.0), (long int)65535);
//         printf("q0p16_mult_d = 16'd%ld;\n", out);
//     }
//     return 0;
// }

// long int min (long int a, long int b) {
//     if (a <= b) {
//         return a;
//     } else {
//         return b;
//     }
// }

#include <stdio.h>
#include <math.h>

int main(void) {
    const double f_clk = 2500000.0;
    const unsigned long max_23 = (1UL << 23) - 1; /* 8388607 */

    for (int n = 0; n < 128; n++) {
        double freq_hz = 440.0 * pow(2.0, (n - 69.0) / 12.0);
        double cycles = f_clk / freq_hz;

        /* Use llround(cycles) - 1 if your counter rolls over on count == rollover
         * (inclusive 0..rollover -> rollover+1 clocks per full period).
         * Divide f_clk by (2.0 * freq_hz) if toggling a square wave per rollover. */
        unsigned long rollover = (unsigned long)llround(cycles);
        if (rollover > max_23) {
            rollover = max_23;
        }

        printf("        7'd%d: rollover_d = 19'd%lu; // %.4f Hz\n",
               n, (rollover << 0u), freq_hz);
    }
    return 0;
}