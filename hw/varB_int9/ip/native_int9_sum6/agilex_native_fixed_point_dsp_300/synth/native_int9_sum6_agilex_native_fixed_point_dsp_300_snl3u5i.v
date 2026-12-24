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


// (C) 2001-2022 Intel Corporation. All rights reserved.
// Your use of Intel Corporation's design tools, logic functions and other 
// software and tools, and its AMPP partner logic functions, and any output 
// files from any of the foregoing (including device programming or simulation 
// files), and any associated documentation or information are expressly subject 
// to the terms and conditions of the Intel Program License Subscription 
// Agreement, Intel FPGA IP License Agreement, or other applicable 
// license agreement, including, without limitation, that your use is for the 
// sole purpose of programming logic devices manufactured by Intel and sold by 
// Intel or its authorized distributors.  Please refer to the applicable 
// agreement for further details.


// synopsys translate_off
`timescale 1 ps / 1 ps
// synopsys translate_on
module  native_int9_sum6_agilex_native_fixed_point_dsp_300_snl3u5i  (
            ax,
            ay,
            bx,
            by,
            clk,
            clr0,
            clr1,
            cx,
            cy,
            dx,
            dy,
            ena,
            ex,
            ey,
            fx,
            fy,
            resulta);

            input [8:0] ax;
            input [8:0] ay;
            input [8:0] bx;
            input [8:0] by;
            input  clk;
            input  clr0;
            input  clr1;
            input [8:0] cx;
            input [8:0] cy;
            input [8:0] dx;
            input [8:0] dy;
            input [2:0] ena;
            input [8:0] ex;
            input [8:0] ey;
            input [8:0] fx;
            input [8:0] fy;
            output [63:0] resulta;

            wire [63:0] sub_wire0;



            wire [63:0] resulta = sub_wire0[63:0];    

            tennm_mac        tennm_mac_component (
                                        .ax (ax),
                                        .ay (ay),
                                        .bx (bx),
                                        .by (by),
                                        .clk (clk),
                                        .clr ({clr1,clr0}),
                                        .cx (cx),
                                        .cy (cy),
                                        .dx (dx),
                                        .dy (dy),
                                        .ena (ena),
                                        .ex (ex),
                                        .ey (ey),
                                        .fx (fx),
                                        .fy (fy),
                                        .resulta (sub_wire0));
            defparam
                    tennm_mac_component.operation_mode = "m9x9_sumof6",
                    tennm_mac_component.signed_max = "true",
                    tennm_mac_component.signed_may = "true",
                    tennm_mac_component.signed_mbx = "true",
                    tennm_mac_component.signed_mby = "true",
                    tennm_mac_component.signed_mcx = "true",
                    tennm_mac_component.signed_mcy = "true",
                    tennm_mac_component.signed_mdx = "true",
                    tennm_mac_component.signed_mdy = "true",
                    tennm_mac_component.signed_mex = "true",
                    tennm_mac_component.signed_mey = "true",
                    tennm_mac_component.signed_mfx = "true",
                    tennm_mac_component.signed_mfy = "true",
                    tennm_mac_component.sub_clken = "no_reg",
                    tennm_mac_component.ay_use_scan_in = "false",
                    tennm_mac_component.by_use_scan_in = "false",
                    tennm_mac_component.delay_scan_out_ay = "false",
                    tennm_mac_component.delay_scan_out_by = "false",
                    tennm_mac_component.ax_width = 9,
                    tennm_mac_component.ax_clken = "0",
                    tennm_mac_component.bx_width = 9,
                    tennm_mac_component.bx_clken = "0",
                    tennm_mac_component.cx_width = 9,
                    tennm_mac_component.cx_clken = "0",
                    tennm_mac_component.dx_width = 9,
                    tennm_mac_component.dx_clken = "0",
                    tennm_mac_component.ex_width = 9,
                    tennm_mac_component.ex_clken = "0",
                    tennm_mac_component.fx_width = 9,
                    tennm_mac_component.fx_clken = "0",
                    tennm_mac_component.ay_scan_in_width = 9,
                    tennm_mac_component.ay_scan_in_clken = "0",
                    tennm_mac_component.by_width = 9,
                    tennm_mac_component.by_clken = "0",
                    tennm_mac_component.cy_width = 9,
                    tennm_mac_component.cy_clken = "0",
                    tennm_mac_component.dy_width = 9,
                    tennm_mac_component.dy_clken = "0",
                    tennm_mac_component.ey_width = 9,
                    tennm_mac_component.ey_clken = "0",
                    tennm_mac_component.fy_width = 9,
                    tennm_mac_component.fy_clken = "0",
                    tennm_mac_component.result_a_width = 64,
                    tennm_mac_component.output_clken = "0",
                    tennm_mac_component.input_systolic_clken = "no_reg",
                    tennm_mac_component.sub_systolic_reg = "no_reg",
                    tennm_mac_component.negate_systolic_reg = "no_reg",
                    tennm_mac_component.operand_source_may = "input",
                    tennm_mac_component.operand_source_mby = "input",
                    tennm_mac_component.preadder_subtract_a = "false",
                    tennm_mac_component.preadder_subtract_b = "false",
                    tennm_mac_component.az_clken = "no_reg",
                    tennm_mac_component.bz_clken = "no_reg",
                    tennm_mac_component.operand_source_max = "input",
                    tennm_mac_component.operand_source_mbx = "input",
                    tennm_mac_component.coef_sel_a_clken = "no_reg",
                    tennm_mac_component.coef_sel_b_clken = "no_reg",
                    tennm_mac_component.coef_a_0 = 0,
                    tennm_mac_component.coef_a_1 = 0,
                    tennm_mac_component.coef_a_2 = 0,
                    tennm_mac_component.coef_a_3 = 0,
                    tennm_mac_component.coef_a_4 = 0,
                    tennm_mac_component.coef_a_5 = 0,
                    tennm_mac_component.coef_a_6 = 0,
                    tennm_mac_component.coef_a_7 = 0,
                    tennm_mac_component.coef_b_0 = 0,
                    tennm_mac_component.coef_b_1 = 0,
                    tennm_mac_component.coef_b_2 = 0,
                    tennm_mac_component.coef_b_3 = 0,
                    tennm_mac_component.coef_b_4 = 0,
                    tennm_mac_component.coef_b_5 = 0,
                    tennm_mac_component.coef_b_6 = 0,
                    tennm_mac_component.coef_b_7 = 0,
                    tennm_mac_component.accumulate_clken = "no_reg",
                    tennm_mac_component.load_const_clken = "no_reg",
                    tennm_mac_component.negate_clken = "no_reg",
                    tennm_mac_component.enable_double_accum = "false",
                    tennm_mac_component.load_const_value = 0,
                    tennm_mac_component.use_chainadder = "false",
                    tennm_mac_component.input_pipeline_clken = "0",
                    tennm_mac_component.second_pipeline_clken = "0",
                    tennm_mac_component.accum_pipeline_clken = "no_reg",
                    tennm_mac_component.accum_2nd_pipeline_clken = "no_reg",
                    tennm_mac_component.load_const_pipeline_clken = "no_reg",
                    tennm_mac_component.load_const_2nd_pipeline_clken = "no_reg",
                    tennm_mac_component.clear_type = "aclr";


endmodule


