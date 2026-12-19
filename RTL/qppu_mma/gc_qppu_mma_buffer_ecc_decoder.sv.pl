use strict vars;
use v_gen;
use global_settings;
use flops;
use structs;
use qppu_mma_ctrl_settings;

print Standard_Header();

my $module_name="gc_qppu_mma_buffer_ecc_decoder";

print "
module ${module_name}(/*AUTOARG*/);
`ifdef ASSERT_ON
`include \"std_ovl_defines.h\"
`endif

input ECCEN;
output E1;
output E2;

output [",$mma_buffer_data_width-1,":0] data_without_ecc;

input clk;
input reset_;
input rEn0_pre_;

`ifdef VIVANTE_ECC_ENABLE
input [",$mma_buffer_data_with_ecc_width-1,":0] data_with_ecc;
`else
input [",$mma_buffer_data_width-1,":0] data_with_ecc;
assign E1 = 1'b0;
assign E2 = 1'b0;
`endif
";

print"
// function:
// data_with_ecc -> data_without_ecc
";

foreach my $thread_id (0..$mma_buffer_wen_width-1) {
    print"
wire E1_${thread_id};
wire E2_${thread_id};
`ifdef VIVANTE_ECC_ENABLE
wire [",$mma_buffer_single_data_with_ecc_width-1,":0] rData0_ram_${thread_id};
`else
wire [",$mma_buffer_single_wen_data_width-1,":0] rData0_ram_${thread_id};
`endif
wire [",$mma_buffer_single_wen_data_width-1,":0] rData0_${thread_id};

gc_ram_ecc_${mma_buffer_single_wen_data_width}_out ecc_decoder_${thread_id}(
    .E1(E1_${thread_id}),
    .E2(E2_${thread_id}),
    .rData0(rData0_${thread_id}),
    .rData0_ram(rData0_ram_${thread_id}),
    /*AUTOINST*/
);
";
}

print"
`ifdef VIVANTE_ECC_ENABLE
assign E1 = ".join(" || ", map("E1_$_", 0..($mma_buffer_wen_width-1))).";
assign E2 = ".join(" || ", map("E2_$_", 0..($mma_buffer_wen_width-1))).";
`endif

assign {".join(", ", map("rData0_ram_$_", reverse(0..($mma_buffer_wen_width-1))))."} = data_with_ecc;

assign data_without_ecc = {".join(", ", map("rData0_$_", reverse(0..($mma_buffer_wen_width-1))))."};
";

print "
endmodule
";

print Standard_Footer();

