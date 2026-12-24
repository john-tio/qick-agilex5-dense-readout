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
//| Avalon ST Idle Inserter 
// --------------------------------------------------------------------------------

`timescale 1ns / 100ps
module altera_avalon_st_idle_inserter (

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
         if (in_valid & out_ready) begin
            if ((idle_char | escape_char) & ~received_esc & out_ready) begin
                 received_esc <= 1;
            end else begin
                 received_esc <= 0;
            end
         end
      end
   end

   always @* begin
      //we are always valid
      out_valid = 1'b1;
      in_ready = out_ready & (~in_valid | ((~idle_char & ~escape_char) | received_esc));
      out_data = (~in_valid) ? 8'h4a :    //if input is not valid, insert idle
                 (received_esc) ? in_data ^ 8'h20 : //escaped once, send data XOR'd
                 (idle_char | escape_char) ? 8'h4d : //input needs escaping, send escape_char
                 in_data; //send data
   end
endmodule
`ifdef QUESTA_INTEL_OEM
`pragma questa_oem_00 "KTKus7J7BdG4n4zmYmBFmCAj2eP29uL5pv6mCQahdrIDEPAE9jIpJ1EPpEUEbfImxivai0q4HT3t1hONhKVBGLRxdxFZqlRdYuif9ONaeK4U2EkQkn2pfjB5g6ObowYgRRnbfucDqp4blD2W3IkdhRJc+GkGmCAgsz3nUo2+bGBVy5uybOv2e7xplyoYUQ5dIeBDwST7DTPP0Xl4ojpknClZCEdRl/epU2WbbLjpsrrMZ9/riShmkE59lCKtRaeRMgYBejWaidKp6Tj4TH1F8B4mpheVNf42eolSzFzDoMeWkXlOXKWv+goyI4SB4B1YEJTZYqo1Y8lqTEzRCsraPhgqGA0JFOsu63JogjxCFFAlefFhNKD1+g2D8n1pzm8keLiHh0t6GBaHScQKOAjysugUfxy2Q4Bjyno8yB1GzUOTDH6hi8y7Ew/mXBmLGZmb3E3zV3eO76jPAl3HzYGJthAwZ2dBs6e5JE23xezsfyVc1xy7y/Z2LoLfsmHKQNCBp1x6cQ5Pp7eWoMlA1M/smg+7pESml67+YZW8yVEl8Fi4Jb4RKnRbJ3mjVW2o9ndD3kY10ToUmaHKCW63U9ynzsKXgOwVQaW9IRanqLjr/yXvJdEtcjgLFNC2cYjw/E+wqubnp6afeze/8VjUTBd0JdQEqolO4bmTZRlRxl2vGg6/4lM4ob1qCGpb7y9NMiprXBbpfWE8tFvNWNouUrJJ10tZEIbCW2PFqpwMVsQdEHBY1LtXBgJBE8XvwR22ThMylgugFW7KhWAHqIH+AiDhzJqTIgPx0BV9q5aT299AFg6expqc341K3WTlSV3QsomwOKZHlkHT8Pem7i31JO1FY7Uwb9GYs2Oe1bCW3ilcW80XrlNCBcyxK51g8p+nt9WZm4dQHTGVBpjvzTVeXy9ASeHpKlJNrt5S99Keh7/88EL4hepC9YgIAID+dLmIoyBAoUlBfHEBaK4/7pwZ1xGO/r/xATi+bIOhQcbe9QEE4hBnJ6mpXEyacpvVYaG00LoD"
`endif