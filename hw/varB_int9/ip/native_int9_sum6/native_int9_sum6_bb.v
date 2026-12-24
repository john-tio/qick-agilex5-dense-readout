module native_int9_sum6 (
		input  wire [8:0]  ay,      //      ay.ay,      Data input to the 1st multiplier or top multiplier. It can also serve as one of the two inputs to the top preadder when the preadder is used. It is used in all operational modes.
		input  wire [8:0]  by,      //      by.by,      Data input to the 2nd multiplier or bottom multiplier. It can also serve as one of the two inputs to the bottom preadder when the preadder is used. It is used in all operational modes except m27x27 and m18x18_plus36.
		input  wire [8:0]  ax,      //      ax.ax,      Data input to the 1st multiplier or top multiplier. It is used in all operational modes.
		input  wire [8:0]  bx,      //      bx.bx,      Data input to the 2nd multiplier or bottom multiplier. In m18x18_plus36, it is used as data input to the adder. It is used in all operational modes except m27x27.
		input  wire [8:0]  cx,      //      cx.cx,      Data input to the 3rd multipler. It is only used in M9X9_SUMOF6.
		input  wire [8:0]  dx,      //      dx.dx,      Data input to the 4th multipler. It is only used in M9X9_SUMOF6.
		input  wire [8:0]  cy,      //      cy.cy,      Data input to the 3rd multipler. It is only used in M9X9_SUMOF6.
		input  wire [8:0]  dy,      //      dy.dy,      Data input to the 4th multipler. It is only used in M9X9_SUMOF6.
		input  wire [8:0]  ex,      //      ex.ex,      Data input to the 5th multipler. It is only used in M9X9_SUMOF6.
		input  wire [8:0]  ey,      //      ey.ey,      Data input to the 5th multipler. It is only used in M9X9_SUMOF6.
		input  wire [8:0]  fx,      //      fx.fx,      Data input to the 6th multipler. It is only used in M9X9_SUMOF6.
		input  wire [8:0]  fy,      //      fy.fy,      Data input to the 6th multipler. It is only used in M9X9_SUMOF6.
		input  wire        clr0,    //    clr0.reset,   CLEAR input to all the registers. Can be an asynchronous or synchronous CLEAR signal.
		input  wire        clr1,    //    clr1.reset,   CLEAR input to all the registers. Can be an asynchronous or synchronous CLEAR signal.
		input  wire        clk,     //     clk.clk,     Input clock port which supplies clock signal to all the registers within a DSP.
		input  wire [2:0]  ena,     //     ena.ena,     Clock enable signal ENA.
		output wire [63:0] resulta  // resulta.resulta, Result output port for the top multiplier in m18x18_full mode and the result output port for the overall DSP operation in other modes. Also used for result_real for complex_mult mode.
	);
endmodule

