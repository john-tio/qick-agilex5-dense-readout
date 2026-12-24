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


// --------------------------------------------------------------------------------
//| Avalon ST Idle Remover 
// --------------------------------------------------------------------------------

`timescale 1ns / 100ps
module altera_avalon_st_idle_remover (

      // Interface: clk
      input              clk,
      input              reset_n,
      // Interface: ST in
      output reg         in_ready,
      input              in_valid,
      input      [7: 0]  in_data,

      // Interface: ST out 
      input              out_ready,
      output reg         out_valid,
      output reg [7: 0]  out_data
);

   // ---------------------------------------------------------------------
   //| Signal Declarations
   // ---------------------------------------------------------------------

   reg  received_esc;
   wire escape_char, idle_char;

   // ---------------------------------------------------------------------
   //| Thingofamagick
   // ---------------------------------------------------------------------

   assign idle_char = (in_data == 8'h4a);
   assign escape_char = (in_data == 8'h4d);

   always @(posedge clk or negedge reset_n) begin
      if (!reset_n) begin
         received_esc <= 0; 
      end else begin
         if (in_valid & in_ready) begin
            if (escape_char & ~received_esc) begin
                 received_esc <= 1;
            end else if (out_valid) begin
                 received_esc <= 0;
            end
         end
      end
   end

   always @* begin
      in_ready = out_ready;
      //out valid when in_valid.  Except when we get idle or escape
      //however, if we have received an escape character, then we are valid
      out_valid = in_valid & ~idle_char & (received_esc | ~escape_char);
      out_data = received_esc ? (in_data ^ 8'h20) : in_data;
   end
endmodule
`ifdef QUESTA_INTEL_OEM
`pragma questa_oem_00 "KTKus7J7BdG4n4zmYmBFmCAj2eP29uL5pv6mCQahdrIDEPAE9jIpJ1EPpEUEbfImxivai0q4HT3t1hONhKVBGLRxdxFZqlRdYuif9ONaeK4U2EkQkn2pfjB5g6ObowYgRRnbfucDqp4blD2W3IkdhRJc+GkGmCAgsz3nUo2+bGBVy5uybOv2e7xplyoYUQ5dIeBDwST7DTPP0Xl4ojpknClZCEdRl/epU2WbbLjpsrqmU3z0aQp+rZU7YpkzO/HYOrI8NZQtNotP+GI2XnkYqGzX/BW6e+ceiBqvfWuHTjlfQQPL4xdKhc5cadl9t4i2yJJuSKXlMapqqHXLrMg+Ylf0oXbn39MECTHSVcUiWnHSFXa7ZFLOkz1ykKk9X0ujFgLv8e6sYFB2da/CykhFWh2ZJVmefSyeUpp4uTc0CWQy2leqUAajd2sDyTREsnSLv7q+J4LRTfT/NDAoFD3pNLQVXQk4CnoExVlZLlnZ1mOSCO49CP8JWOkR1dOfLKoq0qzarPwjiKeeeWjqrxcF7FNlucZnaBHJQUxW5J3+97ahwOKkyR4/SE0ORjOTKsC+z57TZlqZJ0qKV+L0Bslx9i5vKsnIkmtwtfWXa26qtIS2BIE0v5MycRQdHXD5rKRyt0tPyJZAjO3uLe00ALLtKTMess2VqbP2Zgj7q3+uF5O111mCQRlEC3KuekCUGVesoC84K8Sl3w9DSbzZjY7qSB8OL0orusI6sXMWE+tQTO4xuoVLj8jkqbXjlLeNW+1solrRcHuq8r8JdfgoAMT/Lhzw8rMdHQmYnxifgt0yRZJtcsLbDRoqWpFhuRL7RC3IGgduzoN+3JjW5Cb2J2G21rLn297MUWwpbfYeKUMFwFr0HTNFWbxal/gGqaNGWqWLykjZYMzX+wAOE6WhIUIhFcMxrde6JdCVGb6nfolpVNYIG5iNZJ/1i+ZUFh+gBRBjm4oRUitUxUcE95T1XnuWapEgg6WcFq+h2RZh5Li4h6qk5FlNXP0dgS1RT2hmZf53"
`endif