// delay_sr.v — Baseline: N-cycle delay built from a chain of N flip-flops.
// Every FF gets the clock every cycle, so clock + data switching grow with N.
//
// shreg_extract = "no" stops Vivado from packing the chain into SRL LUTs.
// Without it, Vivado quietly "fixes" the problem for you and the comparison
// is meaningless. (Try removing it later — that's the plot twist in the README.)
module delay_sr #(
    parameter W = 8,    // data width
    parameter N = 16    // delay in clock cycles (N >= 3)
)(
    input  wire         clk,
    input  wire [W-1:0] din,
    output wire [W-1:0] dout
);
    (* shreg_extract = "no" *) reg [W-1:0] sr [0:N-1];

    integer i;
    always @(posedge clk) begin
        sr[0] <= din;
        for (i = 1; i < N; i = i + 1)
            sr[i] <= sr[i-1];
    end

    assign dout = sr[N-1];
endmodule
