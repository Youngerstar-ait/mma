use strict vars;
use v_gen;
use flops;
use chip_top_config;
use chip_config;

print Standard_Header();

my $module_name="gc_qppu_mma_mb_rd_arb";

print "
module ${module_name} (/*AUTOARG*/);
";

print"
input clk;
input reset_;

input inst_umma_d_valid;

input inst_umma_a_valid;
input [2-1:0] inst_umma_a_age;

input inst_umma_meta_valid;
input [2-1:0] inst_umma_meta_age;

input inst_umma_sfa_valid;
input [2-1:0] inst_umma_sfa_age;

input inst_umma_sfb_valid;
input [2-1:0] inst_umma_sfb_age;


input inst_ldmb_valid;

input inst_mbshift_valid;

output inst_arb_valid;
output [3-1:0] inst_arb_client; // d-a-meta-sfa-sfb-mbsft-ldmb = 0-1-2-3-4-5-6
";


print"
wire inst_umma_valid = inst_umma_a_valid | inst_umma_meta_valid | inst_umma_sfa_valid | inst_umma_sfb_valid;

reg [3-1:0] inst_umma_arb_client;
always @(*) begin
    reg [2-1:0] inst_umma_min_age;
    reg [3-1:0] inst_umma_client_tmp;
    inst_umma_min_age = 2'b11;
    inst_umma_client_tmp = 3'd0;
    if ((inst_umma_a_age <= inst_umma_min_age) & inst_umma_a_valid) begin
        inst_umma_min_age = inst_umma_a_age;
        inst_umma_client_tmp = 3'd1;
    end
    if ((inst_umma_meta_age <= inst_umma_min_age) & inst_umma_meta_valid) begin
        inst_umma_min_age = inst_umma_meta_age;
        inst_umma_client_tmp = 3'd2;
    end
    if ((inst_umma_sfa_age <= inst_umma_min_age) & inst_umma_sfa_valid) begin
        inst_umma_min_age = inst_umma_sfa_age;
        inst_umma_client_tmp = 3'd3;
    end
    if ((inst_umma_sfb_age <= inst_umma_min_age) & inst_umma_sfb_valid) begin
        inst_umma_min_age = inst_umma_sfb_age;
        inst_umma_client_tmp = 3'd4;
    end
    inst_umma_arb_client = inst_umma_client_tmp;
end

wire inst_umma_grant;
wire inst_ldmb_grant;
AQ_arbiter #(2) inst_arb(
    .clk(clk),
    .reset_(reset_),
    .request({inst_umma_valid,inst_ldmb_valid}),
    .grant({inst_umma_grant,inst_ldmb_grant})
);

wire [3-1:0] inst_arb_client = inst_umma_d_valid ? 3'd0 :
                               inst_mbshift_valid ? 3'd5 :
                               inst_umma_grant ? inst_umma_arb_client : 3'd6;
wire inst_arb_valid = inst_umma_d_valid | inst_mbshift_valid | inst_umma_valid | inst_ldmb_valid;
";


print"
endmodule
";

print Standard_Footer();

