use strict vars;
use v_gen;
use flops;
use chip_top_config;
use chip_config;
use qppu_mma_ctrl_settings;

print Standard_Header();

my $module_name="gc_qppu_mma_buffer";

print "
module ${module_name} (/*AUTOARG*/);
";
print"
input clk;
input reset_;
input [16-1:0] GC_CONTROL;
input [32-1:0] mcReg_registerTimingControl;
input ECCEN;
input testMode;
input mmactrl_clk_gating_disabled;
";
foreach my $c (0..3){
   my $e = $c + 4;
      print"
input  column_${c}_rd_en;
input  [$mma_buffer_addr_width-1:0] column_${c}_rd_addr;
input  [$mb_bank_bypass_pkt_width-1:0] column_${c}_rd_pkt;
input  column_${c}_wr_en;
input  [$mma_buffer_addr_width-1:0] column_${c}_wr_addr;
input  [$mma_buffer_data_width-1:0] column_${c}_wr_data;
input  [$mma_buffer_wen_width-1:0] column_${c}_wr_mask;

output column_${c}_rd_back_valid;
output [$mb_bank_bypass_pkt_width-1:0] column_${c}_rd_back_pkt;
output [$mma_buffer_addr_width-1:0] column_${c}_rd_back_addr;
output [$mma_buffer_data_width-1:0] column_${c}_rd_back_data; 
output E1_${e};
output E2_${e};
output wire ram_init_idle_${e};
";
}
print"
//////////////////////////////////////////////////////////////////////////////////////////
//  clk gating
//////////////////////////////////////////////////////////////////////////////////////////

wire wake_up_mb = column_0_rd_en | column_1_rd_en | column_2_rd_en | column_3_rd_en |
                  column_0_wr_en | column_1_wr_en | column_2_wr_en | column_3_wr_en ;
wire clk_mb;
wire mb_clk_gating_disabled = mmactrl_clk_gating_disabled; 
wire mb_ram_init_idle;

GC_MODULE_CLOCK_GATER_SIMPLE_FASTWAKEUP u_mb_clk_gater(
    // Outputs
    .clkModule(clk_mb),
    // Inputs
    .clk(clk),
    .reset_(reset_),
    .pmReg_DisableModuleClockGatingThisModule(mb_clk_gating_disabled),
    .testMode(testMode),
    .idle(mb_ram_init_idle),
    .WakeUp(wake_up_mb)
);
";
foreach my $c (0..3){
   my $e = $c + 4;
print"
`ifdef VIVANTE_ECC_ENABLE
wire [$mma_buffer_data_with_ecc_width-1:0] column_${c}_rd_data;
`else
wire [$mma_buffer_data_width-1:0] column_${c}_rd_data;
`endif

gc_${mma_buffer_depth}x${mma_buffer_data_width}_WEN${mma_buffer_wen_width}_ecc_in_ram_wrapper column_${c}(
                           .ram_init_idle(ram_init_idle_${e}),
                           .rData0 (column_${c}_rd_data),
                           .rAddr0 (column_${c}_rd_addr), //always read with both ramL and ramH of same ram line
                           .rEn0_  (~column_${c}_rd_en),
                           .rclk0  (clk),
                           .wAddr0 (column_${c}_wr_addr),
                           .wData0 (column_${c}_wr_data),
                           .wEn0_  (~column_${c}_wr_en),
                           .wEn0   (column_${c}_wr_mask),
                           .wclk0  (clk_mb),
                           .ECCEN  (ECCEN),
                           /*AUTOINST*/);
";
print Dr_Reg("column_${c}_rd_out_valid_register",[["column_${c}_rd_out_valid","column_${c}_rd_en",1,"1'd0"],],"clk_mb","reset_");
print Den_Reg("column_${c}_rd_out_pkt_register",[["column_${c}_rd_out_pkt","column_${c}_rd_pkt",$mb_bank_bypass_pkt_width],
                                                 ["column_${c}_rd_out_addr","column_${c}_rd_addr",$mma_buffer_addr_width],
                                                 ],"clk_mb","column_${c}_rd_en");
print Dr_Reg("column_${c}_rd_out_valid_flop_out",[["column_${c}_rd_back_valid","column_${c}_rd_out_valid",1,"1'd0"],],"clk_mb","reset_");
print Den_Reg("column_${c}_rd_out_info_flop_out",[["column_${c}_rd_back_pkt","column_${c}_rd_out_pkt",$mb_bank_bypass_pkt_width],
                                                  ["column_${c}_rd_back_addr","column_${c}_rd_out_addr",$mma_buffer_addr_width],
                                                 ],"clk_mb","column_${c}_rd_out_valid");
print"
`ifdef VIVANTE_ECC_ENABLE
";
print Den_Reg("column_${c}_rd_out_data_flop_out",[["column_${c}_rd_data_out","column_${c}_rd_data",$mma_buffer_data_with_ecc_width],
                                                 ],"clk_mb","column_${c}_rd_out_valid");
print"
`else
";
print Den_Reg("column_${c}_rd_out_data_flop_out",[["column_${c}_rd_data_out","column_${c}_rd_data",$mma_buffer_data_width],
                                                 ],"clk_mb","column_${c}_rd_out_valid");
print"
`endif
";
print"
wire E1_${e}_pre;
wire E2_${e}_pre;
gc_qppu_mma_buffer_ecc_decoder column_${c}_ecc_decoder(
                            .ECCEN(ECCEN),
                            .E1(E1_${e}_pre),
                            .E2(E2_${e}_pre),
                            .clk(clk_mb),
                            .reset_(reset_),
                            .rEn0_pre_(~column_${c}_rd_back_valid),
                            .data_with_ecc(column_${c}_rd_data_out),
                            .data_without_ecc(column_${c}_rd_back_data)
                            );
";
print Dr_Reg("column_${c}_error_bits_register",[["E1_${e}","E1_${e}_pre",1,"1'd0"],
                                                ["E2_${e}","E2_${e}_pre",1,"1'd0"],],"clk_mb","reset_");
   }

print"
assign mb_ram_init_idle = ram_init_idle_4 & ram_init_idle_5 & ram_init_idle_6 & ram_init_idle_7 &
                        (~(column_0_rd_out_valid | column_1_rd_out_valid | column_2_rd_out_valid | column_3_rd_out_valid)) & 
                        (~(column_0_rd_back_valid | column_1_rd_back_valid | column_2_rd_back_valid | column_3_rd_back_valid));
";
print"
endmodule
";

print Standard_Footer();

