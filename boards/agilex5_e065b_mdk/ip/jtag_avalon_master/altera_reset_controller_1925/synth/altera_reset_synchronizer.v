// (C) 2001-2026 Altera Corporation. All rights reserved.
// Your use of Altera Corporation's design tools, logic functions and other 
// software and tools, and its AMPP partner logic functions, and any output 
// files from any of the foregoing (including device programming or simulation 
// files), and any associated documentation or information are expressly subject 
// to the terms and conditions of the Altera Program License Subscription 
// Agreement, Altera IP License Agreement, or other applicable 
// license agreement, including, without limitation, that your use is for the 
// sole purpose of programming logic devices manufactured by Altera and sold by 
// Altera or its authorized distributors.  Please refer to the applicable 
// agreement for further details.


// $Id: //acds/rel/26.3/ip/iconnect/merlin/altera_reset_controller/altera_reset_synchronizer.v#1 $
// $Revision: #1 $
// $Date: 2026/08/06 $

// -----------------------------------------------
// Reset Synchronizer
// -----------------------------------------------
`timescale 1 ns / 1 ns

module altera_reset_synchronizer
#(
    parameter ASYNC_RESET = 1,
    parameter DEPTH       = 2
)
(
    input   reset_in /* synthesis ALTERA_ATTRIBUTE = "SUPPRESS_DA_RULE_INTERNAL=R101" */,

    input   clk,
    output  reset_out
);

    // -----------------------------------------------
    // Synchronizer register chain. We cannot reuse the
    // standard synchronizer in this implementation 
    // because our timing constraints are different.
    //
    // Instead of cutting the timing path to the d-input 
    // on the first flop we need to cut the aclr input.
    // 
    // We omit the "preserve" attribute on the final
    // output register, so that the synthesis tool can
    // duplicate it where needed.
    // -----------------------------------------------
    (*preserve*) reg [DEPTH-1:0] altera_reset_synchronizer_int_chain;
    reg altera_reset_synchronizer_int_chain_out;

    generate if (ASYNC_RESET) begin

        // -----------------------------------------------
        // Assert asynchronously, deassert synchronously.
        // -----------------------------------------------
        always @(posedge clk or posedge reset_in) begin
            if (reset_in) begin
                altera_reset_synchronizer_int_chain <= {DEPTH{1'b1}};
                altera_reset_synchronizer_int_chain_out <= 1'b1;
            end
            else begin
                altera_reset_synchronizer_int_chain[DEPTH-2:0] <= altera_reset_synchronizer_int_chain[DEPTH-1:1];
                altera_reset_synchronizer_int_chain[DEPTH-1] <= 0;
                altera_reset_synchronizer_int_chain_out <= altera_reset_synchronizer_int_chain[0];
            end
        end

        assign reset_out = altera_reset_synchronizer_int_chain_out;
     
    end else begin

        // -----------------------------------------------
        // Assert synchronously, deassert synchronously.
        // -----------------------------------------------
        always @(posedge clk) begin
            altera_reset_synchronizer_int_chain[DEPTH-2:0] <= altera_reset_synchronizer_int_chain[DEPTH-1:1];
            altera_reset_synchronizer_int_chain[DEPTH-1] <= reset_in;
            altera_reset_synchronizer_int_chain_out <= altera_reset_synchronizer_int_chain[0];
        end

        assign reset_out = altera_reset_synchronizer_int_chain_out;
 
    end
    endgenerate

endmodule

`ifdef QUESTA_INTEL_OEM
`pragma questa_oem_00 "QJAeEeVqAPL8bcuz+/9nL0m37Vhrvc2V2/Mm8/YKAIZHRNCT9KCWiS5PX0N5XlaxLNuUDZLqto6UV4/XOthC+kigOMaWh7K0Y98VDJEKaIX0qJrPRMe5N1jOR3g9uqIduQT/Tf47a5dUzwwjGE4dLRvZDwfTATXF51wVZ5M04cS9XtB6q0rfgaE59UixBwp0MbEX4n1KLpQDHaoZybKAuUtrPHMhj6+krKK5Ppuzn2VgAJ6jhvRVEJR8Qca+kJMXAV5/Ahmx5rDREVDRYaSgv4undTrIIX/zv9rp9z/9YY/Lvcz9wEIdoTkUF0UTgQhS/YwPAH0UEClbx8Yt95don5TMrdjLHPu/VehK0eIMMFZzUmLre9S1Lu/HdR3rxVVVOxWcQFaGOql0w+uvbTazklEaFli7YcOxwOwIgv51yKuchm/sMDCwsD8r/zUtivcFqvmu1pMmhzmbgUJ45Y1dHVPHVWvKWSt1zr7RfPdSY88HkNoQtySeTIwLdKStc9Rymf6gfRJEjuKbvL2vwpL8ZsE3hOXb+5ueY6TnBiUT/9CK8reqJvw0oW6Ei09zbv4fh4kMJEto8Fk+43IhcOPtYA5HRugnCoc+pE8efKJijEthDmNH1yFMvsHiBNGcmMVpzgNFRT9QC4rqHiSXJJp1lVDBly2+1u7GdCuOd4Ie3J8b40/PhVrzxzuCRT4/QBSGz2IfsjcDPzbE5hX/XgrRbvX7gvm7q4Cnus7u9FL7GgPeBKXK+yiqUsORrVQE06CfMV+OcTHlTP5FCPYcZafOGnPVdHP85DUICUqrj5slu/I0SPlGcmjjgHVbz+wG5n+6tFp2fvwHHcLyZYbIsbqNdqGpCu6m5KEsrxcbIWM2iTF6L6csuVl10sZf8/9/JvQnUFPbNdXDTMpPHwazmoBIXpVFLPzqghFTFqs2ausqKMR9hBgeplxM1T0jvT26RmHNLeKGPFFYpVz/Wq6ieskYfSA5LYkmdyOWoKMiG8lfwVL6i+DQZLa8G5226Y1Jncdy"
`endif