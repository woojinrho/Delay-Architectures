// tb_delay.v — Self-checking testbench. Feeds random data into BOTH designs
// and checks each output against a golden model: dout(t) == din(t - N).
//   iverilog -g2012 -P tb_delay.N=64 -o sim tb/tb_delay.v rtl/*.v && vvp sim
`timescale 1ns/1ps
module tb_delay;
    parameter W      = 8;
    parameter N      = 16;
    parameter CYCLES = 5000;

    reg clk = 0;
    always #5 clk = ~clk;                 // 100 MHz

    reg  [W-1:0] din = 0;
    wire [W-1:0] dout_sr, dout_ram;

    delay_sr  #(.W(W), .N(N)) u_sr  (.clk(clk), .din(din), .dout(dout_sr));
    delay_ram #(.W(W), .N(N)) u_ram (.clk(clk), .din(din), .dout(dout_ram));

    reg [W-1:0] hist [0:CYCLES-1];        // everything we ever sent in
    integer t, err_sr = 0, err_ram = 0;

    initial begin
        for (t = 0; t < CYCLES; t = t + 1) begin
            @(negedge clk);               // change/check away from the active edge
            if (t >= N) begin             // skip the fill-up period (outputs are X)
                if (dout_sr  !== hist[t-N]) err_sr  = err_sr  + 1;
                if (dout_ram !== hist[t-N]) err_ram = err_ram + 1;
            end
            din     = $random;
            hist[t] = din;
        end
        $display("N=%0d  W=%0d  checked=%0d  sr_errors=%0d  ram_errors=%0d  -> %s",
                 N, W, CYCLES-N, err_sr, err_ram,
                 (err_sr == 0 && err_ram == 0) ? "PASS" : "FAIL");
        $finish;
    end
endmodule
