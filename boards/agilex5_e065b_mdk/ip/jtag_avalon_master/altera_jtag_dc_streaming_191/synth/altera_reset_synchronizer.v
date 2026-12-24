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
`pragma questa_oem_00 "KTKus7J7BdG4n4zmYmBFmCAj2eP29uL5pv6mCQahdrIDEPAE9jIpJ1EPpEUEbfImxivai0q4HT3t1hONhKVBGLRxdxFZqlRdYuif9ONaeK4U2EkQkn2pfjB5g6ObowYgRRnbfucDqp4blD2W3IkdhRJc+GkGmCAgsz3nUo2+bGBVy5uybOv2e7xplyoYUQ5dIeBDwST7DTPP0Xl4ojpknClZCEdRl/epU2WbbLjpsrpEy7sN2CUFKXxzPVXwzkZaIAZJwd0n8xP8W7H1/TMMTbSRqJP2CdPTwc6Dr/Z3gO3C+O44/ln6Z1Q7oJqt5719m0Qw5onNFIZgru+R4Xts/to5UvJKwsoZmrMaGFrbn2V52ItIQud7JMqRqRxuoAcR9DI4W5KLU6/CikMAOw5KLUTrx2e9D8Q4EEwMbaX/EVrhDGN3l+VVFSVXKazufCsu/fa53ajhrVRMM7X4K9qoIvqmOyDKhSc/z7ck1zYpPbn+dkuXWB4yUjeGyu+GCn0YJhC+S81l6YLGuA5kluerR2xah/2SkUjEWwv65VKy790He2qR5BmFOw3vX8s+EOzfHC6k1O+EB1pVKpx9A+/+T5tlqXBjgy9ft81M1E2bYNduRYmf8MeYjzccaRei51pqGHAeXQnd0p5yoM//TKxE8XbXYWS5vuROCUOB/xA0Kq6blpSZft5yyytLlcLix091rcYoBB0q35UfMiQJSCVQf3Ed3NKWmq7898xmwQ3JRuML86toiIZzB0CNIAm/bGxykh1488tCn2R5hyADHQdphERZr035V2LJp6cm43CGM+9cdLEb8CMTXJFW/4wCnhvoc19lFPwTGwi0SGPPg2N9ZNIFdraEWmtC08FXUUSE1huzjMZJ+b55lX2nMRSfH/Y0MrI7sJVBMuh4+9rr6M7pCL88v7aQvtG++PHXRxKYsfaBboZ3jcX2ksVc7BFZO7RcZmE47XV5qU7ZfWhb2DawGUdc5IId5qjrbVCVYtxT2bD0LGdACxU8R4t3lO3ZKX6I"
`endif