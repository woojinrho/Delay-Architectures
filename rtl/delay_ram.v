// delay_ram.v — Proposed: N-cycle delay built from a RAM circular buffer.
// Each cycle: read the OLD value at ptr, write the NEW value to the same ptr,
// then advance ptr. Only one write + one read + one counter per cycle,
// no matter how big N is.
//
// Why depth = N-1 and not N?  The registered read adds one cycle of latency,
// so N-1 memory slots + 1 output register = N cycles total, which matches
// delay_sr exactly. (The testbench proves it.)
module delay_ram #(
    parameter W = 8,    // data width
    parameter N = 16    // delay in clock cycles (N >= 3)
)(
    input  wire         clk,
    input  wire [W-1:0] din,
    output reg  [W-1:0] dout
);
    localparam D  = N - 1;           // memory depth
    localparam AW = $clog2(D);       // address width

    (* ram_style = "block" *) reg [W-1:0] mem [0:D-1];
    reg [AW-1:0] ptr = 0;

    always @(posedge clk) begin
        dout     <= mem[ptr];        // read-first: grab the value from N-1 cycles ago
        mem[ptr] <= din;             // then overwrite it with the new sample
        ptr      <= (ptr == D-1) ? {AW{1'b0}} : ptr + 1'b1;
    end
endmodule
