#!/usr/bin/perl
# ============================================================
# gen_umma_tdef.pl Generate umma_ctrl.tdef for PPU MMA ctrl tests
#
# Based on: latest UMMA testplan workbook and constraint skill
#           UMMA_Checker_Development_Handoff.docx
#           gen_tdef.pl (existing CBCTRL tdef generator)
#           gen_psc_plusargs.pl (plusargs field definitions)
#
# Output: umma_ctrl.tdef (to stdout)
#
# Usage: perl gen_umma_tdef.pl > umma_ctrl.tdef
# ============================================================
use strict;
use warnings;

# ============================================================
# Encoding tables
# ============================================================

# kind: UMMA data-type family
my %kind_val = (
    'f16'      => 0,
    'tf32'     => 1,
    'i8'       => 2,
    'f8f6f4'   => 3,
    'mxf8f6f4' => 4,
    'mxf4'     => 5,
);

# M dimension -> m_size encoding (M/32)
my %m_size_val = ( 32 => 1, 64 => 2, 128 => 4, 256 => 8 );

# Raw MX M-size encoding (kind 4/5): M128->1, M256->2
my %mx_m_size_val = ( 128 => 1, 256 => 2 );

# N dimension -> n_size encoding (N/8)
my %n_size_val = map { ($_ * 8) => $_ } 1..32;

# d_mode -> underlying geometry/mode settings.
# dtype is orthogonal and may override the representative f16 kind.
# D-mode decoding depends on M, wg_cnt, WS and SP; it must not be inferred
# from dtype alone.
my %dmode_map = (
    'S1x4F'  => { kind => 0, m_size => 1, wg_cnt => 0, ws => 1, sp => 0 }, # M=32,  1WG, WS
    'S2x2F'  => { kind => 0, m_size => 2, wg_cnt => 0, ws => 1, sp => 0 }, # M=64,  1WG, WS
    'S4x1H'  => { kind => 0, m_size => 2, wg_cnt => 0, ws => 0, sp => 1 }, # M=64,  1WG, SP
    'S4x1F'  => { kind => 0, m_size => 4, wg_cnt => 0, ws => 0, sp => 0 }, # M=128, 1WG
    'D2x2F'  => { kind => 0, m_size => 4, wg_cnt => 1, ws => 0, sp => 0 }, # M=128, 2WG
    'D4x1H'  => { kind => 0, m_size => 4, wg_cnt => 1, ws => 0, sp => 1 }, # M=128, 2WG, SP
    'D4x1F'  => { kind => 0, m_size => 8, wg_cnt => 1, ws => 0, sp => 0 }, # M=256, 2WG
);

# Opcode enum names
my %opcode_val = (
    'G_UMMA'   => 'OPCODE_G_UMMA',
    'G_LDLSTMB' => 'OPCODE_G_LDLSTMB',
    'G_MBSHIFT' => 'OPCODE_G_MBSHIFT',
    'G_TEMBAR'  => 'OPCODE_G_TEMBAR',
);

# LDLSTMB shape encoding
my %shape_val = (
    '128x256b' => 0,
    '4x256b'   => 1,
    '128x128b' => 2,
    '64x128b'  => 3,
    '32x128b'  => 4,
);

# Multicast encoding
my %multicast_val = (
    'none'      => 0,
    '2x2_02_13' => 1,
    '2x2_01_23' => 2,
    '1x4'       => 3,
);

# Reverse lookups
my %shape_name_by_id    = map { $shape_val{$_}    => $_ } keys %shape_val;
my %multicast_name_by_id = map { $multicast_val{$_} => $_ } keys %multicast_val;

# src_req_stall_resource encoding
my %stall_res_val = (
    'none'    => 0,
    'A'       => 1,
    'B'       => 2,
    'Meta'    => 3,
    'SFA'     => 4,
    'SFB'     => 5,
    'LDLSTMB' => 6,
    'RemoteB' => 7,
);

# ============================================================
# Helpers
# ============================================================

my @section_list;
my %test_cnter;

# Directed and Performance retain the 65-request minimum. Random uses
# exactly 128 requests. Smoke, Sanity and perf-report calibration are unchanged.
my $MIN_REQ_NUM = 65;
my $RANDOM_REQ_NUM = 128;

# Address-aware tiling for dependency scenarios. One common displacement is
# applied to every explicitly configured address in a template repetition.
# This preserves the authored equality/overlap/offset and lane relationships;
# -1 and omitted fields remain solver-controlled. LS descriptor base bits are
# not an MB address: retain descriptor stride/swizzle bits and check their bounds.
sub dependency_stream_name {
    my ($name) = @_;
    return $name =~ /^mma_ctrl_directed_dep_/
        || $name =~ /^mma_ctrl_corner_mbshift_dep_eviction_test$/
        || $name =~ /^mma_ctrl_random_(?:sub_dep_|feat_instr_issue_ctrl_full_dependency_hit)/;
}

sub dependency_address_shift {
    my ($key, $raw, $delta, $n) = @_;
    return $raw if $raw eq '-1';
    die "Non-numeric dependency address $key=$raw" unless $raw =~ /^\d+$/;
    if ($key =~ /^(?:a_ls_desc|b_ls_desc|ls_desc)$/) {
        my $base = $raw & 0x3fff;
        my $new_base = $base + $delta;
        # start/LBO/SBO are full 14-bit fields; only the start field is
        # shifted and it must stay inside 0..0x3FFF.
        return undef if $new_base < 0 || $new_base > 0x3fff;
        return ($raw & ~0x3fff) | $new_base;
    }
    my $col = ($raw & 0xffff) + $delta;
    return undef if $col < 0 || $col >= 512;
    if ($key eq 'd_mb_addr') {
        die "Fixed D address needs fixed legal n_size" unless defined($n) && $n =~ /^\d+$/ && $n > 0;
        return undef if $col + 8*$n > 512;
    }
    return ($raw & ~0xffff) | $col;
}

sub vary_dependency_template_addresses {
    my ($name, $fields_ref, $requests_ref, $count, $target) = @_;
    my %n;
    for my $i (0 .. $count - 1) {
        for my $field (@{$requests_ref->[$i]}) {
            $n{$i} = $field->[1] if $field->[0] eq 'n_size';
        }
    }
    my @candidate = (0);
    for my $step (1 .. 64) { push @candidate, 8*$step, -8*$step; }
    my @valid;
    CANDIDATE: for my $delta (@candidate) {
        my $fixed = 0;
        for my $i (0 .. $count - 1) {
            for my $f (@{$requests_ref->[$i]}) {
                my ($key, $value) = @$f;
                next unless $key =~ /^(?:d_mb_addr|meta_mb_addr|sfa_mb_addr|sfb_mb_addr|mb_addr|a_ls_desc|b_ls_desc|ls_desc)$/;
                next if $value eq '-1';
                $fixed++;
                next CANDIDATE unless defined dependency_address_shift($key, $value, $delta, $n{$i});
            }
        }
        die "No fixed address to vary in $name" unless $fixed;
        push @valid, $delta;
    }
    my $rounds = int($target / $count);
    die "Not enough legal distinct address shifts for $name ($rounds rounds)" if @valid < $rounds;
    # Spread consecutive rounds across the available range to reduce, not
    # promise to eliminate, accidental inter-round address overlap.
    die "Original addresses are illegal for $name" unless $valid[0] == 0;
    my @remaining = sort { $a <=> $b } grep { $_ != 0 } @valid;
    my @spread = (0);
    while (@remaining && @spread < $rounds) {
        my $last = $spread[-1];
        push @spread, abs($remaining[0] - $last) >= abs($remaining[-1] - $last)
                    ? shift(@remaining) : pop(@remaining);
    }
    @valid = @spread;
    for my $line (@$fields_ref) {
        next unless $line =~ /^req(\d+)_(d_mb_addr|meta_mb_addr|sfa_mb_addr|sfb_mb_addr|mb_addr|a_ls_desc|b_ls_desc|ls_desc)\s*=\s*(\S+)\s*$/;
        my ($idx, $key, $value) = ($1, $2, $3);
        next if $value eq '-1';
        my $delta = $valid[int($idx / $count)];
        my $new = dependency_address_shift($key, $value, $delta, $n{$idx % $count});
        die "Invalid shifted $key in $name req$idx" unless defined $new;
        $line = "req${idx}_${key}=$new";
    }
}

# This directed matrix is already 128 requests: its individual 2-instruction
# MBSHIFT/LDLSTMB pairs, rather than the whole 128-request matrix, are the
# repeated units. Rotate 64 distinct eight-column bases while keeping -1 free.
# MBSHIFT mb_addr is packed {laneID[15:0], columnID[15:0]}. These split a
# rendered value back into its two halves so helpers can rewrite one without
# disturbing the other.
sub mbshift_lane_of {
    my ($raw) = @_;
    return 0 if !defined($raw) || $raw eq '-1';
    return int($raw) >> 16;
}

sub mbshift_column_of {
    my ($raw) = @_;
    return '-1' if !defined($raw) || $raw eq '-1';
    return int($raw) & 0xffff;
}

sub vary_dependency_128_pair_addresses {
    my ($name, $fields_ref, $requests_ref, $count) = @_;
    return unless $name =~ /^mma_ctrl_directed_dep_mbshift_ldlstmb_(?:1wg|2wg)_(?:4x256b|128x128b)_(?:pending|partial|complete)_test$/;
    die "Unexpected pair matrix size in $name" unless $count == 128;
    # Each MBSHIFT/LDLSTMB pair is a repeated unit. The MBSHIFT laneID carries
    # the source partition (0/32/64/96, one per QPPU) and is preserved; only the
    # column is rotated below. So the pair template check compares the column
    # field, not the whole mb_addr.
    for my $i (0 .. 63) {
        my ($a, $b) = map { { map { $_->[0] => $_->[1] } @{$requests_ref->[$_]} } } (2*$i, 2*$i+1);
        die "Unexpected pair template in $name" unless $a->{opcode} eq 'OPCODE_G_MBSHIFT' &&
            $b->{opcode} eq 'OPCODE_G_LDLSTMB' &&
            mbshift_column_of($a->{mb_addr}) eq '256' &&
            ($b->{mb_addr} eq '256' || $b->{mb_addr} eq '-1');
    }
    for my $line (@$fields_ref) {
        next unless $line =~ /^req(\d+)_mb_addr\s*=\s*(\S+)\s*$/;
        my ($idx, $value) = ($1, $2);
        next if $value eq '-1';
        # Only rotate the MBSHIFT entries, which sit at even indices; the
        # LDLSTMB entries keep their own address.
        next unless $idx % 2 == 0;
        my $lane = mbshift_lane_of($value);
        my $col = (256 + 8 * int($idx / 2)) % 512;
        $line = "req${idx}_mb_addr=" . (($lane << 16) | $col);
    }
}

sub extend_feature_stream {
    my ($name, $fields_ref, $exact_req_num, $is_clone, $validate_only) = @_;
    my (@requests, %seen, $count_idx, $count);
    for my $i (0 .. $#$fields_ref) {
        my $line = $fields_ref->[$i];
        if ($line =~ /^req_num\s*=\s*(\d+)\s*$/) {
            die "Duplicate req_num in $name" if defined $count_idx;
            ($count_idx, $count) = ($i, $1);
        } elsif ($line =~ /^req(\d+)_(\w+)\s*=\s*(.*?)\s*$/) {
            my ($idx, $key, $value) = ($1, $2, $3);
            die "Duplicate req${idx}_$key in $name" if $seen{$idx}{$key}++;
            push @{$requests[$idx]}, [$key, $value];
        }
    }
    die "Missing or empty req_num in $name" unless $count;
    die "Request index outside req_num in $name" if @requests > $count;
    # A test may describe every request through the default_* fields instead
    # of repeating reqN_* lines: the bench falls back to default_<field> for
    # any per-request plusarg that is absent (psc_plusargs
    # get_instruction_*_stream / get_randomizable_instruction_*_stream).
    # A concrete default_opcode therefore satisfies the opcode requirement;
    # the random sentinel (-1) does not, because it leaves the opcode to the
    # solver and would silently replace the authored instruction mix.
    my ($default_opcode) = map { /^default_opcode\s*=\s*(\S+)\s*$/ ? $1 : () } @$fields_ref;
    my $default_opcode_pins = defined($default_opcode) && $default_opcode ne '-1';
    for my $i (0 .. $count - 1) {
        die "Missing req${i}_opcode in $name and no concrete default_opcode"
            unless $seen{$i}{opcode} || $default_opcode_pins;
    }
    # Handwritten corner tests ARE their instruction sequence: the authored
    # request list is the checkpoint, so it is validated above but never
    # tiled up to the directed minimum. Extending would repeat the sequence
    # and destroy the corner being exercised.
    return if $validate_only;
    vary_dependency_128_pair_addresses($name, $fields_ref, \@requests, $count)
        if !$is_clone && dependency_stream_name($name) && $count >= $MIN_REQ_NUM;
    if (defined $exact_req_num) {
        die "$name: a $count-request template cannot tile $exact_req_num requests"
            if $exact_req_num % $count;
        return if $count == $exact_req_num;
    } else {
        return if $count >= $MIN_REQ_NUM;
    }
    die "Add a complete, bench-verified pool lifecycle before extending $name"
        if grep { /^(?:default|req\d+)_opcode\s*=\s*OPCODE_G_MB(?:ALLOC|DEALLOC)\b/ } @$fields_ref;

    my $target = $exact_req_num // (int(($MIN_REQ_NUM + $count - 1) / $count) * $count);
    $fields_ref->[$count_idx] = "req_num = $target";
    # Repeat the complete feature template, preserving its instruction order.
    for my $idx ($count .. $target - 1) {
        my $template = $requests[$idx % $count];
        for my $field (@$template) {
            my ($key, $value) = @$field;
            push @$fields_ref, "req${idx}_${key}=$value";
        }
    }
    vary_dependency_template_addresses($name, $fields_ref, \@requests, $count, $target)
        if !$is_clone && dependency_stream_name($name);
}


# Cross SP/ALOC/ACC on modes supporting both dense and sparse.
# Reserve the first 32 slots for N and the last 25 for the type sweep.
sub sweep_umma_controls {
    my ($name, $fields) = @_;
    return unless $name =~ /^mma_ctrl_directed_mode_dtype_(s4x1f|s2x2f|d4x1f)_(\w+)_test$/;
    my ($mode, $dt) = ($1, $2);
    my $kind = $kind_val{$dt};
    my $wg = $mode eq 'd4x1f' ? 1 : 0;
    my $ws = $mode eq 's2x2f' ? 1 : 0;
    die "Unsupported control sweep $name" if !defined($kind) || ($ws && $kind >= 4);
    my $m = $kind >= 4 ? ($wg ? 2 : 1) : ($wg ? 8 : $ws ? 2 : 4);
    my $bs = $kind >= 4 ? $kind - 3 : 0;
    my (%r, $count);
    for (@$fields) {
        $count = $1 if /^req_num\s*=\s*(\d+)/;
        $r{$1}{$2} = $3 if /^req(\d+)_(\w+)\s*=\s*(\S+)/;
    }
    die "Control and type sweeps overlap in $name" unless $count && $count >= 65;
    my %expected = (opcode => 'OPCODE_G_UMMA', kind => $kind, wg_cnt => $wg,
        ws => $ws, m_size => $m, bs => $bs, n_size => -1, sp => 0, aloc => 0, acc => 0);
    for my $i (32 .. 39) {
        for my $key (keys %expected) {
            die "Unexpected $name req$i $key" unless defined $r{$i}{$key}
                && $r{$i}{$key} eq $expected{$key};
        }
        # Keep N, sparse metadata and MB placement solver-controlled.
        for my $key (qw(sp_sel mb_addr d_mb_addr meta_mb_addr sfa_mb_addr sfb_mb_addr)) {
            die "Pinned $name req$i $key" if exists $r{$i}{$key} && $r{$i}{$key} ne '-1';
        }
    }
    my %bit = (sp => 2, aloc => 1, acc => 0);
    for (@$fields) {
        next unless /^req(3[2-9])_(sp|aloc|acc)\s*=/;
        my ($i, $key) = ($1, $2);
        my $value = (($i - 32) >> $bit{$key}) & 1;
        $_ = "req${i}_$key=$value";
    }
}

sub umma_type_tuples {
    my ($kind) = @_;
    die "Unknown UMMA kind" unless defined $kind && $kind =~ /^[0-5]$/;
    return ([2,2,1]) if $kind == 1;
    return ([1,1,1]) if $kind == 5;
    my @ab = $kind <= 2 ? (0, 1) : (0, 1, 3, 4, 5);
    my @d = $kind == 0 ? (0, 1) : $kind == 2 ? (2) : (1);
    my @cross;
    for my $a (@ab) {
        for my $b (@ab) {
            push @cross, map { [$a, $b, $_] } @d;
        }
    }
    return @cross;
}

# Reuse random-N slots after the control sweep. Each tuple visits both N
# limits at both M endpoints. Use the four corners for the four NEG pairs.
my %type_edge_overflow;
sub pack_umma_type_edges {
    my ($name, $fields) = @_;
    return unless $name =~ /^mma_ctrl_directed_mode_dtype_(s1x4f|s2x2f|s4x1h|s4x1f|d2x2f|d4x1f)_(\w+)_test$/;
    my ($mode, $dt) = (uc($1), $2);
    my $kind = $kind_val{$dt};
    $mode =~ s/X/x/;
    my @types = umma_type_tuples($kind);
    my $mx = $kind >= 4;
    my $min2 = $kind == 2 ? 4 : 2;
    # Each profile is [ws, sp, n_size (N/8), {a_neg,b_neg}].
    # In 1WG MX there is only one legal M, so repeat N with reversed ACC.
    my %profiles = (
        S4x1H => [[0,1,1,0], [0,1,32,1]],
        S4x1F => $mx
            ? [[0,0,1,0], [0,0,32,1], [0,0,1,3], [0,0,32,2]]
            : [[0,0,1,3], [0,0,32,2], [1,0,8,3], [1,0,32,2]],
        S1x4F => [[1,0,8,0], [1,0,32,1]],
        # Exercise the WS sub-buffer split and the sparse N ceiling.
        S2x2F => [[1,0,16,0], [1,1,8,1], [1,1,16,2]],
        D2x2F => [[0,0,$min2,0], [0,0,32,1]],
        D4x1F => [[0,0,$min2,3], [0,0,32,2]],
    );
    my ($pos) = grep { $fields->[$_] =~ /^req_num\s*=/ } 0 .. $#$fields;
    die "Missing count in $name" unless defined $pos && $fields->[$pos] =~ /^req_num\s*=\s*(\d+)$/;
    my $i = $1;
    my $controls = $mode =~ /^(S4x1F|S2x2F|D4x1F)$/;
    my @free;
    for (@$fields) {
        next unless /^req(\d+)_n_size\s*=\s*-1$/;
        next if $controls && $1 >= 32 && $1 <= 39;
        push @free, $1;
    }
    # Finish one full type sweep before moving to the next corner.
    my %replace;
    my @packed;
    for my $profile (@{$profiles{$mode}}) {
        for my $tuple (@types) {
            my ($a, $b, $d) = @$tuple;
            my ($ws, $sp, $n, $neg) = @$profile;
            die "Illegal WS profile in $name" if $ws && ($mx || ($sp && $n > 16));
            # Keep transpose off for minimum N. The solver derives
            # decompression and descriptor fields for the selected types.
            my $p = resolve_dmode($mode, {
                kind => $kind, a_type => $a, b_type => $b, d_type => $d,
                ws => $ws, sp => $sp, bs => $mx ? $kind - 3 : 0,
                n_size => $n, aloc => 0, acc => (($neg ^ $a ^ $b) & 1),
                a_neg => ($neg >> 1), b_neg => ($neg & 1),
                a_trans => 0, b_trans => 0, a_reuse => 0, b_reuse => 0,
                max_shift => 0, mask_en => 0,
            });
            if (@free) {
                my $slot = shift @free;
                $replace{$slot} = 1;
                push @packed, umma_fields($slot, $p);
            } elsif (@types == 25) {
                push @{$type_edge_overflow{$dt}}, $p;
            } else {
                push @packed, umma_fields($i++, $p);
            }
        }
    }
    $fields->[$pos] = "req_num = $i";
    @$fields = grep { !(/^req(\d+)_/ && $replace{$1}) } @$fields;
    push @$fields, @packed;
}

# Use the random-N tail of one dense mode per (WG, WS) for the type
# cross. Keep the original fixed-N sweep and all specialized tests intact.
sub sweep_umma_type_cross {
    my ($name, $fields) = @_;
    return unless $name =~ /^mma_ctrl_directed_mode_dtype_(s4x1f|s2x2f|d2x2f)_(f16|i8|f8f6f4|mxf8f6f4)_test$/;
    my ($mode, $dt) = ($1, $2);
    my $kind = $kind_val{$dt};
    my @cross = umma_type_tuples($kind);
    my (%r, $count);
    for (@$fields) {
        $count = $1 if /^req_num\s*=\s*(\d+)/;
        $r{$1}{$2} = $3 if /^req(\d+)_(\w+)\s*=\s*(\S+)/;
    }
    die "Insufficient type sweep slots in $name" unless $count && $count >= @cross;
    my $start = $count - @cross;
    for my $i ($start .. $count - 1) {
        my $p = $r{$i};
        die "Unexpected type sweep template in $name req$i"
            unless $p->{opcode} eq 'OPCODE_G_UMMA' && $p->{kind} == $kind
                && $p->{wg_cnt} == ($mode eq 'd2x2f' ? 1 : 0)
                && $p->{ws} == ($mode eq 's2x2f' ? 1 : 0)
                && !$p->{sp} && !$p->{aloc} && $p->{n_size} == -1
                && $p->{bs} == ($kind == 4 ? 1 : 0);
        # Let c_umma_b_decompress, c_max_shift and transpose constraints
        # solve the dependent fields with the new A/B types.
        for my $key (qw(decompress max_shift a_trans b_trans)) {
            die "Pinned $key in $name req$i" if exists $p->{$key} && $p->{$key} ne '-1';
        }
    }
    @$fields = grep { !(/^req(\d+)_[abd]_type\s*=/ && $1 >= $start) } @$fields;
    for my $i ($start .. $count - 1) {
        my ($a, $b, $d) = @{$cross[$i - $start]};
        push @$fields, "req${i}_a_type=$a", "req${i}_b_type=$b", "req${i}_d_type=$d";
    }
}

# Only independent, single-UMMA directed templates with no named N target.
# Dependency, N checkpoints and multi-instruction feature sequences retain N.
sub sweep_independent_direct_n {
    my ($name, $fields_ref) = @_;
    return unless $name =~ /^mma_ctrl_directed_(?:umma_(?:base|ws|sp|bs|ws_sp|sp_bs)_|dtype_|src_ctrl_|src_stall_|ws_fields_|uop_gate_|matrix_a_|sfb_release_|center_b_remote_|uop_dmode_|uop_d2x2f_2wg_test|mode_dtype_|ws_keep|isa_field_(?:sp_sel|aneg|mask|scale_ids)|kind_type_value_)/;
    my %r;
    for (@$fields_ref) { $r{$1} = $2 if /^req0_(\w+)\s*=\s*(\S+)/; }
    for my $k (qw(wg_cnt kind ws sp)) {
        die "Cannot derive N sweep for $name: req0_$k missing or random"
            unless defined($r{$k}) && $r{$k} =~ /^\d+$/;
    }
    my ($wg,$kind,$ws,$sp) = @r{qw(wg_cnt kind ws sp)};
    my @n;
    if ($ws) {
        @n = $sp ? (8,16) : (8,16,32);
    } elsif ($wg) {
        @n = $kind == 2 ? (4,8,12,16,20,24,28,32) : (2,4,6,8,10,12,14,16,18,20,22,24,26,28,30,32);
    } elsif ($kind == 2) {
        @n = (1,2,3,4,6,8,10,12,14,16,18,20,22,24,26,28,30,32);
    } else {
        @n = (1..32);
    }
    # Current bench also restricts transpose-B for kinds 2..5.
    # When b_trans is free, the solver selects a compatible value.
    if (defined($r{b_trans}) && $r{b_trans} == 1 && $kind >= 2) {
        @n = grep { $_ % ($wg ? 4 : 2) == 0 } @n;
    }
    # Use the emitted (already normalized) address, not the source literal.
    # Only retain values that fit when both N and D are explicitly set.
    if (defined($r{d_mb_addr}) && $r{d_mb_addr} ne '-1') {
        my $col = $r{d_mb_addr} & 0xffff;
        @n = grep { $col + 8 * $_ <= 512 } @n;
    }
    die "No legal N for $name" unless @n;
    my $count;
    for (@$fields_ref) { $count = $1 if /^req_num\s*=\s*(\d+)/; }
    die "Missing req_num in $name" unless $count;
    @$fields_ref = grep { !/^req\d+_n_size\s*=/ } @$fields_ref;
    for my $i (0 .. $count - 1) {
        my $value = $i < @n ? $n[$i] : -1;
        push @$fields_ref, "req${i}_n_size=$value";
    }
}

# Keep the geometry case's named N and d-mode. Table ISA-T019 defines
# SP=either for S1x4F, S2x2F, S4x1H, S4x1F and D4x1F; D2x2F
# requires SP=0 and D4x1H SP=1. MX uses a different raw M encoding.
sub vary_geometry_sp_bs {
    my ($name, $fields_ref) = @_;
    return unless $name =~ /^mma_ctrl_directed_geometry_(s1x4f|s2x2f|s4x1h|s4x1f|d2x2f|d4x1h|d4x1f)_n(\d+)_test$/;
    my ($dm, $n) = ($1, $2);
    my $count;
    for (@$fields_ref) { $count = $1 if /^req_num\s*=\s*(\d+)/; }
    die "Missing geometry req_num in $name" unless $count;
    my $mx_allowed = $dm eq 's4x1f' || $dm eq 'd2x2f' || $dm eq 'd4x1f';
    @$fields_ref = grep { !/^req\d+_(?:kind|m_size|sp|bs|a_type|b_type|d_type)\s*=/ } @$fields_ref;
    my %nonmx_m = (s1x4f=>1, s2x2f=>2, s4x1h=>2, s4x1f=>4, d2x2f=>4, d4x1h=>4, d4x1f=>8);
    for my $i (0 .. $count - 1) {
        my $profile = $mx_allowed ? $i % 4 : 0;
        my ($kind,$m,$bs,$at,$bt,$dt) = $profile == 0
            ? (0,$nonmx_m{$dm},0,0,0,0)
            : $profile == 1 ? (4,($dm eq 'd4x1f' ? 2 : 1),1,0,0,1)
            : $profile == 2 ? (5,($dm eq 'd4x1f' ? 2 : 1),2,1,1,1)
                            : (5,($dm eq 'd4x1f' ? 2 : 1),-1,1,1,1);
        my $sp = $dm eq 'd2x2f' ? 0
               : $dm eq 'd4x1h' ? 1
               : (($dm eq 's1x4f' || $dm eq 's2x2f') && $n == 256) ? 0
               : (0,1,-1)[$i % 3];
        # On non-MX and WS -1 remains solver-controlled but resolves to 0.
        $bs = -1 if !$mx_allowed && $i % 3 == 2;
        push @$fields_ref, "req${i}_kind=$kind", "req${i}_m_size=$m",
            "req${i}_sp=$sp", "req${i}_bs=$bs", "req${i}_a_type=$at",
            "req${i}_b_type=$bt", "req${i}_d_type=$dt";
    }
}

# Release selected pre-existing per-request decode overrides that are not
# part of the checkpoint. The direct base supplies random defaults; explicit
# test/req values retain their authored preceden mma_ctrl_directed_umma_sp_bs_2wg_d4x1f_teste and feature semantics.
sub randomize_unrelated_directed_fields {
    my ($name, $fields_ref) = @_;
    return unless grep { /^req\d+_opcode\s*=\s*OPCODE_G_UMMA\b/ } @$fields_ref;

    for my $field (qw(a_neg b_neg)) {
        next if grep { /^req\d+_\Q$field\E\s*=/ || /^default_\Q$field\E\s*=/ } @$fields_ref;
        push @$fields_ref, "default_$field = -1";
    }

    # Unrelated directed tests may randomize the mask descriptor. Keep any
    # authored descriptor or enabled mask intact, and keep columnShift / WS
    # shift checkpoints deterministic. In WS mode mask_data[61:56] also
    # carries columnShift; the current SV constraint limits it to max_shift.
    # Explicit mask_en settings remain as authored; otherwise the Direct
    # base leaves it random under the existing transaction constraints.
    my $mask_sensitive = $name =~ /(?:cmask|rmask|mask|max_?shift|column_?shift|shifted)/i;
    for my $line (@$fields_ref) {
        $mask_sensitive = 1 if $line =~ /^(?:req\d+|default)_mask_data\s*=/;
        $mask_sensitive = 1 if $line =~ /^(?:req\d+|default)_(?:mask_en|max_shift)\s*=\s*(\S+)/ && $1 ne '0';
    }
    push @$fields_ref, "default_mask_data = -1" unless $mask_sensitive;

    # Simple f16 opcode/decode cases can vary FP16/BF16 input subtype;
    # these autogenerated per-request type overrides otherwise mask defaults.
    if ($name =~ /^mma_ctrl_directed_umma_base_(?:1wg_s4x1f|2wg_d2x2f)_test(?:_ppu1_test)?$/) {
        @$fields_ref = grep { !/^req\d+_(?:a_type|b_type)\s*=/ } @$fields_ref;
        for my $field (qw(a_type b_type)) {
            push @$fields_ref, "default_$field = -1"
                unless grep { /^default_\Q$field\E\s*=/ } @$fields_ref;
        }
    }

    # Decode profiles whose checkpoint does not require a particular N.
    # Keep named d-modes intact; only sign/source-control cases without a
    # d-mode in their name can additionally vary M. Explicit req fields must
    # be removed, or they override the default sentinel in the plusarg parser.
    # Unspecified D addresses inherit the Direct random default; the
    # existing bench constraints govern address and shape legality.
    if ($name =~ /^mma_ctrl_directed_(?:umma_base_(?:1wg_s4x1f|2wg_d2x2f)|umma_ws_1wg_s2x2f|umma_sp_(?:1wg_s4x1f|2wg_d4x1h)|dtype_[a-z0-9]+_s4x1f|src_ctrl_aloc(?:ls|mb)_atrans[01]_btrans[01]|isa_field_aneg[01]_bneg[01])_test(?:_ppu1_test)?$/) {
        my $random_m = $name =~ /^mma_ctrl_directed_(?:src_ctrl_alocls_atrans[01]_btrans[01]|isa_field_aneg[01]_bneg[01])_test(?:_ppu1_test)?$/;
        # Do not silently override a case that later gains a directed address.
        die "Directed decode profile has explicit D address: $name"
            if grep { /^req\d+_d_mb_addr\s*=/ } @$fields_ref;
        @$fields_ref = grep {
            !/^req\d+_n_size\s*=/ && !($random_m && /^req\d+_m_size\s*=/)
        } @$fields_ref;
        push @$fields_ref, "default_n_size = -1"
            unless grep { /^default_n_size\s*=/ } @$fields_ref;
        push @$fields_ref, "default_m_size = -1"
            if $random_m && !(grep { /^default_m_size\s*=/ } @$fields_ref);
    }
}

sub print_section_begin {
    my ($s) = @_;
    print "//==================== section: $s ====================//\n";
    print "section ${s}_test{\n";
    push @section_list, $s;
    $test_cnter{$s} = 0;
}

sub print_section_end {
    my ($s) = @_;
    # Emit the ppu1 copies of every ppu0 test collected in this section,
    # still inside the section block.
    emit_ppu1_clones($s);
    print "}\n";
    print "//==================== end section: $s ====================//\n\n";
}

sub canonical_test_name {
    my ($name) = @_;
    $name =~ s/^umma_/mma_ctrl_/;
    return $name;
}

# Every ppu0 test gets a ppu1 copy (ppu_id=1). Sections listed here have a
# "_ppu1_test" copy of each test re-emitted at section end with the matching
# ppu1 base. Tests already driving a ppu1-specific base are not re-cloned.
# Tests matching an exclusion pattern below are also not cloned: cmask does
# not cross with PPU ID (the descriptor drives identical D-column masking on
# both PPUs), so one PPU0 set is enough for the cmask checkpoint.
my %ppu1_clone_sections = map { $_ => 1 } qw(smoke sanity directed performance random);
my @ppu1_pending_clones;
my @ppu1_clone_exclusions = (
    qr/^mma_ctrl_directed_cmask_/,
    # The mid-run reset pulse drives the shared th-level reset through the
    # pscResetPulseIf handle, which no ppu_id=1 clone can target separately,
    # and it runs the checkers in monitor-only mode; one PPU0 copy is enough.
    qr/^mma_ctrl_directed_mma_reset_pulse_test$/,
    # ls_vbase_table toggle closure: only the dut_umma instance is in scope,
    # so no ppu_id=1 clone is wanted (it would target dut_dppu_2ppu_mma's
    # copies of the table).
    qr/^mma_ctrl_corner_local_bwg_ls_vbase_table_/,
);sub ppu1_clone_excluded {
    my ($name) = @_;
    for my $re (@ppu1_clone_exclusions) {
        return 1 if $name =~ $re;
    }
    return 0;
}

sub emit_ppu1_clones {
    my ($section) = @_;
    return unless $ppu1_clone_sections{$section};
    for my $clone (@ppu1_pending_clones) {
        my ($name, $parent, $fields_ref) = @$clone;
        # Switch the base to the ppu_id=1 variant so the copy actually
        # drives ppu_id=1 (and keeps the sanity constraint for sanity).
        if ($parent eq 'psc_umma_sanity_base') {
            $parent = 'psc_umma_ppu1_sanity_base';
        }
        elsif ($section eq 'directed') {
            $parent = 'psc_umma_ppu1_direct_base';
        }
        else {
            $parent = 'psc_umma_ppu1_flow_test';
        }
        # Fields were captured before emit_test's in-place latency rewrite,
        # so emit_test re-applies the identical policy on the clone.
        emit_test($name . "_ppu1_test", $parent,
                  [@$fields_ref], $section, 1);
    }
    @ppu1_pending_clones = ();
}

sub emit_test {
    my ($name, $parent, $fields_ref, $section, $is_clone) = @_;
    $name = canonical_test_name($name);
    # Direct tests use random defaults, overridden by feature-specific fields.
    if ($section eq 'directed') {
        $parent //= 'psc_umma_direct_base';
        $parent = 'psc_umma_direct_base' if $parent eq 'psc_umma_flow_test';
        $parent = 'psc_umma_ppu1_direct_base' if $parent eq 'psc_umma_ppu1_flow_test';
        die "Unexpected directed base $parent for $name"
            unless $parent eq 'psc_umma_direct_base' || $parent eq 'psc_umma_ppu1_direct_base';
    } else {
        $parent //= ($section eq 'sanity')
            ? 'psc_umma_sanity_base'
            : 'psc_umma_flow_test';
    }

    my $single_direct_template = $section eq 'directed' &&
        (grep { /^req_num\s*=\s*1\s*$/ } @$fields_ref) &&
        (grep { /^req0_opcode\s*=\s*OPCODE_G_UMMA\b/ } @$fields_ref);

    randomize_unrelated_directed_fields($name, $fields_ref)
        if $section eq 'directed' && !$is_clone;
    extend_feature_stream($name, $fields_ref,
        $section eq 'random' ? $RANDOM_REQ_NUM : undef, $is_clone,
        $name =~ /^mma_ctrl_corner_/)
        if $section ne 'smoke' && $section ne 'sanity';

    if ($single_direct_template) {
        sweep_independent_direct_n($name, $fields_ref);
        vary_geometry_sp_bs($name, $fields_ref);
        sweep_umma_type_cross($name, $fields_ref);
        sweep_umma_controls($name, $fields_ref);
        pack_umma_type_edges($name, $fields_ref);
    }

    # Capture the expanded body before applying the latency policy. Clones
    # inherit the same payload (including the per-request random sentinels).
    if ($ppu1_clone_sections{$section} &&
        $parent ne 'psc_umma_ppu1_flow_test' &&
        $parent ne 'psc_umma_ppu1_direct_base' &&
        $parent ne 'psc_umma_ppu1_sanity_base' &&
        !ppu1_clone_excluded($name) &&
        (!grep { /^dut_dppu_2ppu\s*=/ } @$fields_ref) &&
        (!grep { /^TB_NAME\s*=/ } @$fields_ref)) {
        push @ppu1_pending_clones, [$name, $parent, [@$fields_ref]];
    }
    my $stall_resource = 0;
    for my $line (@$fields_ref) {
        $stall_resource = $1 if $line =~ /^src_req_stall_resource\s*=\s*(-?\d+)/;
    }
    # Latency policy: (1) an explicitly authored src_req_done_latency_cycles
    # is preserved for graded latency and random backpressure tests; (2) random tests with resource=-1 keep -1; (3)
    # otherwise the historical fixed 20 for any active resource, 0 for none.
    my $authored_latency;
    for my $line (@$fields_ref) {
        $authored_latency = $1
            if $line =~ /^src_req_done_latency_cycles\s*=\s*(-?\d+)/;
    }
    my $policy_latency = ($section eq 'random' && $stall_resource == -1)
        ? -1
        : ($stall_resource > 0 ? 20 : 0);
    $policy_latency = $authored_latency
        if defined($authored_latency) &&
           $name =~ /(?:_stall_lat\d+|^mma_ctrl_random_stress_backpressure_)/;
    my $latency_seen = 0;
    for my $line (@$fields_ref) {
        if ($line =~ /^src_req_done_latency_cycles\s*=/) {
            $line = "src_req_done_latency_cycles = $policy_latency";
            $latency_seen = 1;
        }
    }
    push @$fields_ref, "src_req_done_latency_cycles = $policy_latency"
        if $stall_resource && !$latency_seen;
    print "    test ${name}(${parent})\n";
    print "    {\n";
    for my $line (@$fields_ref) {
        if ($line =~ /^random_fields\s*=\s*(.*)$/) {
            my $val = $1;
            if ($val =~ /,/) {
                $line = "random_fields = \"$val\"";
            }
        }
        print "        $line\n";
    }
    print "    }\n";
    $test_cnter{$section}++;
}

sub emit_raw {
    my ($section, $text) = @_;
    print $text;
    my $cnt = 0;
    while ($text =~ /^\s*test\s+(\S+)\s*\(/mg) {
        my $n = $1;
        next if $n eq 'psc_test' || $n eq 'psc_umma_flow_test' || $n eq 'psc_umma_sanity_base';
        $cnt++;
    }
    $test_cnter{$section} += $cnt;
}

# Cartesian product of arrays
sub cartesian {
    my @arrays = @_;
    return ([]) if !@arrays;
    my @result = ([]);
    for my $arr (@arrays) {
        my @next;
        for my $combo (@result) {
            for my $item (@$arr) {
                push @next, [ @$combo, $item ];
            }
        }
        @result = @next;
    }
    return @result;
}

# Build a mask_data value that enables cmask verification: columnShift in
# [61:56] plus the non_zero_mask bit [39] set. Without bit 39 the RTL drives
# an all-zero cmask and no cmask behavior is actually verified.
sub cmask_shift_desc {
    my ($column_shift) = @_;
    return (1 << 39) | (($column_shift & 0x3f) << 56);
}

# Build the 64-bit WS cmask descriptor carried in mask_data[63:0].
#
# Descriptor fields used by PPU MMA CTRL:
#   [31:0]  start_offset[3:0], one byte per cmask sub-mask
#   [35:32] initial masked state, one bit per cmask sub-mask
#   [39]    non_zero_mask
#   [47:40] masked_atom_size - 1
#   [55:48] nonmasked_atom_size - 1
#
# The caller supplies semantic atom sizes in the range 1..256.
sub build_cmask_desc {
    my (%p) = @_;

    my $offsets = $p{offsets} // [0, 0, 0, 0];
    my $states  = $p{states}  // [0, 0, 0, 0];
    my $mask_size    = $p{mask_size}    // 1;
    my $nonmask_size = $p{nonmask_size} // 1;
    my $non_zero     = $p{non_zero}     // 1;

    die "cmask mask_size must be 1..256"
        if $mask_size < 1 || $mask_size > 256;
    die "cmask nonmask_size must be 1..256"
        if $nonmask_size < 1 || $nonmask_size > 256;
    die "cmask offsets/states must each contain four entries"
        if @$offsets != 4 || @$states != 4;

    my $desc = 0;
    for my $i (0..3) {
        die "cmask offset[$i] must be 0..255"
            if $offsets->[$i] < 0 || $offsets->[$i] > 255;
        die "cmask state[$i] must be 0 or 1"
            if $states->[$i] != 0 && $states->[$i] != 1;
        $desc |= ($offsets->[$i] & 0xff) << (8 * $i);
        $desc |= ($states->[$i]  & 1)     << (32 + $i);
    }

    $desc |= ($non_zero ? 1 : 0) << 39;
    $desc |= (($mask_size - 1)    & 0xff) << 40;
    $desc |= (($nonmask_size - 1) & 0xff) << 48;
    return $desc;
}

# Build Random-test configuration without fixing a field that is listed in
# random_fields. QPPU UOP-done latency is observation-only and is never driven.
# Random-field names are restricted to the exact case labels implemented by
# Plusargs.pl::apply_random_fields(). Unknown conceptual testplan names must
# never be emitted because the bench would only warn and skip them.
my %plusargs_random_field = map { $_ => 1 } qw(
    wgcnt dmode M N dtype kind m_size bufferSel a_keep a_reuse b_keep b_reuse
    maxShift columnShift ws sp bs aloc a_trans b_trans shape multicast
    opcode mode
);

sub supported_random_fields {
    my ($fields) = @_;
    my @valid;
    my %selected;
    for my $field (split /,/, $fields) {
        $field =~ s/^\s+|\s+$//g;
        if ($plusargs_random_field{$field}) {
            push @valid, $field;
            $selected{$field} = 1;
        }
    }

    # wg_cnt=1 means 2WG. Do not independently randomize wgcnt together
    # with WS/d-mode/maxShift; retain the legal per-request WG profile.
    if ($selected{wgcnt} &&
        ($selected{dmode} || $selected{ws} || $selected{maxShift})) {
        @valid = grep { $_ ne 'wgcnt' } @valid;
    }

    return join(',', @valid);
}

sub random_test_lines {
    my ($fields, $req_num, $extra_ref, $scenario) = @_;
    $fields = supported_random_fields($fields);
    if (defined($scenario) && $scenario =~ /^(?:dep_|instr_issue_ctrl_full_dependency_hit$)/) {
        $fields = join(',', grep { !/^(?:wgcnt|dmode|shape|opcode)$/ } split /,/, $fields);
    }

    my %randomized = map { $_ => 1 } split /,/, $fields;
    my %req_field_map = (
        dmode       => [qw(m_size ws sp)],
        M           => [qw(m_size)],
        m_size      => [qw(m_size)],
        kind        => [qw(kind)],
        N           => [qw(n_size)],
        dtype       => [qw(kind a_type b_type d_type)],
        bufferSel   => [qw(b_buf_sel)],
        a_keep      => [qw(a_keep)],
        a_reuse     => [qw(a_reuse)],
        b_keep      => [qw(b_keep)],
        b_reuse     => [qw(b_reuse)],
        maxShift    => [qw(max_shift)],
        columnShift => [qw(mask_data)],
        ws          => [qw(ws)],
        sp          => [qw(sp)],
        bs          => [qw(bs)],
        aloc        => [qw(aloc)],
        mode        => [qw(aloc)],
        a_trans     => [qw(a_trans)],
        b_trans     => [qw(b_trans)],
        shape       => [qw(shape)],
        multicast   => [qw(multicast)],
    );

    # Remove per-request fixed values for fields selected for randomization.
    # The corresponding default_*=-1 value then leaves the SV field free.
    my %drop_req_field;
    for my $random_name (keys %randomized) {
        next unless exists $req_field_map{$random_name};
        $drop_req_field{$_} = 1 for @{$req_field_map{$random_name}};
    }

    my @profile = defined($extra_ref) ? @$extra_ref : ();
    @profile = grep {
        !(/^req\d+_([A-Za-z0-9_]+)\s*=/ && $drop_req_field{$1})
    } @profile;

    my @f = (
        "random_test_mode = 1",
        ($fields ne '' ? ("random_fields = $fields") : ()),
        "req_num = $req_num",
        # Override safe defaults with -1 so random tests can freely randomize
        "default_a_ls_desc =-1",
        "default_b_ls_desc =-1",
        "default_aloc =-1",
        "default_kind =-1",
        "default_a_type =-1",
        "default_b_type =-1",
        "default_d_type =-1",
        "default_acc =-1",
        "default_dscale =-1",
        "default_sp =-1",
        "default_sp_sel =-1",
        "default_bs =-1",
        "default_bs_type =-1",
        "default_mask_en =-1",
        "default_ws =-1",
        "default_a_keep =-1",
        "default_a_reuse =-1",
        "default_b_keep =-1",
        "default_b_reuse =-1",
        "default_b_buf_sel =-1",
        "default_int_clamp =-1",
        "default_a_trans =-1",
        "default_b_trans =-1",
        "default_a_neg =-1",
        "default_b_neg =-1",
        "default_m_size =-1",
        "default_n_size =-1",
        "default_max_shift =-1",
        "default_sfb_id =-1",
        "default_sfa_id =-1",
        "default_meta_mb_addr =-1",
        "default_sfa_mb_addr =-1",
        "default_sfb_mb_addr =-1",
        "default_d_mb_addr =-1",
        "default_mask_data =-1",
        "default_ls_desc =-1",
        "default_mb_addr =-1",
        "default_shape =-1",
        "default_multicast =-1",
        "default_decompress =-1",
    );
    push @f, @profile;
    my $has_latency = grep { /^src_req_done_latency_cycles\s*=/ } @f;
    my $has_stall = grep { /^src_req_stall_resource\s*=/ } @f;
    push @f, "src_req_done_latency_cycles = -1" unless $has_latency;
    push @f, "src_req_stall_resource = -1" unless $has_stall;
    # Random case: qppu rd-done returns take the per-event urandom branch
    # (qppu_rd_done_latency=-1). Without this every random test inherits
    # the plusarg default 1 and returns all rd_done fixed at 1 cycle.
    # perf profiles keep their explicit fixed value (checked above by the
    # generic has_latency-style guard on qppu_rd_done_latency itself).
    push @f, "qppu_rd_done_latency = -1"
        unless grep { /^qppu_rd_done_latency\s*=/ } @f;
    return @f;
}


# Give every Random test a real opcode/request payload. Dependency Random tests
# use matching Plusargs-supported identity/address fields so the dependency is
# guaranteed instead of being only a name.
sub random_request_profile {
    my ($name, $req_num) = @_;
    my @f;
    if ($name eq 'instr_issue_ctrl_full_dependency_hit') {
        push @f, umma_fields(0, resolve_dmode('S4x1F', {
            n_size => 8, aloc => 0, acc => 1, bs => 0,
            qppu_id => 0, group_number => 0, d_mb_addr => 256,
        }));
        push @f, mbshift_fields(1, {
            wg_cnt => 1, qppu_id => 2, group_number => 1, mb_addr => 256,
        });
        push @f, umma_fields(2, resolve_dmode('S4x1F', {
            n_size => 8, aloc => 0, acc => 1, bs => 0,
            qppu_id => 0, group_number => 0, d_mb_addr => 256,
        }));
        for my $i (3..$req_num-1) {
            push @f, umma_fields($i, resolve_dmode('S4x1F', {
                n_size => 4, aloc => 0, acc => 0, bs => 0,
                qppu_id => ($i % 4), group_number => ($i % 2), d_mb_addr => 512 + 64*$i,
            }));
        }
        return @f;
    }
    if ($name eq 'dep_umma_umma_d_raw') {
        push @f, umma_fields(0, resolve_dmode('S4x1F', { n_size=>8, aloc=>0, acc=>1, bs=>0, qppu_id=>0, group_number=>0, d_mb_addr=>256 }));
        push @f, umma_fields(1, resolve_dmode('D2x2F', { n_size=>8, aloc=>0, acc=>1, bs=>0, qppu_id=>0, group_number=>0, d_mb_addr=>256 }));
    } elsif ($name eq 'dep_mbshift_umma_a_raw') {
        push @f, mbshift_fields(0, { wg_cnt=>0, qppu_id=>0, group_number=>0, mb_addr=>256 });
        push @f, umma_fields(1, resolve_dmode('S4x1F', { n_size=>4, aloc=>1, acc=>0, bs=>0, qppu_id=>0, group_number=>0, a_ls_desc=>256 }));
    } elsif ($name eq 'dep_ldlstmb_umma_mb_raw') {
        push @f, ldlstmb_fields(0, { wg_cnt=>0, qppu_id=>0, group_number=>0, mb_addr=>256, shape=>2 });
        push @f, umma_fields(1, resolve_dmode('S4x1F', { n_size=>4, aloc=>0, acc=>0, bs=>0, qppu_id=>0, group_number=>0, b_ls_desc=>256 }));
    } elsif ($name eq 'dep_umma_mbshift') {
        push @f, umma_fields(0, resolve_dmode('S4x1F', { n_size=>4, aloc=>0, acc=>0, bs=>0, qppu_id=>0, group_number=>0, d_mb_addr=>256 }));
        push @f, mbshift_fields(1, { wg_cnt=>1, qppu_id=>0, group_number=>0, mb_addr=>256 });
    } elsif ($name eq 'dep_mbshift_ldlstmb_4x256b') {
        push @f, mbshift_fields(0, { wg_cnt=>0, qppu_id=>0, group_number=>0, mb_addr=>256 });
        push @f, ldlstmb_fields(1, { wg_cnt=>0, qppu_id=>0, group_number=>0, mb_addr=>256, shape=>1 });
    }
    if (@f) {
        my %present;
        for my $line (@f) {
            $present{$1} = 1 if $line =~ /^req(\d+)_opcode=/;
        }
        for my $i (0..$req_num-1) {
            next if $present{$i};
            push @f, umma_fields($i, resolve_dmode('S4x1F', { n_size=>4, aloc=>0, acc=>0, bs=>0, qppu_id=>($i%4), group_number=>($i%2), d_mb_addr=>512+64*$i }));
        }
        return @f;
    }
    if ($name =~ /ldlstmb/) {
        for my $i (0..$req_num-1) { push @f, ldlstmb_fields($i, { wg_cnt=>($i%2), qppu_id=>($i%4), group_number=>($i%2), mb_addr=>(256+64*$i)%512, shape=>2 }); }
    } elsif ($name =~ /mbshift/) {
        for my $i (0..$req_num-1) { push @f, mbshift_fields($i, { wg_cnt=>($i%2), qppu_id=>($i%4), group_number=>($i%2), mb_addr=>(256+64*$i)%512 }); }
    } elsif ($name =~ /tembar/) {
        for my $i (0..$req_num-1) { push @f, tembar_fields($i, { wg_cnt=>($i%2), qppu_id=>($i%4), group_number=>($i%2), local_bwg_id=>($i%2), mbar_addr=>64*$i, wg_mask=>3 }); }
    } elsif ($name =~ /pipeline|global/) {
        for my $i (0..$req_num-1) {
            my $kind = $i % 4;
            push @f, $kind == 0 ? ldlstmb_fields($i, { wg_cnt=>($i%2), qppu_id=>($i%4), group_number=>($i%2), mb_addr=>(256+64*$i)%512, shape=>2 })
                   : $kind == 1 ? mbshift_fields($i, { wg_cnt=>($i%2), qppu_id=>($i%4), group_number=>($i%2), mb_addr=>(256+64*$i)%512 })
                   : $kind == 2 ? tembar_fields($i, { wg_cnt=>($i%2), qppu_id=>($i%4), group_number=>($i%2), local_bwg_id=>($i%2), mbar_addr=>64*$i, wg_mask=>3 })
                   : umma_fields($i, resolve_dmode(($i%2)?'D2x2F':'S4x1F', { n_size=>4, aloc=>0, acc=>0, bs=>0, qppu_id=>($i%4), group_number=>($i%2), d_mb_addr=>512+64*$i }));
        }
    } else {
        for my $i (0..$req_num-1) { push @f, umma_fields($i, resolve_dmode(($i%2)?'D2x2F':'S4x1F', { n_size=>4, aloc=>0, acc=>0, bs=>0, qppu_id=>($i%4), group_number=>($i%2), d_mb_addr=>512+64*$i })); }
    }
    return @f;
}

# ============================================================
# UMMA instruction field generation
# ============================================================

# UMMA_CONSTRAINT_NORMALIZATION_BEGIN
# ISA-correct normalization derived from the Matrix shape, Datapath mode,
# transpose and block-scaling tables.  The generator uses normalized fields:
# m_size=M/32 and n_size=N/8 for all kinds.



sub _nearest_allowed {
    my ($v, @allowed) = @_;
    for my $x (@allowed) { return $x if $v <= $x; }
    return $allowed[-1];
}

# max_shift is emitted as raw encoding 0/1/2/3, representing
# 0/8/16/32 columns. Accept either raw or semantic form at call sites.
sub _normalize_max_shift_encoding {
    my ($v) = @_;
    return undef unless defined $v;
    return $v if $v >= 0 && $v <= 3;
    my %semantic_to_raw = (8 => 1, 16 => 2, 32 => 3);
    die "Illegal max_shift=$v; expected raw 0..3 or semantic 0/8/16/32"
        unless exists $semantic_to_raw{$v};
    return $semantic_to_raw{$v};
}

sub _legal_ls_desc {
    my ($raw, $trans) = @_;
    my $start = $raw & 0x3fff;
    my $lbo  = ($raw >> 16) & 0x3fff;
    my $sbo  = ($raw >> 32) & 0x3fff;
    my $sw   = ($raw >> 61) & 0x7;
    my %legal_swizzle = map { $_ => 1 } (0, 1, 2, 4, 6);
    # local-mem-desc start/LBO/SBO are full 14-bit fields (0..0x3FFF).  Only
    # reserved bits and invalid swizzle encodings are repaired here; legal
    # full-range descriptors pass through unchanged.
    $sw = 0 unless $legal_swizzle{$sw};
    return ($sw << 61) | ($sbo << 32) | ($lbo << 16) | $start;
}

sub _legal_d_mb_addr {
    my ($raw, $n_size, $allow_lane16) = @_;
    $n_size //= 1;
    my $lane = ($raw >> 16) & 0xffff;
    my $col  = $raw & 0xffff;
    if (($lane != 0 && $lane != 16) || $col > 511) {
        my $flat = $col + int($lane / 16) * 512;
        $lane = (int($flat / 512) % 2) ? 16 : 0;
        $col = $flat % 512;
    }
    $lane = 0 unless $allow_lane16;
    my $max_col = 512 - $n_size * 8;
    die "n_size=$n_size cannot fit D MB range" if $max_col < 0;
    $col %= ($max_col + 1) if $col > $max_col;
    return ($lane << 16) | $col;
}

sub _legal_aux_mb_addr {
    my ($raw, $forced_lane) = @_;
    my $lane = ($raw >> 16) & 0xffff;
    my $col  = $raw & 0xffff;
    if (($lane != 0 && $lane != 16) || $col > 511) {
        my $flat = $col + int($lane / 16) * 512;
        $lane = (int($flat / 512) % 2) ? 16 : 0;
        $col = $flat % 512;
    }
    $lane = $forced_lane if defined $forced_lane;
    return ($lane << 16) | $col;
}

sub normalize_umma_fields {
    my ($p) = @_;
    die "UMMA kind must be 0..5" if defined($p->{kind}) && ($p->{kind} < 0 || $p->{kind} > 5);
    my $wg   = $p->{wg_cnt};
    my $kind = $p->{kind};
    my $ws   = $p->{ws};
    my $sp   = $p->{sp};
    # Level-2 performance tests may request an exact N from the ALU 100%
    # utilization table. Remove this internal key so it is never emitted.
    my $performance_n_size = delete $p->{performance_n_size};

    # WS is 1WG-only. MX kinds never support WS.
    if ((defined($wg) && $wg == 1) || (defined($kind) && ($kind == 4 || $kind == 5))) {
        $p->{ws} = $ws = 0;
    }

    # Legalize explicit matrix shape selections.
    if (defined($wg) && defined($kind) && defined($ws) &&
        defined($p->{m_size}) && defined($p->{n_size})) {
        my $sparse = defined($sp) ? $sp : 1; # conservative if SP is randomized
        if ($kind == 0 || $kind == 1 || $kind == 3) {
            if ($wg == 0 && $ws == 0) {
                $p->{m_size} = _nearest_allowed($p->{m_size}, 2,4);
                $p->{n_size} = _nearest_allowed($p->{n_size}, 1..32);
            } elsif ($wg == 0) {
                $p->{m_size} = _nearest_allowed($p->{m_size}, 1,2,4);
                $p->{n_size} = $sparse
                    ? _nearest_allowed($p->{n_size}, 8,16)
                    : _nearest_allowed($p->{n_size}, 8,16,32);
            } else {
                $p->{m_size} = _nearest_allowed($p->{m_size}, 4,8);
                $p->{n_size} = _nearest_allowed($p->{n_size}, 2,4,6,8,10,12,14,16,18,20,22,24,26,28,30,32);
            }
        } elsif ($kind == 2) {
            if ($wg == 0 && $ws == 0) {
                $p->{m_size} = _nearest_allowed($p->{m_size}, 2,4);
                $p->{n_size} = _nearest_allowed($p->{n_size}, 1,2,3,4,6,8,10,12,14,16,18,20,22,24,26,28,30,32);
            } elsif ($wg == 0) {
                $p->{m_size} = _nearest_allowed($p->{m_size}, 1,2,4);
                $p->{n_size} = $sparse
                    ? _nearest_allowed($p->{n_size}, 8,16)
                    : _nearest_allowed($p->{n_size}, 8,16,32);
            } else {
                $p->{m_size} = _nearest_allowed($p->{m_size}, 4,8);
                $p->{n_size} = _nearest_allowed($p->{n_size}, 4,8,12,16,20,24,28,32);
            }
        } else { # mxf8f6f4 / mxf4
                # Convert legacy normalized values into raw MX encoding.
                # Legacy M/32: 4=M128, 8=M256
                # Raw MX:      1=M128, 2=M256
                my $mx_m_size = $p->{m_size};

                $mx_m_size = 1 if $mx_m_size == 4;
                $mx_m_size = 2 if $mx_m_size == 8;

                die "Illegal MX m_size=$mx_m_size; expected 1 or 2"
                    unless $mx_m_size == 1 || $mx_m_size == 2;

                if ($wg == 0) {
                    # MX 1WG only supports M=128.
                    $p->{m_size} = 1;
                    $p->{n_size} = _nearest_allowed($p->{n_size}, 1..32);
                } else {
                    # MX 2WG dense:  M={128,256} m_size={1,2}
                    # MX 2WG sparse: M=256       m_size=2
                    $p->{m_size} = $sparse
                        ? 2
                        : _nearest_allowed($mx_m_size, 1,2);

                    $p->{n_size} = _nearest_allowed(
                        $p->{n_size},
                        2,4,6,8,10,12,14,16,18,20,22,24,26,28,30,32
                    );
                }
        }
    }

    # Restore the exact Level-2 performance N after generic shape
    # normalization. The caller validates it against the per-d-mode minimum.

    if (defined $performance_n_size) {
        die "Illegal performance n_size=$performance_n_size; normalized legal value=$p->{n_size}"
            if $p->{n_size} != $performance_n_size;
    }

    # i8 transposeB further restricts N.
    if (defined($kind) && $kind == 2 && defined($p->{b_trans}) &&
        $p->{b_trans} == 1 && defined($p->{n_size})) {
        $p->{n_size} = defined($wg) && $wg == 1
            ? _nearest_allowed($p->{n_size}, 4,8,12,16,20,24,28,32)
            : _nearest_allowed($p->{n_size}, 2,4,6,8,10,12,14,16,18,20,22,24,26,28,30,32);
    }

    # mxf4 does not support transpose.
    if (defined($kind) && $kind == 5) {
        $p->{a_trans} = 0 if defined $p->{a_trans};
        $p->{b_trans} = 0 if defined $p->{b_trans};
    }

    # Block-scale encoding: mxf8f6f4=1xbs, mxf4=2xbs/4xbs.
    if (defined($kind) && defined($p->{bs})) {
        $p->{bs} = 0 if $kind <= 3;
        $p->{bs} = 1 if $kind == 4;
        $p->{bs} = 2 if $kind == 5 && $p->{bs} != 2 && $p->{bs} != 3;
    }

    # ISA type encoding constraints from the G_UMMA interface table.
    # Every generated UMMA request emits a legal a_type/b_type/d_type triple;
    # illegal or omitted values are normalized to the kind-specific default.
    if (defined $kind) {
        my %type_default = (
            0 => [0,0,0],  # fp16: fp16/fp16 -> fp16
            1 => [2,2,1],  # tf32: tf32/tf32 -> fp32
            2 => [0,0,2],  # i8: U8/U8 -> S32
            3 => [0,0,1],  # f8f6f4: E4M3/E4M3 -> fp32
            4 => [0,0,1],  # mxf8f6f4: E4M3/E4M3 -> fp32
            5 => [1,1,1],  # mxf4: E2M1/E2M1 -> fp32
        );
        my %a_ok = (
            0=>{0=>1,1=>1}, 1=>{2=>1}, 2=>{0=>1,1=>1},
            3=>{0=>1,1=>1,3=>1,4=>1,5=>1},
            4=>{0=>1,1=>1,3=>1,4=>1,5=>1}, 5=>{1=>1},
        );
        my %b_ok = %a_ok;
        my %d_ok = (
            0=>{0=>1,1=>1}, 1=>{1=>1}, 2=>{2=>1},
            3=>{1=>1}, 4=>{1=>1}, 5=>{1=>1},
        );
        my @keys = ('a_type','b_type','d_type');
        my @oks = (\%a_ok,\%b_ok,\%d_ok);
        for my $i (0..2) {
            my $key = $keys[$i];
            $p->{$key} = $type_default{$kind}[$i]
                if !defined($p->{$key}) || !$oks[$i]->{$kind}{$p->{$key}};
        }
    }

    # Keep/reuse and feature compatibility.
    if ((defined($wg) && $wg == 1) || (defined($ws) && $ws == 0)) {
        $p->{b_keep} = 0 if defined $p->{b_keep};
        $p->{b_reuse} = 0 if defined $p->{b_reuse};
    }
    if (defined($p->{b_reuse}) && $p->{b_reuse} == 1) {
        $p->{b_keep} = 1;
        $p->{bs} = 0;
    }
    ##$p->{a_keep} = 1 if defined($p->{a_reuse}) && $p->{a_reuse} == 1;
    $p->{b_reuse} = 0 if defined($p->{bs}) && $p->{bs} != 0 && defined($p->{b_reuse});
    $p->{dscale} = 0 if defined($kind) && $kind != 0 && $kind != 1 && defined($p->{dscale});
    $p->{int_clamp} = 0 if defined($kind) && $kind != 2 && defined($p->{int_clamp});
    # maxShift legality depends on the physical M size in 1WG WS mode.
    #   M=32     (m_size=1):   {0,8,16}
    #   M=64/128 (m_size=2/4): {0,8,16,32}
    # Outside 1WG WS mode, maxShift is disabled.
    if (defined $p->{max_shift}) {
        $p->{max_shift} = _normalize_max_shift_encoding($p->{max_shift});
        my @allowed_max_shift = (0);

        if (defined($wg) && $wg == 0 &&
            defined($ws) && $ws == 1 &&
            defined($p->{m_size})) {
            if ($p->{m_size} == 1) {
                @allowed_max_shift = (0, 1, 2);
            } elsif ($p->{m_size} == 2 || $p->{m_size} == 4) {
                @allowed_max_shift = (0, 1, 2, 3);
            }
        }

        my %allowed_max_shift = map { $_ => 1 } @allowed_max_shift;
        $p->{max_shift} = 0 unless $allowed_max_shift{$p->{max_shift}};

        # "8-bit B input" covers integer i8 and the two FP8 B encodings
        # E4M3/E5M2. transposeB=1 does not support maxShift=8.
        my $b_is_8bit =
            (defined($kind) && $kind == 2) ||
            (defined($kind) && ($kind == 3 || $kind == 4) &&
             defined($p->{b_type}) &&
             ($p->{b_type} == 0 || $p->{b_type} == 1));

        if ($b_is_8bit &&
            defined($p->{b_trans}) && $p->{b_trans} == 1 &&
            $p->{max_shift} == 1) {
            $p->{max_shift} = 0;
        }
    }
    $p->{sp_sel} = 0 if defined($p->{sp}) && $p->{sp} == 0 && defined($p->{sp_sel});

    # Descriptors and d-mode-specific MB lane alignment.
    $p->{a_ls_desc} = _legal_ls_desc($p->{a_ls_desc}, $p->{a_trans})
        if defined($p->{a_ls_desc}) && (!defined($p->{aloc}) || $p->{aloc} == 0);
    $p->{b_ls_desc} = _legal_ls_desc($p->{b_ls_desc}, $p->{b_trans}) if defined $p->{b_ls_desc};
    my $non_mx = defined($kind) && $kind <= 3;

    my $half_mode =
        $non_mx &&
        defined($wg) &&
        defined($p->{m_size}) &&
        defined($ws) &&
        (
            ($wg == 0 && $ws == 0 && $p->{m_size} == 2) ||
            ($wg == 1 && $p->{m_size} == 4 &&
            defined($sp) && $sp == 1)
        );

    # Matrix D is the lane-alignment master. If D is not explicitly set,
    # use lane 0 for deterministic positive tests. This prevents a flat
    # column value such as 512 from silently becoming lane16/column0.
    $p->{d_mb_addr} = _legal_d_mb_addr($p->{d_mb_addr}, $p->{n_size}, $half_mode)
        if defined $p->{d_mb_addr};
    my $d_lane = defined($p->{d_mb_addr})
        ? (($p->{d_mb_addr} >> 16) & 0xffff)
        : 0;

    # Every explicitly configured active MB resource follows matrix D's lane.
    if (defined($sp) && $sp == 1 && defined($p->{meta_mb_addr})) {
        $p->{meta_mb_addr} = _legal_aux_mb_addr($p->{meta_mb_addr}, $d_lane);
    }
    if (defined($p->{bs}) && $p->{bs} != 0) {
        $p->{sfa_mb_addr} = _legal_aux_mb_addr($p->{sfa_mb_addr}, $d_lane)
            if defined $p->{sfa_mb_addr};
        $p->{sfb_mb_addr} = _legal_aux_mb_addr($p->{sfb_mb_addr}, $d_lane)
            if defined $p->{sfb_mb_addr};
    }

    # Final invariant guard for every deterministic generated UMMA request.
    die "Illegal generated UMMA: wg_cnt=1 requires ws=0"
        if defined($wg) && $wg == 1 && defined($p->{ws}) && $p->{ws} != 0;
    die "Illegal generated UMMA: nonzero max_shift requires wg_cnt=0 and ws=1"
        if defined($p->{max_shift}) && $p->{max_shift} != 0 &&
           (!defined($wg) || $wg != 0 || !defined($p->{ws}) || $p->{ws} != 1);

    return $p;
}
# UMMA_CONSTRAINT_NORMALIZATION_END

# Emit mask_data as 0x-prefixed hex so the plusarg parser receives the exact
# bit pattern.  Decimal input (including values wider than 64 bits supplied as
# decimal strings) is converted without losing bits; -1 stays the legacy
# "not specified / randomize" sentinel.
sub mask_data_hex {
    my ($val) = @_;
    return $val unless defined $val;
    my $s = "$val";
    return "-1" if $s eq "-1";
    return $s if $s =~ /^0[xX][0-9a-fA-F]+$/;
    if ($s =~ /^\d+$/) {
        my @digits = split //, $s;
        my $hex = "";
        while (1) {
            my $nonzero = 0;
            my $rem = 0;
            for my $i (0 .. $#digits) {
                my $cur = $rem * 10 + $digits[$i];
                $digits[$i] = int($cur / 16);
                $rem = $cur % 16;
                $nonzero = 1 if $digits[$i] != 0;
            }
            $hex = sprintf("%x", $rem) . $hex;
            last unless $nonzero;
        }
        $hex =~ s/^0+(?=.)//;
        $hex = "0" if $hex eq "";
        return "0x$hex";
    }
    if ($s =~ /^[0-9a-fA-F]+$/) {
        return "0x$s";
    }
    return $s;
}

sub umma_fields {
    my ($idx, $p) = @_;
    $p = normalize_umma_fields($p);
    my @f;
    my $pre = "req${idx}_";
    push @f, "${pre}opcode=OPCODE_G_UMMA";
    push @f, "${pre}wg_cnt=$p->{wg_cnt}"        if defined $p->{wg_cnt};
    push @f, "${pre}group_number=$p->{group_number}" if defined $p->{group_number};
    push @f, "${pre}qppu_id=$p->{qppu_id}"      if defined $p->{qppu_id};
    push @f, "${pre}a_ls_desc=$p->{a_ls_desc}"  if defined $p->{a_ls_desc};
    push @f, "${pre}b_ls_desc=$p->{b_ls_desc}"  if defined $p->{b_ls_desc};
    push @f, "${pre}kind=$p->{kind}"            if defined $p->{kind};
    push @f, "${pre}m_size=$p->{m_size}"        if defined $p->{m_size};
    push @f, "${pre}n_size=$p->{n_size}"        if defined $p->{n_size};
    push @f, "${pre}ws=$p->{ws}"                if defined $p->{ws};
    push @f, "${pre}sp=$p->{sp}"                if defined $p->{sp};
    push @f, "${pre}sp_sel=$p->{sp_sel}"        if defined $p->{sp_sel};
    push @f, "${pre}bs=$p->{bs}"                if defined $p->{bs};
    push @f, "${pre}bs_type=$p->{bs_type}"      if defined $p->{bs_type};
    push @f, "${pre}a_type=$p->{a_type}"        if defined $p->{a_type};
    push @f, "${pre}b_type=$p->{b_type}"        if defined $p->{b_type};
    push @f, "${pre}d_type=$p->{d_type}"        if defined $p->{d_type};
    push @f, "${pre}aloc=$p->{aloc}"            if defined $p->{aloc};
    push @f, "${pre}acc=$p->{acc}"              if defined $p->{acc};
    push @f, "${pre}a_keep=$p->{a_keep}"        if defined $p->{a_keep};
    push @f, "${pre}a_reuse=$p->{a_reuse}"      if defined $p->{a_reuse};
    push @f, "${pre}b_keep=$p->{b_keep}"        if defined $p->{b_keep};
    push @f, "${pre}b_reuse=$p->{b_reuse}"      if defined $p->{b_reuse};
    push @f, "${pre}b_buf_sel=$p->{b_buf_sel}"  if defined $p->{b_buf_sel};
    push @f, "${pre}a_trans=$p->{a_trans}"      if defined $p->{a_trans};
    push @f, "${pre}b_trans=$p->{b_trans}"      if defined $p->{b_trans};
    push @f, "${pre}a_neg=$p->{a_neg}"          if defined $p->{a_neg};
    push @f, "${pre}b_neg=$p->{b_neg}"          if defined $p->{b_neg};
    push @f, "${pre}max_shift=$p->{max_shift}"  if defined $p->{max_shift};
    push @f, "${pre}mask_en=$p->{mask_en}"      if defined $p->{mask_en};
    push @f, "${pre}dscale=$p->{dscale}"        if defined $p->{dscale};
    push @f, "${pre}int_clamp=$p->{int_clamp}"  if defined $p->{int_clamp};
    push @f, "${pre}sfa_id=$p->{sfa_id}"        if defined $p->{sfa_id};
    push @f, "${pre}sfb_id=$p->{sfb_id}"        if defined $p->{sfb_id};
    push @f, "${pre}meta_mb_addr=$p->{meta_mb_addr}" if defined $p->{meta_mb_addr};
    push @f, "${pre}sfa_mb_addr=$p->{sfa_mb_addr}" if defined $p->{sfa_mb_addr};
    push @f, "${pre}sfb_mb_addr=$p->{sfb_mb_addr}" if defined $p->{sfb_mb_addr};
    push @f, "${pre}d_mb_addr=$p->{d_mb_addr}"  if defined $p->{d_mb_addr};
    push @f, "${pre}mask_data=" . mask_data_hex($p->{mask_data}) if defined $p->{mask_data};
    push @f, "${pre}decompress=$p->{decompress}" if defined $p->{decompress};
    push @f, "${pre}age=$p->{age}"              if defined $p->{age};
    return @f;
}

# Keep every deterministic LDLSTMB profile ISA-legal.  Shape and multicast
# are one coupled field pair:
#   shape 0/1/2 -> no multicast (0)
#   shape 3     -> 2x2 multicast (1 or 2)
#   shape 4     -> 1x4 multicast (3)
sub normalize_ldlstmb_fields {
    my ($p) = @_;

    if (defined $p->{shape}) {
        my $shape = $p->{shape};
        die "Illegal LDLSTMB shape=$shape; expected 0..4"
            if $shape < 0 || $shape > 4;

        # Supply an ISA-legal representative mode when a positive test omits it.
        $p->{multicast} //= $shape <= 2 ? 0
                           : $shape == 3 ? 1
                           :               3;

        my $multicast = $p->{multicast};
        my $legal =
            ($shape <= 2 && $multicast == 0) ||
            ($shape == 3 && ($multicast == 1 || $multicast == 2)) ||
            ($shape == 4 && $multicast == 3);

        die "Illegal LDLSTMB shape=$shape multicast=$multicast"
            unless $legal;
    } elsif (defined $p->{multicast}) {
        die "LDLSTMB multicast requires an explicit shape";
    }

    # decompress=3 is reserved/illegal.  Omitted deterministic values use 0.
    $p->{decompress} //= 0;
    die "Illegal LDLSTMB decompress=$p->{decompress}; expected 0..2"
        if $p->{decompress} < 0 || $p->{decompress} > 2;

    # LDLSTMB uses the same local-memory descriptor legality as UMMA.  Fail
    # loudly instead of silently changing a directed sweep's requested value.
    if (defined $p->{ls_desc}) {
        my $legal_desc = _legal_ls_desc($p->{ls_desc}, undef);
        die "Illegal LDLSTMB ls_desc=$p->{ls_desc}"
            if $legal_desc != $p->{ls_desc};
    }

    # mb_addr is packed {laneID[15:0], columnID[15:0]}; -1 remains the
    # existing sentinel for an unconstrained/non-target address.
    if (defined($p->{mb_addr}) && $p->{mb_addr} != -1) {
        my $column = $p->{mb_addr} & 0xffff;
        die "Illegal LDLSTMB columnID=$column; expected 0..511"
            if $column > 511;
    }

    return $p;
}

sub ldlstmb_fields {
    my ($idx, $p) = @_;
    $p = normalize_ldlstmb_fields($p);
    my @f;
    my $pre = "req${idx}_";
    push @f, "${pre}opcode=OPCODE_G_LDLSTMB";
    push @f, "${pre}wg_cnt=$p->{wg_cnt}"     if defined $p->{wg_cnt};
    push @f, "${pre}group_number=$p->{group_number}" if defined $p->{group_number};
    push @f, "${pre}qppu_id=$p->{qppu_id}"   if defined $p->{qppu_id};
    push @f, "${pre}ls_desc=$p->{ls_desc}"   if defined $p->{ls_desc};
    push @f, "${pre}mb_addr=$p->{mb_addr}"   if defined $p->{mb_addr};
    push @f, "${pre}shape=$p->{shape}"       if defined $p->{shape};
    push @f, "${pre}multicast=$p->{multicast}" if defined $p->{multicast};
    push @f, "${pre}decompress=$p->{decompress}" if defined $p->{decompress};
    push @f, "${pre}age=$p->{age}"           if defined $p->{age};
    return @f;
}

sub mbshift_fields {
    my ($idx, $p) = @_;
    my @f;
    my $pre = "req${idx}_";
    # MBSHIFT mb_addr is {laneID[15:0], columnID[15:0]}. G_MBSHIFT shifts eight
    # columns across the 32 lanes of the QPPU partition selected by laneID, so
    # every partition start (0/32/64/96) is legal; columnID must be 0..511. Any
    # out-of-range value is illegal -- fail loudly instead of silently
    # remapping it into a different lane/column.
    if (defined $p->{mb_addr}) {
        my $raw = $p->{mb_addr};
        my $lane = ($raw >> 16) & 0xffff;
        my $column = $raw & 0xffff;
        die "Illegal MBSHIFT laneID $lane (must be 0, 32, 64 or 96); raw mb_addr=$raw"
            unless $lane == 0 || $lane == 32 || $lane == 64 || $lane == 96;
        die "Illegal MBSHIFT columnID $column (must be 0..511); raw mb_addr=$raw. " .
            "mb_addr is packed {laneID[15:0], columnID[15:0]}: use (lane << 16) | column " .
            "with lane 0/32/64/96 and column <= 511, e.g. mb_addr => 256 or (32 << 16) | 256" if $column > 511;
        $p->{mb_addr} = ($lane << 16) | $column;
    }
    push @f, "${pre}opcode=OPCODE_G_MBSHIFT";
    push @f, "${pre}wg_cnt=$p->{wg_cnt}"     if defined $p->{wg_cnt};
    push @f, "${pre}group_number=$p->{group_number}" if defined $p->{group_number};
    push @f, "${pre}qppu_id=$p->{qppu_id}"   if defined $p->{qppu_id};
    push @f, "${pre}mb_addr=$p->{mb_addr}"   if defined $p->{mb_addr};
    return @f;
}

sub tembar_fields {
    my ($idx, $p) = @_;
    my @f;
    my $pre = "req${idx}_";
    push @f, "${pre}opcode=OPCODE_G_TEMBAR";
    push @f, "${pre}wg_cnt=$p->{wg_cnt}"     if defined $p->{wg_cnt};
    push @f, "${pre}group_number=$p->{group_number}" if defined $p->{group_number};
    push @f, "${pre}qppu_id=$p->{qppu_id}"   if defined $p->{qppu_id};
    push @f, "${pre}local_bwg_id=$p->{local_bwg_id}" if defined $p->{local_bwg_id};
    push @f, "${pre}mbar_addr=$p->{mbar_addr}" if defined $p->{mbar_addr};
    push @f, "${pre}wg_mask=$p->{wg_mask}"   if defined $p->{wg_mask};
    return @f;
}

# Resolve dmode name to field values
sub resolve_dmode {
    my ($dmode, $p) = @_;
    $p //= {};

    my $dm = $dmode_map{$dmode}
        or die "Unknown dmode: $dmode";

    $p->{kind} //= $dm->{kind};

    my $resolved_m_size;

    if ($p->{kind} == 4 || $p->{kind} == 5) {
        # Legal MX d-modes and raw m_size encoding.
        my %mx_dmode_m_size = (
            'S4x1F' => 1,  # 1WG, M128
            'D2x2F' => 1,  # 2WG dense, M128
            'D4x1F' => 2,  # 2WG, M256
        );

        die "Illegal dmode=$dmode for MX kind=$p->{kind}"
            unless exists $mx_dmode_m_size{$dmode};

        $resolved_m_size = $mx_dmode_m_size{$dmode};
    } else {
        $resolved_m_size = $dm->{m_size};
    }

    $p->{m_size} //= $resolved_m_size;
    $p->{wg_cnt} //= $dm->{wg_cnt};
    $p->{ws}     //= $dm->{ws};
    $p->{sp}     //= $dm->{sp};

    return $p;
}

# Resolve dtype name to kind value
sub resolve_dtype {
    my ($dtype, $p) = @_;
    $p //= {};
    $p->{kind} //= $kind_val{$dtype} // die "Unknown dtype: $dtype";
    return $p;
}

# Resolve M/N to m_size/n_size
sub resolve_M {
    my ($M, $p) = @_;
    $p //= {};

    my $kind = $p->{kind};
    my $encoded;

    if (defined($kind) && ($kind == 4 || $kind == 5)) {
        $encoded = $mx_m_size_val{$M};
        die "Illegal MX M=$M; expected 128 or 256"
            unless defined $encoded;
    } else {
        $encoded = $m_size_val{$M};
        die "Unknown non-MX M=$M"
            unless defined $encoded;
    }

    $p->{m_size} //= $encoded;
    return $p;
}

sub resolve_N {
    my ($N, $p) = @_;
    $p //= {};
    $p->{n_size} //= $n_size_val{$N} // die "Unknown N: $N";
    return $p;
}

# ============================================================
# Base + smoke section
# ============================================================

sub gen_header_and_base {
    print <<'EOF_HEADER';
// ============================================================
// umma_ctrl.tdefGenerated by gen_umma_tdef.pl
// Testplan: latest parameterized UMMA testplan; generated counts are printed below
// ============================================================
module umma_ctrl

//==================== section: base ====================//
section base_test{
    test psc_test
    {
        tc = psc_test
        TB_NAME = ppus_ctrl
        BENCH_PATH = "${AQARCH}/bench/block/ppu/ppus_ctrl"
    }

    // UMMA flow test: enables MMA driver, disables PPU share ctrl
    test psc_umma_flow_test(psc_test)
    {
        tc = psc_umma_test
        ppusctrl_drv_en = 1
        ppusctrl_seq_en = 0
        mma_seq_en = 1
        ppumma_drv_en = 1
        default_enable_ebb = 0
        wg_id_seq = 0
        name_barrier_seq = 16
        sg_size_per_wg_seq = 64
        name_barrier_base_seq = 0
        // GAC local BWG default allocation: every test gets a single
        // local_bwg_id 0 entry so the RTL ls_vbase table always has a live
        // tag to hit (t_*_query_must_hit). instr_num is set far above the
        // largest req_num (999) so every instruction of every test lands
        // inside the quota; when the instruction stream ends before the
        // quota does, the scheduler still appends the release (bus_id=01)
        // right after the last instruction (got_instr == need_instr fires
        // on the actual instruction count, not the quota). ls_vbase 0 on
        // both PPU sides. Tests that want their own streams override
        // these plusargs.
        local_bwg_id_seq = 0
        local_bwg_instr_num = 100000
        ppu0_ls_vbase_seq = 0
        ppu1_ls_vbase_seq = 0
    }

    // Direct-only random defaults; test/req overrides take precedence.
    // These base definitions are not members of a regression group.
    test psc_umma_direct_base(psc_umma_flow_test)
    {
        default_opcode = -1
        default_wg_cnt = -1
        default_ppu_id = -1
        default_qppu_id = -1
        default_group_number = -1
        default_age = -1
        default_a_keep = -1
        default_a_ls_desc = -1
        default_a_neg = -1
        default_a_reuse = -1
        default_a_trans = -1
        default_a_type = -1
        default_acc = -1
        default_aloc = -1
        default_b_buf_sel = -1
        default_b_keep = -1
        default_b_ls_desc = -1
        default_b_neg = -1
        default_b_reuse = -1
        default_b_trans = -1
        default_b_type = -1
        default_bs = -1
        default_bs_type = -1
        default_d_mb_addr = -1
        default_d_type = -1
        default_decompress = -1
        default_dscale = -1
        default_int_clamp = -1
        default_kind = -1
        default_local_bwg_id = -1
        default_ls_desc = -1
        default_m_size = -1
        default_mask_data = -1
        default_mask_en = -1
        default_max_shift = -1
        default_mb_addr = -1
        default_mbar_addr = -1
        default_meta_mb_addr = -1
        default_multicast = -1
        default_n_size = -1
        default_sfa_id = -1
        default_sfa_mb_addr = -1
        default_sfb_id = -1
        default_sfb_mb_addr = -1
        default_shape = -1
        default_sp = -1
        default_sp_sel = -1
        default_wg_mask = -1
        default_ws = -1
        default_alloc_size = -1
        default_mode = -1
        default_align = -1
        default_bwg_id = -1
        default_dest_gr_en = -1
        default_dest_gr_paddr = -1
        default_dest_gp_addr = -1
        default_wr_dec_id = -1
    }

    test psc_umma_ppu1_direct_base(psc_umma_direct_base)
    {
        ppu_id = 1
    }

    // UMMA sanity base: flow test + sanity constraints
    test psc_umma_sanity_base(psc_umma_flow_test)
    {
        enable_sanity_constraint = 1
    }

    // UMMA ppu1 flow test: same as UMMA flow test but drives ppu_id=1.
    // ppu_id is a DUT constant that selects which QPPU pair the B-buffer
    // data targets in D_2x2 mode; it is a no-op for all other d-modes.
    test psc_umma_ppu1_flow_test(psc_umma_flow_test)
    {
        ppu_id = 1
    }

    // UMMA ppu1 sanity base: ppu1 flow test + sanity constraints.
    // Used by the auto-generated ppu1 copies of the sanity tests.
    test psc_umma_ppu1_sanity_base(psc_umma_ppu1_flow_test)
    {
        enable_sanity_constraint = 1
    }

    // UMMA perf-report base test: opens the ppu_mma_perf_report.csv
    // analyzer (+UmmaPerfReport_on=1). Canonical shape: f16 dense (K=16),
    // ws=0, M=256 2WG D-4x1-F, N=16 - the 2WG f16 minimum legal N per
    // ISA-T036 (N=8 is 1WG-only; raised from N=8 by user decision), A
    // from LS, no accumulate, no injected stalls so the measured span
    // reflects the pipeline only.
    test psc_umma_perf_report_base(psc_umma_flow_test)
    {
        UmmaPerfReport_on = 1
        req_num = 1
        req0_opcode = OPCODE_G_UMMA
        req0_wg_cnt = 1
        req0_kind = 0
        req0_m_size = 8
        req0_n_size = 2
        req0_ws = 0
        req0_sp = 0
        req0_aloc = 0
        req0_acc = 0
        req0_group_number = 0
        req0_qppu_id = 0
        req0_d_mb_addr = 0
        req0_mask_en = 0
        src_req_done_latency_cycles = 0
        src_req_stall_resource = 0
    }
}
//==================== end section: base ====================//

EOF_HEADER
}

sub gen_smoke {
    print_section_begin("smoke");

    # TP: Smoke G_LDLSTMB
    emit_test("umma_smoke_ldlstmb_1wg_test", "psc_umma_flow_test", [
        "req_num = 1",
        "req0_opcode=OPCODE_G_LDLSTMB",
        "req0_wg_cnt=0",
        "req0_shape=2",          # 128x128b
        "req0_multicast=0",      # none
        "req0_decompress=0",
    ], "smoke");

    emit_test("umma_smoke_ldlstmb_2wg_test", "psc_umma_flow_test", [
        "req_num = 1",
        "req0_opcode=OPCODE_G_LDLSTMB",
        "req0_wg_cnt=1",
        "req0_shape=2",
        "req0_multicast=0",
        "req0_decompress=0",
    ], "smoke");

    # TP: Smoke G_MBSHIFT
    emit_test("umma_smoke_mbshift_1wg_test", "psc_umma_flow_test", [
        "req_num = 1",
        "req0_opcode=OPCODE_G_MBSHIFT",
        "req0_wg_cnt=0",
    ], "smoke");

    emit_test("umma_smoke_mbshift_2wg_test", "psc_umma_flow_test", [
        "req_num = 1",
        "req0_opcode=OPCODE_G_MBSHIFT",
        "req0_wg_cnt=1",
    ], "smoke");

    # TP: Smoke G_TEMBAR
    emit_test("umma_smoke_tembar_1wg_test", "psc_umma_flow_test", [
        "req_num = 1",
        "req0_opcode=OPCODE_G_TEMBAR",
        "req0_wg_cnt=0",
    ], "smoke");

    emit_test("umma_smoke_tembar_2wg_test", "psc_umma_flow_test", [
        "req_num = 1",
        "req0_opcode=OPCODE_G_TEMBAR",
        "req0_wg_cnt=1",
    ], "smoke");

    # TP: Smoke G_UMMA: LS-A and MB-A for 1WG/2WG.
    for my $src ('lsA', 'mbA') {
        my $aloc = $src eq 'lsA' ? 0 : 1;
        emit_test("umma_smoke_umma_1wg_s4x1f_${src}_test", "psc_umma_flow_test", [
            "req_num = 1",
            umma_fields(0, resolve_dmode('S4x1F', {
                n_size=>4, aloc=>$aloc, acc=>0, sp=>0, bs=>0,
            })),
        ], "smoke");
        emit_test("umma_smoke_umma_2wg_d2x2f_${src}_test", "psc_umma_flow_test", [
            "req_num = 1",
            umma_fields(0, resolve_dmode('D2x2F', {
                n_size=>4, aloc=>$aloc, acc=>0, sp=>0, bs=>0,
            })),
        ], "smoke");
    }

    # TP: dut_dppu_2ppu smoke tests moved to umma_ctrl_top.tdef
    # (gen_umma_ctrl_top_tdef.pl): every dppu mma + 2ppu mma whole-DUT
    # test lives in the umma_ctrl_top domain now.

    print_section_end("smoke");
}

# ============================================================
# Sanity section one representative test per testplan row
# ============================================================

sub gen_sanity {
    print_section_begin("sanity");

    # ISA Decode: G_LDLSTMB simple (1WG, 128x128b)
    emit_test("umma_sanity_ldlstmb_simple_test", undef, [
        "req_num = 1",
        ldlstmb_fields(0, { wg_cnt => 0, shape => 2, multicast => 0, decompress => 0 }),
    ], "sanity");

    # ISA Decode: G_MBSHIFT simple (1WG)
    emit_test("umma_sanity_mbshift_simple_test", undef, [
        "req_num = 1",
        mbshift_fields(0, { wg_cnt => 0 }),
    ], "sanity");

    # ISA Decode: G_TEMBAR simple (1WG)
    emit_test("umma_sanity_tembar_simple_test", undef, [
        "req_num = 1",
        tembar_fields(0, { wg_cnt => 0 }),
    ], "sanity");

    # ISA Decode: G_UMMA Base (1WG S4x1F, 2WG D2x2F)
    emit_test("umma_sanity_umma_base_1wg_s4x1f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
    ], "sanity");

    emit_test("umma_sanity_umma_base_2wg_d2x2f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
    ], "sanity");

    # ISA Decode: G_UMMA.WS (1WG S2x2F, ws=1)
    emit_test("umma_sanity_umma_ws_1wg_s2x2f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, b_buf_sel => 0, max_shift => 0 })),
    ], "sanity");

    # ISA Decode: G_UMMA.SP (1WG S4x1F, 2WG D4x1H)
    emit_test("umma_sanity_umma_sp_1wg_s4x1f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 1, bs => 0 })),
    ], "sanity");

    emit_test("umma_sanity_umma_sp_2wg_d4x1h_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('D4x1H', { n_size => 4, aloc => 0, acc => 0, sp => 1, bs => 0 })),
    ], "sanity");

    # ISA Decode: G_UMMA.BS (1WG S4x1F, 2WG D2x2F, mxf8f6f4)
    emit_test("umma_sanity_umma_bs_1wg_s4x1f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S4x1F', resolve_dtype('mxf8f6f4', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 1 }))),
    ], "sanity");

    emit_test("umma_sanity_umma_bs_2wg_d2x2f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('D2x2F', resolve_dtype('mxf8f6f4', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 1 }))),
    ], "sanity");

    # ISA Decode: G_UMMA.WS.SP (1WG S2x2F)
    emit_test("umma_sanity_umma_ws_sp_1wg_s2x2f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 1, bs => 0, b_buf_sel => 0, max_shift => 0 })),
    ], "sanity");

    # ISA Decode: G_UMMA.SP.BS (1WG S4x1F, 2WG D4x1H, mxf8f6f4)
    emit_test("umma_sanity_umma_sp_bs_1wg_s4x1f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S4x1F', resolve_dtype('mxf8f6f4', { n_size => 4, aloc => 0, acc => 0, sp => 1, bs => 1 }))),
    ], "sanity");

    emit_test("umma_sanity_umma_sp_bs_2wg_d4x1f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('D4x1F', resolve_dtype('mxf8f6f4', { n_size => 4, aloc => 0, acc => 0, sp => 1, bs => 1 }))),
    ], "sanity");

    # MBADDR_OVERLAP_IGNORES_WGCNT_BEGIN: Sanity UMMA -> UMMA
    # MB column dependency is determined by D-MB range overlap only.  wgcnt is
    # deliberately crossed independently and must not suppress the dependency.
    for my $producer_wg (0, 1) {
        for my $consumer_wg (0, 1) {
            my $producer_tag = $producer_wg ? '2wg' : '1wg';
            my $consumer_tag = $consumer_wg ? '2wg' : '1wg';
            my $producer_dm = $producer_wg ? 'D2x2F' : 'S4x1F';
            my $consumer_dm = $consumer_wg ? 'D2x2F' : 'S4x1F';
            emit_test("umma_sanity_dep_umma_umma_mb_overlap_prod${producer_tag}_cons${consumer_tag}_test", undef, [
                "req_num = 2",
                umma_fields(0, resolve_dmode($producer_dm, { n_size=>8, aloc=>0, acc=>1, sp=>0, bs=>0, group_number=>0, qppu_id=>0, d_mb_addr=>256 })),
                umma_fields(1, resolve_dmode($consumer_dm, { n_size=>8, aloc=>0, acc=>1, sp=>0, bs=>0, group_number=>0, qppu_id=>0, d_mb_addr=>256 })),
                "src_req_stall_resource = 2",
                "src_req_done_latency_cycles = 20",
            ], "sanity");
        }
    }
    # MBADDR_OVERLAP_IGNORES_WGCNT_END: Sanity UMMA -> UMMA

    # Dependency: MBSHIFT -> UMMA A RAW (1WG, pending)
    emit_test("umma_sanity_dep_mbshift_umma_a_raw_test", undef, [
        "req_num = 2",
        mbshift_fields(0, { wg_cnt => 0, group_number => 0, qppu_id => 0, mb_addr => 256 }),
        umma_fields(1, resolve_dmode('S4x1F', { n_size => 4, aloc => 1, acc => 0, sp => 0, bs => 0, group_number => 0, qppu_id => 0, a_ls_desc => 256 })),
        "src_req_done_latency_cycles = 0",
        "src_req_stall_resource = 0",
    ], "sanity");

    # Dependency: LDLSTMB -> UMMA MB RAW (1WG, pending)
    emit_test("umma_sanity_dep_ldlstmb_umma_mb_raw_test", undef, [
        "req_num = 2",
        ldlstmb_fields(0, { wg_cnt => 0, group_number => 0, qppu_id => 0, mb_addr => 256, shape => 2, multicast => 0, decompress => 0 }),
        umma_fields(1, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, group_number => 0, qppu_id => 0, b_ls_desc => 256 })),
        "src_req_done_latency_cycles = 0",
        "src_req_stall_resource = 0",
    ], "sanity");

    # MBADDR_OVERLAP_IGNORES_WGCNT_BEGIN: Sanity UMMA -> MBSHIFT
    # Producer and consumer wgcnt are independent; matching MB columns still
    # create a dependency for all four 1WG/2WG endpoint combinations.
    for my $producer_wg (0, 1) {
        for my $consumer_wg (0, 1) {
            my $producer_tag = $producer_wg ? '2wg' : '1wg';
            my $consumer_tag = $consumer_wg ? '2wg' : '1wg';
            my $producer_dm = $producer_wg ? 'D2x2F' : 'S4x1F';
            emit_test("umma_sanity_dep_umma_mbshift_column_overlap_prod${producer_tag}_cons${consumer_tag}_test", undef, [
                "req_num = 2",
                umma_fields(0, resolve_dmode($producer_dm, { n_size=>8, aloc=>0, acc=>0, sp=>0, bs=>0, group_number=>0, qppu_id=>0, d_mb_addr=>256 })),
                mbshift_fields(1, { wg_cnt=>$consumer_wg, group_number=>0, qppu_id=>0, mb_addr=>256 }),
                "src_req_stall_resource = 2",
                "src_req_done_latency_cycles = 20",
            ], "sanity");
        }
    }
    # MBADDR_OVERLAP_IGNORES_WGCNT_END: Sanity UMMA -> MBSHIFT

    # Dependency: MBSHIFT -> LDLSTMB.4x256b (1WG, pending)
    emit_test("umma_sanity_dep_mbshift_ldlstmb_4x256b_test", undef, [
        "req_num = 3",
        mbshift_fields(0, { wg_cnt => 0, group_number => 0, qppu_id => 0, mb_addr => 256 }),
        ldlstmb_fields(1, { wg_cnt => 0, group_number => 0, qppu_id => 0, mb_addr => 256, shape => 1 }),  # 4x256b, blocking
        ldlstmb_fields(2, { wg_cnt => 0, group_number => 0, qppu_id => 1, mb_addr => 256, shape => 2 }),  # non-blocking
        "src_req_done_latency_cycles = 0",
        "src_req_stall_resource = 0",
    ], "sanity");

    # LDLSTMB shape split (128x256b, 1WG)
    emit_test("umma_sanity_ldlstmb_shape_128x256b_1wg_test", undef, [
        "req_num = 1",
        ldlstmb_fields(0, { wg_cnt => 0, shape => 0, multicast => 0, decompress => 0 }),
    ], "sanity");

    # LDLSTMB multicast (64x128b, 2x2_02_13, 1WG)
    emit_test("umma_sanity_ldlstmb_multicast_64x128b_2x2_02_13_test", undef, [
        "req_num = 1",
        ldlstmb_fields(0, { wg_cnt => 0, shape => 3, multicast => 1, decompress => 0 }),
    ], "sanity");

    # LDLSTMB credit FIFO (1WG, 128x128b)
    emit_test("umma_sanity_ldlstmb_credit_fifo_test", undef, [
        "req_num = 4",
        ldlstmb_fields(0, { wg_cnt => 0, shape => 2, multicast => 0, decompress => 0 }),
        ldlstmb_fields(1, { wg_cnt => 0, shape => 2, multicast => 0, decompress => 0 }),
        ldlstmb_fields(2, { wg_cnt => 0, shape => 2, multicast => 0, decompress => 0 }),
        ldlstmb_fields(3, { wg_cnt => 0, shape => 2, multicast => 0, decompress => 0 }),
        "TrRam_throttle_cycle = 100",
    ], "sanity");

    # MBSHIFT request/done (1WG)
    emit_test("umma_sanity_mbshift_req_done_1wg_test", undef, [
        "req_num = 1",
        mbshift_fields(0, { wg_cnt => 0 }),
        "src_req_done_latency_cycles = 0",
    ], "sanity");

    # UMMA instruction table full (4 instructions, 3 entries)
    emit_test("umma_sanity_inst_table_full_test", undef, [
        "req_num = 4",
        umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(1, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(2, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(3, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
    ], "sanity");

    # UMMA Matrix A source (LS, f16, S1x4F)
    emit_test("umma_sanity_matrix_a_ls_s1x4f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S1x4F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
    ], "sanity");

    # UMMA A/Meta/SFA reuse (hit case)
    emit_test("umma_sanity_a_keep_reuse_hit_test", undef, [
        "req_num = 2",
        umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, a_keep => 1 })),
        umma_fields(1, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, a_reuse => 1, a_keep => 1 })),
    ], "sanity");

    # UMMA SFB column resource (S4x1F, bs=on)
    emit_test("umma_sanity_sfb_release_s4x1f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S4x1F', resolve_dtype('mxf8f6f4', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 1 }))),
    ], "sanity");

    # UMMA Matrix B request order (S1x4F, f16, N=32)
    emit_test("umma_sanity_b_request_order_s1x4f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S1x4F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
    ], "sanity");

    # Center B Buffer remote (D2x2F, 2WG)
    emit_test("umma_sanity_center_b_remote_d2x2f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('D2x2F', { n_size => 16, aloc => 0, acc => 0, sp => 0, bs => 0 })),
    ], "sanity");

    # UOP issue gate (S4x1F)
    emit_test("umma_sanity_uop_gate_s4x1f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S4x1F', { n_size => 8, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        "TrRam_throttle_cycle = 3",
    ], "sanity");

    # UOP N/8 sequence (S1x4F, minimum legal N=64)
    emit_test("umma_sanity_uop_n64_s1x4f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S1x4F', { n_size => 8, aloc => 0, acc => 0, sp => 0, bs => 0 })),
    ], "sanity");

    # UOP S-2x2-F sequence
    emit_test("umma_sanity_uop_s2x2f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, b_buf_sel => 0, max_shift => 0 })),
    ], "sanity");

    # UOP D-2x2-F 2WG
    emit_test("umma_sanity_uop_d2x2f_2wg_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('D2x2F', { n_size => 16, aloc => 0, acc => 0, sp => 0, bs => 0 })),
    ], "sanity");

    # TEMBAR async gating (1WG, UMMA prefix)
    emit_test("umma_sanity_tembar_async_umma_prefix_test", undef, [
        "req_num = 2",
        umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        tembar_fields(1, { wg_cnt => 0 }),
    ], "sanity");

    # TEMBAR 1WG/2WG independence
    emit_test("umma_sanity_tembar_wgcnt_independence_test", undef, [
        "req_num = 4",
        umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        tembar_fields(1, { wg_cnt => 0 }),
        umma_fields(2, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        tembar_fields(3, { wg_cnt => 1 }),
    ], "sanity");

    # LDLSTMB QPPU not-taken representative profile
    emit_test("umma_sanity_ldlstmb_qppu_not_taken_test", undef, [
        "req_num = 2",
        ldlstmb_fields(0, { wg_cnt => 0, shape => 0, multicast => 0, decompress => 0 }),
        ldlstmb_fields(1, { wg_cnt => 0, shape => 0, multicast => 0, decompress => 0 }),
        "src_req_done_latency_cycles = 0",
        "src_req_stall_resource = 0",
    ], "sanity");

    # LDLSTMB CBData credit hold representative profile
    emit_test("umma_sanity_ldlstmb_cbdata_credit_hold_test", undef, [
        "req_num = 3",
        ldlstmb_fields(0, { wg_cnt => 0, shape => 0, multicast => 0, decompress => 0 }),
        ldlstmb_fields(1, { wg_cnt => 0, shape => 0, multicast => 0, decompress => 0 }),
        ldlstmb_fields(2, { wg_cnt => 0, shape => 0, multicast => 0, decompress => 0 }),
        "src_req_done_latency_cycles = 0",
        "src_req_stall_resource = 0",
    ], "sanity");

    # Matrix B ring allocation and laneRefCnt representative profile
    emit_test("umma_sanity_b_ring_lanerefcnt_test", undef, [
        "req_num = 4",
        umma_fields(0, resolve_dmode('S1x4F', { n_size => 4, aloc => 0, acc => 0, bs => 0, b_buf_sel => 0 })),
        umma_fields(1, resolve_dmode('S1x4F', { n_size => 4, aloc => 0, acc => 0, bs => 0, b_buf_sel => 0 })),
        umma_fields(2, resolve_dmode('S1x4F', { n_size => 4, aloc => 0, acc => 0, bs => 0, b_buf_sel => 0 })),
        umma_fields(3, resolve_dmode('S1x4F', { n_size => 4, aloc => 0, acc => 0, bs => 0, b_buf_sel => 0 })),
        "src_req_done_latency_cycles = 0",
        "src_req_stall_resource = 0",
    ], "sanity");

    # Matrix B keep/reuse with one intervening instruction
    emit_test("umma_sanity_b_keep_reuse_intervening_test", undef, [
        "req_num = 3",
        umma_fields(0, resolve_dmode('S2x2F', { n_size => 4, aloc => 0, acc => 0, bs => 0, b_keep => 1, b_buf_sel => 0 })),
        umma_fields(1, resolve_dmode('S2x2F', { n_size => 4, aloc => 0, acc => 0, bs => 0, b_keep => 1, b_buf_sel => 1 })),
        umma_fields(2, resolve_dmode('S2x2F', { n_size => 4, aloc => 0, acc => 0, bs => 0, b_keep => 1, b_reuse => 1, b_buf_sel => 0 })),
        "src_req_done_latency_cycles = 0",
        "src_req_stall_resource = 0",
    ], "sanity");

    # Matrix B maxShift representative shifted reuse
    # columnShift lives in mask_data[61:56] (RTL: umma_instr_column_shift =
    # ws ? mask_data[61:56] : 0). A raw 1/2/3 would land in start_offset[7:0]
    # instead, so the intended columnShift value must be shifted into place.
    # cmask_shift_desc() also sets the non_zero_mask bit [39]: with mask_en=1
    # and bit39=0 the RTL generates an all-zero cmask and nothing is verified.
    emit_test("umma_sanity_b_maxshift_shifted_reuse_test", undef, [
        "req_num = 2",
        umma_fields(0, resolve_dmode('S1x4F', { n_size => 4, aloc => 0, acc => 0, bs => 0, b_keep => 1, b_buf_sel => 0, max_shift => 1 })),
        umma_fields(1, resolve_dmode('S1x4F', { n_size => 4, aloc => 0, acc => 0, bs => 0, b_keep => 1, b_reuse => 1, b_buf_sel => 0, max_shift => 1, mask_en => 1, mask_data => cmask_shift_desc(1) })),
        "src_req_done_latency_cycles = 0",
        "src_req_stall_resource = 0",
    ], "sanity");

    # UOP d-mode sequence representative profile
    emit_test("umma_sanity_uop_dmode_sequence_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S4x1H', { n_size => 1, aloc => 0, acc => 0, bs => 0 })),
        "src_req_done_latency_cycles = 0",
        "src_req_stall_resource = 0",
    ], "sanity");

    # TEMBAR 2WG direct/local completion representative profile
    emit_test("umma_sanity_tembar_2wg_local_test", undef, [
        "req_num = 2",
        umma_fields(0, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, bs => 0 })),
        tembar_fields(1, { wg_cnt => 1 }),
        "src_req_done_latency_cycles = 0",
        "src_req_stall_resource = 0",
    ], "sanity");

    # Pipeline 1WG cross-stage
    emit_test("umma_sanity_pipeline_1wg_cross_stage_test", undef, [
        "req_num = 4",
        umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(1, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(2, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(3, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
    ], "sanity");


    # ---- Concrete coverage for previously plan-only Sanity categories ----
    emit_test("umma_sanity_ldlstmb_instruction_ctrl_shape_split_ls_request_and_mb_target_mapping_test", undef, [
        "req_num = 5",
        ldlstmb_fields(0, { wg_cnt=>0, group_number=>0, qppu_id=>0, mb_addr=>256, shape=>0, multicast=>0, decompress=>0 }),
        ldlstmb_fields(1, { wg_cnt=>1, group_number=>1, qppu_id=>1, mb_addr=>0, shape=>4, multicast=>3, decompress=>0 }),
        ldlstmb_fields(2, { wg_cnt=>1, group_number=>1, qppu_id=>1, mb_addr=>127, shape=>1, multicast=>0, decompress=>0 }),
        ldlstmb_fields(3, { wg_cnt=>1, group_number=>1, qppu_id=>1, mb_addr=>63, shape=>2, multicast=>0, decompress=>0 }),
        ldlstmb_fields(4, { wg_cnt=>1, group_number=>1, qppu_id=>1, mb_addr=>511, shape=>3, multicast=>1, decompress=>0 }),
    ], "sanity");
    emit_test("umma_sanity_mbshift_stress_test", undef, [
        "req_num = 8",
        mbshift_fields(0, { wg_cnt=>0, group_number=>0, qppu_id=>0, mb_addr=>256 }),
        mbshift_fields(1, { wg_cnt=>1, group_number=>1, qppu_id=>1, mb_addr=>504 }),
        mbshift_fields(2, { wg_cnt=>0, group_number=>0, qppu_id=>0, mb_addr=>256 }),
        mbshift_fields(3, { wg_cnt=>1, group_number=>1, qppu_id=>1, mb_addr=>504 }),
        mbshift_fields(4, { wg_cnt=>0, group_number=>0, qppu_id=>0, mb_addr=>256 }),
        mbshift_fields(5, { wg_cnt=>1, group_number=>1, qppu_id=>1, mb_addr=>504 }),
        mbshift_fields(6, { wg_cnt=>0, group_number=>0, qppu_id=>0, mb_addr=>256 }),
        mbshift_fields(7, { wg_cnt=>1, group_number=>1, qppu_id=>1, mb_addr=>504 }),
    ], "sanity");
    emit_test("umma_sanity_umma_source_read_ctrl_a_meta_sfa_set_state_and_multi_instruction_reuse_test", undef, [
        "req_num = 3",
        umma_fields(0, resolve_dmode('S4x1H', { n_size=>4, aloc=>1, acc=>0, sp=>1, bs=>1, qppu_id=>0, group_number=>0, a_keep=>1, meta_mb_addr=>256, sfa_mb_addr=>320 })),
        umma_fields(1, resolve_dmode('S4x1F', { n_size=>4, aloc=>1, acc=>0, sp=>0, bs=>0, qppu_id=>1, group_number=>1, a_ls_desc=>128, d_mb_addr=>2048 })),
        umma_fields(2, resolve_dmode('S4x1H', { n_size=>4, aloc=>1, acc=>0, sp=>1, bs=>1, qppu_id=>0, group_number=>0, a_reuse=>1, meta_mb_addr=>256, sfa_mb_addr=>320 })),
    ], "sanity");
    emit_test("umma_sanity_uop_issue_ctrl_minimum_n_sequence_test", undef, [
        "req_num = 2",
        # Minimum legal N: 1WG N=8, 2WG N=16.
        umma_fields(0, resolve_dmode('S4x1F', { n_size=>1, aloc=>0, acc=>0, sp=>0, bs=>0 })),
        umma_fields(1, resolve_dmode('D2x2F', { n_size=>2, aloc=>0, acc=>0, sp=>0, bs=>0 })),
    ], "sanity");
    emit_test("umma_sanity_uop_issue_ctrl_s_2x2_f_sequence_test", undef, [
        "req_num = 3",
        # Legal WS sequence: N={64,128,256}.
        umma_fields(0, resolve_dmode('S2x2F', { n_size=>8,  aloc=>0, acc=>0, sp=>0, bs=>0, b_buf_sel=>0 })),
        umma_fields(1, resolve_dmode('S2x2F', { n_size=>16, aloc=>0, acc=>0, sp=>0, bs=>0, b_buf_sel=>1 })),
        umma_fields(2, resolve_dmode('S2x2F', { n_size=>32, aloc=>0, acc=>0, sp=>0, bs=>0, b_buf_sel=>2 })),
    ], "sanity");

    print_section_end("sanity");
}

# ============================================================
# Directed section parameterized tests from testplan
# ============================================================

sub gen_directed {
    print_section_begin("directed");
# Matrix-A shared request path:
# req2 MB request must wait until req0 LS request completes.
emit_test(
    "umma_directed_matrix_a_ls_ls_mb_wait_first_ls_done_test",
    undef,
    [
        "req_num = 3",

        # req0: A from LS; deliberately keep its A request pending.
        umma_fields(
            0,
            resolve_dmode(
                'S4x1F',
                {
                    n_size      => 4,
                    aloc        => 0,  # LS
                    acc         => 0,
                    sp          => 0,
                    bs          => 0,
                    qppu_id     => 0,
                    group_number => 0,
                    d_mb_addr   => 0,
                }
            )
        ),

        # req1: A from LS.
        umma_fields(
            1,
            resolve_dmode(
                'S4x1F',
                {
                    n_size      => 4,
                    aloc        => 0,  # LS
                    acc         => 0,
                    sp          => 0,
                    bs          => 0,
                    qppu_id     => 0,
                    group_number => 0,
                    d_mb_addr   => 64,
                }
            )
        ),

        # req2: A from MB; must not send its A read request
        # before req0 LS request completes.
        umma_fields(
            2,
            resolve_dmode(
                'S4x1F',
                {
                    n_size      => 4,
                    aloc        => 1,  # MB
                    acc         => 0,
                    sp          => 0,
                    bs          => 0,
                    qppu_id     => 0,
                    group_number => 0,
                    d_mb_addr   => 128,
                }
            )
        ),

        "instr_gap_cycle = 0",

        # Stall/delay the A source request completion.
        "src_req_stall_resource = 1",
        "src_req_done_latency_cycles = 20",
    ],
    "directed"
);
    # ---- ISA Decode: Simple opcode paths (TP_001-009) ----
    # G_LDLSTMB 1WG/2WG
    for my $wg (0, 1) {
        my $wglabel = $wg == 0 ? "1wg" : "2wg";
        emit_test("umma_directed_ldlstmb_simple_${wglabel}_test", undef, [
            "req_num = 1",
            ldlstmb_fields(0, { wg_cnt => $wg, shape => 2, multicast => 0, decompress => 0 }),
        ], "directed");
    }

    # G_MBSHIFT 1WG/2WG
    for my $wg (0, 1) {
        my $wglabel = $wg == 0 ? "1wg" : "2wg";
        emit_test("umma_directed_mbshift_simple_${wglabel}_test", undef, [
            "req_num = 1",
            mbshift_fields(0, { wg_cnt => $wg }),
        ], "directed");
    }

    # G_TEMBAR 1WG/2WG
    for my $wg (0, 1) {
        my $wglabel = $wg == 0 ? "1wg" : "2wg";
        emit_test("umma_directed_tembar_simple_${wglabel}_test", undef, [
            "req_num = 1",
            tembar_fields(0, { wg_cnt => $wg }),
        ], "directed");
    }

    # G_UMMA Base: 1WG S4x1F + 2WG D2x2F
    emit_test("umma_directed_umma_base_1wg_s4x1f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
    ], "directed");
    emit_test("umma_directed_umma_base_2wg_d2x2f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
    ], "directed");

    # G_UMMA.WS: 1WG S2x2F
    emit_test("umma_directed_umma_ws_1wg_s2x2f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, b_buf_sel => 0, a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0, max_shift => 0 })),
    ], "directed");

    # G_UMMA.SP: 1WG S4x1F + 2WG D4x1H
    emit_test("umma_directed_umma_sp_1wg_s4x1f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 1, bs => 0 })),
    ], "directed");
    emit_test("umma_directed_umma_sp_2wg_d4x1h_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('D4x1H', { n_size => 4, aloc => 0, acc => 0, sp => 1, bs => 0 })),
    ], "directed");

    # G_UMMA.BS: 1WG S4x1F + 2WG D2x2F (mxf8f6f4)
    emit_test("umma_directed_umma_bs_1wg_s4x1f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S4x1F', resolve_dtype('mxf8f6f4', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 1 }))),
    ], "directed");
    emit_test("umma_directed_umma_bs_2wg_d2x2f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('D2x2F', resolve_dtype('mxf8f6f4', { n_size => 30, aloc => 0, acc => 0, sp => 0, bs => 1 }))),
    ], "directed");

    # Combined mode paths required by the testplan.
    emit_test("umma_directed_umma_ws_sp_1wg_s2x2f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 1, bs => 0, b_buf_sel => 0, max_shift => 0 })),
    ], "directed");
    emit_test("umma_directed_umma_sp_bs_1wg_s4x1f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S4x1F', resolve_dtype('mxf8f6f4', { n_size => 4, aloc => 0, acc => 0, sp => 1, bs => 1 }))),
    ], "directed");
    emit_test("umma_directed_umma_sp_bs_2wg_d4x1f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('D4x1F', resolve_dtype('mxf8f6f4', { n_size => 4, aloc => 0, acc => 0, sp => 1, bs => 1 }))),
    ], "directed");

    # ---- ISA Decode: Geometry sweep (TP_014) ----
    # All 7 d_modes x the complete legal N encoding sweep.
    for my $dm (sort keys %dmode_map) {
        my @legal_N = $dmode_map{$dm}->{wg_cnt} == 1 ? (16, 32, 64, 128, 256)
                    : $dmode_map{$dm}->{ws} == 1 ? (64, 128, 256)
                    : (8, 16, 32, 64, 128, 256);
        for my $N (@legal_N) {
            my $dm_lc = lc($dm);
            my $ns = $n_size_val{$N};
            emit_test("umma_directed_geometry_${dm_lc}_n${N}_test", undef, [
                "req_num = 1",
                umma_fields(0, resolve_dmode($dm, { n_size => $ns, aloc => 0, acc => 0, bs => 0 })),
            ], "directed");
        }
    }

    # ---- ISA Decode: Data type sweep (TP_015) ----
    for my $dt (sort { $kind_val{$a} <=> $kind_val{$b} } keys %kind_val) {
        my $p = resolve_dtype($dt, {});
        $p = resolve_dmode('S4x1F', $p);
        $p->{n_size} = 4;
        $p->{aloc} = 0; $p->{acc} = 0; $p->{sp} = 0;
        # Block-scale kinds require BS; non-block-scale kinds keep BS disabled.
        $p->{bs} = ($dt eq 'mxf8f6f4' || $dt eq 'mxf4') ? 1 : 0;
        emit_test("umma_directed_dtype_${dt}_s4x1f_test", undef, [
            "req_num = 1", umma_fields(0, $p),
        ], "directed");
    }

    # ---- ISA Decode: Source control sweep (TP_016) ----
    for my $aloc (0, 1) {
        for my $at (0, 1) {
            for my $bt (0, 1) {
                my $al = $aloc == 0 ? "ls" : "mb";
                my $tag = "aloc${al}_atrans${at}_btrans${bt}";
                emit_test("umma_directed_src_ctrl_${tag}_test", undef, [
                    "req_num = 1",
                    umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => $aloc, acc => 0, sp => 0, bs => 0, a_trans => $at, b_trans => $bt })),
                ], "directed");
            }
        }
    }

    # ---- ISA Decode: Kind x transpose cross sweep (TP_016b) ----
    # TP_016b: 62 (kind, B type, B transpose, sparse) tuples plus
    # 10 dense off-diagonal transpose pairs for the original kind cross.
    # Match A and B formats so both A transpose values occur per type.
    {
        my @kf;
        my $idx = 0;
        my @formats = ([0,1], [2], [0,1], [0,1,3,4,5], [0,1,3,4,5], [1]);
        for my $dt (sort { $kind_val{$a} <=> $kind_val{$b} } keys %kind_val) {
            my $k = $kind_val{$dt};
            my $types = $formats[$k] or die "Unknown transpose kind $dt";
            my @trans = $k == 5 ? (0) : (0,1);
            for my $type (@$types) {
                for my $sp (0,1) {
                    for my $bt (@trans) {
                        my @a_trans = ($bt);
                        push @a_trans, 1 - $bt if !$sp && $type == $types->[0] && $k != 5;
                        for my $at (@a_trans) {
                            # S4x1F supports both SP values. N=32 satisfies
                            # transpose alignment. Leave LS descriptors and
                            # B decompression to the transaction constraints.
                            my $p = resolve_dmode('S4x1F', resolve_dtype($dt, {
                                n_size => 4, sp => $sp, aloc => 0, acc => 0,
                                bs => $k >= 4 ? $k - 3 : 0,
                                a_type => $type, b_type => $type,
                                d_type => $k == 0 ? 0 : $k == 2 ? 2 : 1,
                                a_trans => $at, b_trans => $bt,
                                a_reuse => 0, b_reuse => 0,
                                qppu_id => $idx % 4, group_number => $idx % 2,
                                d_mb_addr => (256 + 64 * $idx) % 512,
                            }));
                            push @kf, umma_fields($idx++, $p);
                        }
                    }
                }
            }
        }
        die "Unexpected TP_016b request count $idx" unless $idx == 72;
        emit_test("umma_directed_kind_trans_cross_test", undef, [
            "req_num = $idx", @kf,
        ], "directed");
    }

    # ---- ISA Decode: WS fields sweep (TP_017) ----
    for my $b_sel (0..3) {
        for my $ms (0, 8, 16, 32) {
            emit_test("umma_directed_ws_fields_bsel${b_sel}_maxshift${ms}_test", undef, [
                "req_num = 1",
                umma_fields(0, resolve_dmode('S2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, b_buf_sel => $b_sel, b_keep => 1, b_reuse => 0, a_keep => 0, a_reuse => 0, max_shift => $ms })),
            ], "directed");
        }
    }

    # ---- ISA Decode: SP/BS control sweep (TP_018) ----
    # Legal (d-mode, sp, bs, kind) matrix:
    #   non-MX (kind 0..3): bs MUST be 0 (c_umma_block_scale_kind)
    #   mxf8f6f4 (kind 4):  bs MUST be 1
    #   mxf4     (kind 5):  bs MUST be 2 or 3 (2xbs / 4xbs)
    #   MX kinds only exist on the 3 MX-capable d-modes:
    #     1WG  M=128 -> S4x1F; 2WG dense M=128 -> D2x2F; 2WG M=256 -> D4x1F
    #     (2WG sparse forces M=256 -> D4x1F only, per c_umma_mx_shape)
    #   sp is free except D2x2F/D4x1H (sp=0 / sp=1 respectively are what
    #   define those d-modes).
    # The original S4x1F x sp{0,1} x bs{0,1} x N sweep is kept for selector
    # compatibility; the legal-matrix additions below close the remaining
    # holes: mxf8f6f4 1xbs, mxf4 2xbs and 4xbs on every capable d-mode, and
    # sp{0,1} x non-MX kinds on the 1WG/2WG non-half d-modes.
    for my $sp (0, 1) {
        for my $bs (0, 1) {
            for my $N (32, 64, 128, 256) {
                my $ns = $n_size_val{$N};
                my $tag = "sp${sp}_bs${bs}_n${N}";
                my $dtype = $bs ? 'mxf8f6f4' : 'f16';
                emit_test("umma_directed_sp_bs_ctrl_${tag}_test", undef, [
                    "req_num = 1",
                    umma_fields(0, resolve_dmode('S4x1F', resolve_dtype($dtype, { n_size => $ns, aloc => 0, acc => 0, sp => $sp, bs => $bs }))),
                ], "directed");
            }
        }
    }

    # Legal-matrix closure: (d-mode, sp, bs, kind) tuples not covered by the
    # legacy sweep above. One request per legal tuple, named
    # umma_directed_sp_bs_matrix_<dmode>_sp<sp>_bs<bs>_<kind>_test.
    {
        my @matrix_profiles = (
            # (dmode, sp, bs, kind_name, n_size)
            # --- non-MX kinds (bs=0) on every d-mode x sp ---
            ['S4x1F', 0, 0, 'f16'],      ['S4x1F', 0, 0, 'tf32'],
            ['S4x1F', 0, 0, 'i8'],       ['S4x1F', 0, 0, 'f8f6f4'],
            ['S4x1F', 1, 0, 'f16'],      ['S4x1F', 1, 0, 'tf32'],
            ['S4x1F', 1, 0, 'i8'],       ['S4x1F', 1, 0, 'f8f6f4'],
            ['S1x4F', 0, 0, 'f16'],      ['S1x4F', 0, 0, 'tf32'],
            ['S1x4F', 0, 0, 'i8'],       ['S1x4F', 0, 0, 'f8f6f4'],
            ['S1x4F', 1, 0, 'f16'],      ['S1x4F', 1, 0, 'tf32'],
            ['S1x4F', 1, 0, 'i8'],       ['S1x4F', 1, 0, 'f8f6f4'],
            ['S2x2F', 0, 0, 'f16'],      ['S2x2F', 0, 0, 'tf32'],
            ['S2x2F', 0, 0, 'i8'],       ['S2x2F', 0, 0, 'f8f6f4'],
            ['S2x2F', 1, 0, 'f16'],      ['S2x2F', 1, 0, 'tf32'],
            ['S2x2F', 1, 0, 'i8'],       ['S2x2F', 1, 0, 'f8f6f4'],
            ['S4x1H', 0, 0, 'f16'],      ['S4x1H', 0, 0, 'tf32'],
            ['S4x1H', 0, 0, 'i8'],       ['S4x1H', 0, 0, 'f8f6f4'],
            ['S4x1H', 1, 0, 'f16'],      ['S4x1H', 1, 0, 'tf32'],
            ['S4x1H', 1, 0, 'i8'],       ['S4x1H', 1, 0, 'f8f6f4'],
            ['D2x2F', 0, 0, 'f16'],      ['D2x2F', 0, 0, 'tf32'],
            ['D2x2F', 0, 0, 'i8'],       ['D2x2F', 0, 0, 'f8f6f4'],
            ['D4x1H', 1, 0, 'f16'],      ['D4x1H', 1, 0, 'tf32'],
            ['D4x1H', 1, 0, 'i8'],       ['D4x1H', 1, 0, 'f8f6f4'],
            ['D4x1F', 0, 0, 'f16'],      ['D4x1F', 0, 0, 'tf32'],
            ['D4x1F', 0, 0, 'i8'],       ['D4x1F', 0, 0, 'f8f6f4'],
            ['D4x1F', 1, 0, 'f16'],      ['D4x1F', 1, 0, 'tf32'],
            ['D4x1F', 1, 0, 'i8'],       ['D4x1F', 1, 0, 'f8f6f4'],
            # --- mxf8f6f4 (kind 4, bs=1) on every MX-capable d-mode x sp ---
            ['S4x1F', 0, 1, 'mxf8f6f4'], ['S4x1F', 1, 1, 'mxf8f6f4'],
            ['D2x2F', 0, 1, 'mxf8f6f4'],
            ['D4x1F', 0, 1, 'mxf8f6f4'], ['D4x1F', 1, 1, 'mxf8f6f4'],
            # --- mxf4 (kind 5, bs=2 / bs=3 = 4xbs) on every capable d-mode ---
            ['S4x1F', 0, 2, 'mxf4'], ['S4x1F', 1, 2, 'mxf4'],
            ['S4x1F', 0, 3, 'mxf4'], ['S4x1F', 1, 3, 'mxf4'],
            ['D2x2F', 0, 2, 'mxf4'], ['D2x2F', 0, 3, 'mxf4'],
            ['D4x1F', 0, 2, 'mxf4'], ['D4x1F', 1, 2, 'mxf4'],
            ['D4x1F', 0, 3, 'mxf4'], ['D4x1F', 1, 3, 'mxf4'],
        );
        for my $prof (@matrix_profiles) {
            my ($dm, $sp, $bs, $dtype) = @$prof;
            # N=64 (n_size=8) is legal for every (d-mode, kind, sp) here:
            # 1WG ws=1 dense/sparse n_size in {8,16,32}/{8,16}; 2WG even 2..32;
            # MX 1WG 1..32; MX 2WG even 2..32.
            my $p = { n_size => 8, aloc => 0, acc => 0, sp => $sp, bs => $bs };
            my $t = "umma_directed_sp_bs_matrix_" . lc($dm) . "_sp${sp}_bs${bs}_${dtype}_test";
            emit_test($t, undef, [
                "req_num = 1",
                umma_fields(0, resolve_dmode($dm, resolve_dtype($dtype, $p))),
            ], "directed");
        }
    }

    # ---- ISA Matrix-shape correction edge profiles ----
    # i8 1WG transposeB values previously omitted by the old constraint.
    for my $N (144, 176, 208, 240) {
        my $ns = int($N / 8);
        emit_test("umma_directed_isa_shape_i8_1wg_transpose_n${N}_test", undef, [
            "req_num = 1",
            umma_fields(0, resolve_dmode('S4x1F', resolve_dtype('i8', {
                n_size=>$ns, aloc=>0, acc=>0, sp=>0, bs=>0, b_trans=>1,
            }))),
        ], "directed");
    }

    # WS dense permits N=256; WS sparse stops at N=128.
    emit_test("umma_directed_isa_shape_i8_1wg_ws_dense_n256_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S4x1F', resolve_dtype('i8', {
            n_size=>32, ws=>1, aloc=>0, acc=>0, sp=>0, bs=>0,
        }))),
    ], "directed");
    emit_test("umma_directed_isa_shape_f16_1wg_ws_sparse_n128_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S4x1F', resolve_dtype('f16', {
            n_size=>16, ws=>1, aloc=>0, acc=>0, sp=>1, bs=>0,
        }))),
    ], "directed");

    # MX 2WG sparse is legal only at M=256.
    emit_test("umma_directed_isa_shape_mxf8f6f4_2wg_sparse_m256_n16_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('D4x1F', resolve_dtype('mxf8f6f4', {
            n_size=>2, aloc=>0, acc=>0, sp=>1, bs=>1,
        }))),
    ], "directed");
    emit_test("umma_directed_isa_shape_mxf4_2wg_sparse_m256_n16_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('D4x1F', resolve_dtype('mxf4', {
            n_size=>2, aloc=>0, acc=>0, sp=>1, bs=>2,
        }))),
    ], "directed");

    # ---- Per-kind legal N value closure ----
    # One directed profile is added for every kind/N pair that was absent from
    # the previous suite.  Together with the existing tests, every legal N
    # value for every kind appears at least once.
    my %missing_kind_n = (
        f16 => [24,40,48,56,72,80,88,96,104,112,120,136,144,152,160,168,176,184,192,200,208,216,224,232,240,248],
        tf32 => [8,16,24,40,48,56,72,80,88,96,104,112,120,128,136,144,152,160,168,176,184,192,200,208,216,224,232,240,248,256],
        i8 => [8,16,24,48,80,96,112,128,160,192,224],
        f8f6f4 => [8,16,24,40,48,56,72,80,88,96,104,112,120,128,136,144,152,160,168,176,184,192,200,208,216,224,232,240,248,256],
        mxf8f6f4 => [8,24,40,48,56,72,80,88,96,104,112,120,136,144,152,160,168,176,184,192,200,208,216,224,232,240,248],
        mxf4 => [8,24,40,48,56,64,72,80,88,96,104,112,120,128,136,144,152,160,168,176,184,192,200,208,216,224,232,240,248,256],
    );
    for my $dt (qw(f16 tf32 i8 f8f6f4 mxf8f6f4 mxf4)) {
        for my $N (@{$missing_kind_n{$dt}}) {
            my $dm = 'S4x1F';
            my $p = {
                n_size => int($N / 8), aloc => 0, acc => 0,
                sp => 0, bs => ($dt eq 'mxf8f6f4' ? 1 : $dt eq 'mxf4' ? 2 : 0),
            };

            # Cover laneID={0,16} explicitly in both half-utilization d-modes.
            if ($dt eq 'f16' && ($N == 24 || $N == 40)) {
                $dm = 'S4x1H';
                $p->{d_mb_addr} = $N == 24 ? (16 << 16) : 0;
            }
            if ($dt eq 'tf32' && ($N == 16 || $N == 48)) {
                $dm = 'D4x1H';
                $p->{sp} = 1;
                $p->{d_mb_addr} = $N == 16 ? (16 << 16) : 0;
                $p->{meta_mb_addr} = $N == 16 ? ((16 << 16) | 128) : 128;
            }

            # Fill the previously uncovered 1WG WS+sparse kind/mode pairs.
            if (($dt eq 'tf32' || $dt eq 'i8' || $dt eq 'f8f6f4') && $N == 128) {
                $p->{ws} = 1;
                $p->{sp} = 1;
            }
            if ($dt eq 'mxf4' && $N == 64) {
                $p->{sp} = 1;
            }

            # Use all newly added legal i8 transpose values when possible.
            if ($dt eq 'i8') {
                $p->{b_trans} = ($N % 16 == 0) ? 1 : 0;
            }

            # Cover mxf4 4x block scaling without adding another profile.
            if ($dt eq 'mxf4' && $N == 256) {
                $p->{bs} = 3;
            }

            emit_test("umma_directed_kind_n_value_${dt}_n${N}_test", undef, [
                "req_num = 1",
                umma_fields(0, resolve_dmode($dm, resolve_dtype($dt, $p))),
            ], "directed");
        }
    }

    # ---- Dependency: UMMA -> UMMA D-MB column overlap (TP_019) ----
    # MBADDR_OVERLAP_IGNORES_WGCNT_BEGIN: Directed UMMA -> UMMA
    # Producer D range is [256,320). With n_size=8, the consumer ranges are:
    # same=[256,320), partial_overlap=[264,328), disjoint=[320,384).
    # All producer/consumer wgcnt combinations are crossed.  Dependency outcome
    # is based on MB address overlap, not wgcnt.
    for my $producer_wg (0, 1) {
        for my $consumer_wg (0, 1) {
            for my $d_rel ('same', 'partial_overlap', 'disjoint') {
                my $producer_tag = $producer_wg ? '2wg' : '1wg';
                my $consumer_tag = $consumer_wg ? '2wg' : '1wg';
                my $producer_dm = $producer_wg ? 'D2x2F' : 'S4x1F';
                my $consumer_dm = $consumer_wg ? 'D2x2F' : 'S4x1F';
                my $consumer_d = $d_rel eq 'same' ? 256
                               : $d_rel eq 'partial_overlap' ? 264
                               : 320;
                emit_test("umma_directed_dep_umma_umma_prod${producer_tag}_cons${consumer_tag}_${d_rel}_stall_b_test", undef, [
                    "req_num = 2",
                    umma_fields(0, resolve_dmode($producer_dm, { n_size=>8, aloc=>0, acc=>1, sp=>0, bs=>0, group_number=>0, qppu_id=>0, d_mb_addr=>256 })),
                    umma_fields(1, resolve_dmode($consumer_dm, { n_size=>8, aloc=>0, acc=>1, sp=>0, bs=>0, group_number=>0, qppu_id=>0, d_mb_addr=>$consumer_d })),
                    "instr_gap_cycle = 0",
                    "src_req_stall_resource = 2",
                    "src_req_done_latency_cycles = 20",
                ], "directed");
            }
        }
    }
    # MBADDR_OVERLAP_IGNORES_WGCNT_END: Directed UMMA -> UMMA

    # ---- UMMA -> UMMA D overlap with half-mode laneID coverage ----
    # Both instructions use a half-utilization d-mode, so lane 0 and 16
    # identify different halves rather than comparing a half against a full
    # mode. Columns partially overlap (producer [256,320), consumer
    # [264,328)); both accumulate, so the consumer requests D. Exercise
    # matching lanes 0/16 and both lane-mismatch directions. Same/different WG
    # endpoint combinations follow the existing UMMA D-overlap matrix.
    # SP is on in both half modes, so each explicit meta address follows D's
    # lane. The dependency tiler shifts all three columns by the same legal
    # offset on each repetition, preserving lane and column relationships.
    for my $producer_wg (0, 1) {
        for my $consumer_wg (0, 1) {
            for my $lanes ([0,0], [16,16], [16,0], [0,16]) {
                my ($producer_lane, $consumer_lane) = @$lanes;
                my $producer_tag = $producer_wg ? '2wg' : '1wg';
                my $consumer_tag = $consumer_wg ? '2wg' : '1wg';
                my $producer_dm = $producer_wg ? 'D4x1H' : 'S4x1H';
                my $consumer_dm = $consumer_wg ? 'D4x1H' : 'S4x1H';
                emit_test("umma_directed_dep_umma_umma_lane${producer_lane}_lane${consumer_lane}_prod${producer_tag}_cons${consumer_tag}_partial_overlap_test", undef, [
                    "req_num = 2",
                    umma_fields(0, resolve_dmode($producer_dm, {
                        n_size=>8, aloc=>0, acc=>1, sp=>1, bs=>0,
                        group_number=>0, qppu_id=>0,
                        d_mb_addr=>(($producer_lane << 16) | 256),
                        meta_mb_addr=>(($producer_lane << 16) | 320),
                    })),
                    umma_fields(1, resolve_dmode($consumer_dm, {
                        n_size=>8, aloc=>0, acc=>1, sp=>1, bs=>0,
                        group_number=>0, qppu_id=>0,
                        d_mb_addr=>(($consumer_lane << 16) | 264),
                        meta_mb_addr=>(($consumer_lane << 16) | 320),
                    })),
                    "instr_gap_cycle = 0",
                    "src_req_stall_resource = 2",
                    "src_req_done_latency_cycles = 20",
                ], "directed");
            }
        }
    }

    # In addition to the separate fixed-lane cases above, cross both lane
    # choices at *each* column base within a single test. One 8-request
    # template contains four producer/consumer pairs; the dependency tiler
    # applies the same legal column displacement to all 8 requests per round.
    # Consecutive pairs can interact with older pending requests at that base;
    # they are not isolated two-instruction experiments.
    for my $producer_wg (0, 1) {
        for my $consumer_wg (0, 1) {
            my $producer_tag = $producer_wg ? '2wg' : '1wg';
            my $consumer_tag = $consumer_wg ? '2wg' : '1wg';
            my $producer_dm = $producer_wg ? 'D4x1H' : 'S4x1H';
            my $consumer_dm = $consumer_wg ? 'D4x1H' : 'S4x1H';
            my @reqs;
            my $idx = 0;
            for my $lanes ([0,0], [0,16], [16,0], [16,16]) {
                my ($producer_lane, $consumer_lane) = @$lanes;
                push @reqs, umma_fields($idx++, resolve_dmode($producer_dm, {
                    n_size=>8, aloc=>0, acc=>1, sp=>1, bs=>0,
                    group_number=>0, qppu_id=>0,
                    d_mb_addr=>(($producer_lane << 16) | 256),
                    meta_mb_addr=>(($producer_lane << 16) | 320),
                }));
                push @reqs, umma_fields($idx++, resolve_dmode($consumer_dm, {
                    n_size=>8, aloc=>0, acc=>1, sp=>1, bs=>0,
                    group_number=>0, qppu_id=>0,
                    d_mb_addr=>(($consumer_lane << 16) | 264),
                    meta_mb_addr=>(($consumer_lane << 16) | 320),
                }));
            }
            emit_test("umma_directed_dep_umma_umma_lane_cross_prod${producer_tag}_cons${consumer_tag}_partial_overlap_test", undef, [
                "req_num = $idx", @reqs,
                "instr_gap_cycle = 0",
                "src_req_stall_resource = 2",
                "src_req_done_latency_cycles = 20",
            ], "directed");
        }
    }

    # ---- Dependency: MBSHIFT -> UMMA A RAW (TP_020) ----
    # Dependency is checked only when producer and consumer use the same QPPU
    # and SgId. Insert 0..3 unrelated requests on other QPPUs/SgId to verify
    # that dependency/reuse state survives independent traffic.
    # intervene0 keeps the legacy lane0 form (no lane suffix) for every
    # prev_state so the historical test names stay runnable; the lane sweep
    # below ADDS one _lane{0,32,64,96} copy per prev_state so cg_mbshift_decode
    # sees all four MBSHIFT laneID partitions on a real dependency test. The
    # producer column stays 256 in all of them, so the RAW geometry against
    # the consumer's a_ls_desc is unchanged.
    my $mbshift_umma_reqs = sub {
        my ($wg, $dm, $intervening_count, $mbshift_lane) = @_;
        my @reqs;
        push @reqs, mbshift_fields(0, { wg_cnt=>$wg, group_number=>0, qppu_id=>0, mb_addr=>(($mbshift_lane << 16) | 256) });
        for my $i (1..$intervening_count) {
            my $other_qppu = 1 + (($i - 1) % 3);
            push @reqs, umma_fields($i, resolve_dmode('S4x1F', {
                n_size=>4, aloc=>1, acc=>0, sp=>0, bs=>0,
                group_number=>1, qppu_id=>$other_qppu,
                a_ls_desc=>32 + 64*$i, b_ls_desc=>2048 + 64*$i,
                d_mb_addr=>3072 + 64*$i,
            }));
        }
        my $consumer_idx = $intervening_count + 1;
        push @reqs, umma_fields($consumer_idx, resolve_dmode($dm, {
            n_size=>4, aloc=>1, acc=>0, sp=>0, bs=>0,
            group_number=>0, qppu_id=>0, a_ls_desc=>256,
        }));
        return @reqs;
    };
    my $mbshift_umma_fields = sub {
        my ($prev_state, $intervening_count, $req_num, @reqs) = @_;
        return (
            "req_num = " . $req_num,
            @reqs,
            "instr_gap_cycle = " . ($prev_state eq 'complete' ? 64 : $prev_state eq 'partial' ? 8 : 0),
            "src_req_stall_resource = 0",
            "src_req_done_latency_cycles = 0",
        );
    };
    for my $wg (0, 1) {
        for my $prev_state ('pending', 'partial', 'complete') {
            my $wglabel = $wg == 0 ? "1wg" : "2wg";
            my $dm = $wg == 0 ? 'S4x1F' : 'D2x2F';
            # legacy lane0 body for every intervening_count (keeps old names)
            for my $intervening_count (0..3) {
                my @reqs = $mbshift_umma_reqs->($wg, $dm, $intervening_count, 0);
                emit_test("umma_directed_dep_mbshift_umma_${wglabel}_${prev_state}_intervene${intervening_count}_test", undef, [
                    $mbshift_umma_fields->($prev_state, $intervening_count, $intervening_count + 2, @reqs),
                ], "directed");
            }
            # added lane sweep on the intervene0 slice only
            for my $mbshift_lane (0, 32, 64, 96) {
                my @reqs = $mbshift_umma_reqs->($wg, $dm, 0, $mbshift_lane);
                emit_test("umma_directed_dep_mbshift_umma_${wglabel}_${prev_state}_intervene0_lane${mbshift_lane}_test", undef, [
                    $mbshift_umma_fields->($prev_state, 0, 2, @reqs),
                ], "directed");
            }
        }
    }

    # ---- Dependency: LDLSTMB -> UMMA MB RAW (TP_021) ----
    # Producer and consumer share QPPU/SgId and the MB address. Independent
    # requests use other QPPUs, SgId=1, and disjoint A/B/D addresses.
    for my $wg (0, 1) {
        for my $prev_state ('pending', 'partial', 'complete') {
            for my $intervening_count (0..3) {
                my $wglabel = $wg == 0 ? "1wg" : "2wg";
                my $dm = $wg == 0 ? 'S4x1F' : 'D2x2F';
                my @reqs;
                push @reqs, ldlstmb_fields(0, {
                    wg_cnt=>$wg, group_number=>0, qppu_id=>0,
                    mb_addr=>256, shape=>2, multicast=>0, decompress=>0,
                });
                for my $i (1..$intervening_count) {
                    my $other_qppu = 1 + (($i - 1) % 3);
                    push @reqs, umma_fields($i, resolve_dmode('S4x1F', {
                        n_size=>4, aloc=>1, acc=>0, sp=>0, bs=>0,
                        group_number=>1, qppu_id=>$other_qppu,
                        a_ls_desc=>32 + 64*$i, b_ls_desc=>2048 + 64*$i,
                        d_mb_addr=>3072 + 64*$i,
                    }));
                }
                my $consumer_idx = $intervening_count + 1;
                push @reqs, umma_fields($consumer_idx, resolve_dmode($dm, {
                    n_size=>4, aloc=>0, acc=>0, sp=>0, bs=>0,
                    group_number=>0, qppu_id=>0, b_ls_desc=>256,
                }));
                emit_test("umma_directed_dep_ldlstmb_umma_${wglabel}_${prev_state}_intervene${intervening_count}_test", undef, [
                    "req_num = " . ($intervening_count + 2),
                    @reqs,
                    "instr_gap_cycle = " . ($prev_state eq 'complete' ? 64 : $prev_state eq 'partial' ? 8 : 0),
                    "src_req_stall_resource = 0",
                    "src_req_done_latency_cycles = 0",
                ], "directed");
            }
        }
    }

    # ---- B2B LDLSTMB + 8-bit Transpose UMMA with instruction age (Req 1/3) ----
    # Scenario: a G_LDLSTMB and an 8-bit (i8) transpose-B G_UMMA are issued
    # back-to-back on the same WG/SG/QPPU. The check focus is whether the
    # LDLSTMB descriptor/issue perturbs the b2b sending of the 8-bit Trans
    # UMMA. inst_age is driven to the SAME value for both (Requirement 1) or
    # with a LARGE age gap (Requirement 3) to show age alone does not gate the
    # b2b dispatch. instr_gap_cycle=0 forces immediate back-to-back issue.
    for my $wg (0, 1) {
        my $wglabel = $wg == 0 ? "1wg" : "2wg";
        my $dm      = $wg == 0 ? 'S4x1F' : 'D2x2F';
        for my $profile ('same_age', 'large_gap') {
            my ($age0, $age1) =
                $profile eq 'same_age' ? (0, 0) : (0, 255);   # 255 = large gap
            emit_test("umma_directed_b2b_ldlstmb_8bit_trans_umma_${wglabel}_${profile}_test", undef, [
                "req_num = 8",
                ldlstmb_fields(0, { wg_cnt=>$wg, group_number=>0, qppu_id=>0,
                                    mb_addr=>256, shape=>2, multicast=>0,
                                    decompress=>0, age=>$age0 }),
                umma_fields(1, resolve_dmode($dm, resolve_dtype('i8', {
                    n_size=>16, aloc=>0, acc=>0, sp=>0, bs=>0, a_trans=>1,
                    group_number=>0, qppu_id=>0, age=>$age1,
                }))),
                ldlstmb_fields(2, { wg_cnt=>$wg, group_number=>0, qppu_id=>0,
                                    mb_addr=>256, shape=>2, multicast=>0,
                                    decompress=>0, age=>$age0 }),
                umma_fields(3, resolve_dmode($dm, resolve_dtype('i8', {
                    n_size=>16, aloc=>0, acc=>0, sp=>0, bs=>0, a_trans=>1,
                    group_number=>0, qppu_id=>0, age=>$age1,
                }))),
                ldlstmb_fields(4, { wg_cnt=>$wg, group_number=>0, qppu_id=>0,
                                    mb_addr=>256, shape=>2, multicast=>0,
                                    decompress=>0, age=>$age0 }),
                umma_fields(5, resolve_dmode($dm, resolve_dtype('i8', {
                    n_size=>16, aloc=>0, acc=>0, sp=>0, bs=>0, a_trans=>1,
                    group_number=>0, qppu_id=>0, age=>$age1,
                }))),
                umma_fields(6, resolve_dmode($dm, resolve_dtype('i8', {
                    n_size=>16, aloc=>0, acc=>0, sp=>0, bs=>0, a_trans=>1,
                    group_number=>0, qppu_id=>0, age=>$age1,
                }))),
                ldlstmb_fields(7, { wg_cnt=>$wg, group_number=>0, qppu_id=>0,
                                    mb_addr=>256, shape=>2, multicast=>0,
                                    decompress=>0, age=>$age0 }),
                "instr_gap_cycle = 0",
                "src_req_stall_resource = 0",
                "src_req_done_latency_cycles = 0",
            ], "directed");
        }
    }

    # ---- TEMBAR waiting-fifo backpressure (Req 4, customer bug) ----
    # G_TEMBAR (TA MBAR) instructions are pushed into the TCMBAR waiting FIFO;
    # this covers queued-before-issue backpressure on the tembar request path
    # by driving a tembar burst while the credited source/Hw resources are
    # held, verifying the DUT honors the waiting-fifo without loss.
    for my $wg (0, 1) {
        my $wglabel = $wg == 0 ? "1wg" : "2wg";
        emit_test("umma_directed_tembar_waitfifo_backpressure_${wglabel}_test", undef, [
            "req_num = 8",
            (map { tembar_fields($_, { wg_cnt=>$wg, group_number=>0, qppu_id=>0,
                                       local_bwg_id=>0, mbar_addr=>64*$_, wg_mask=>3 }) } 0..7),
            "instr_gap_cycle = 0",
            "src_req_stall_resource = 8",
            "src_req_done_latency_cycles = 20",
        ], "directed");
    }

    # ---- Dependency: UMMA -> MBSHIFT D-MB column overlap (TP_022) ----
    # MBADDR_OVERLAP_IGNORES_WGCNT_BEGIN: Directed UMMA -> MBSHIFT
    # UMMA producer range is [256,320). MBSHIFT consumes eight columns:
    # same=[256,264), partial_overlap=[316,324), disjoint=[320,328).
    # Producer/consumer wgcnt are crossed independently and do not participate
    # in the dependency decision.
    for my $producer_wg (0, 1) {
        for my $consumer_wg (0, 1) {
            for my $column_rel ('same', 'partial_overlap', 'disjoint') {
                my $producer_tag = $producer_wg ? '2wg' : '1wg';
                my $consumer_tag = $consumer_wg ? '2wg' : '1wg';
                my $producer_dm = $producer_wg ? 'D2x2F' : 'S4x1F';
                my $mbshift_addr = $column_rel eq 'same' ? 256
                                   : $column_rel eq 'partial_overlap' ? 316
                                   : 320;
                emit_test("umma_directed_dep_umma_mbshift_prod${producer_tag}_cons${consumer_tag}_${column_rel}_stall_b_test", undef, [
                    "req_num = 2",
                    umma_fields(0, resolve_dmode($producer_dm, { n_size=>8, aloc=>0, acc=>0, sp=>0, bs=>0, group_number=>0, qppu_id=>0, d_mb_addr=>256 })),
                    mbshift_fields(1, { wg_cnt=>$consumer_wg, group_number=>0, qppu_id=>0, mb_addr=>$mbshift_addr }),
                    "instr_gap_cycle = 0",
                    "src_req_stall_resource = 2",
                    "src_req_done_latency_cycles = 20",
                ], "directed");
            }
        }
    }
    # MBADDR_OVERLAP_IGNORES_WGCNT_END: Directed UMMA -> MBSHIFT

    # ---- Dependency: UMMA -> MBSHIFT laneID mismatch under partial overlap (TP_022b) ----
    # Producer UMMA d_mb_addr laneID is 16 (high half of the 128-lane MB);
    # consumer MBSHIFT mb_addr laneID is 0 (low half). Columns keep the
    # TP_022 partial_overlap geometry: UMMA D range [256,320), MBSHIFT
    # consumes [316,324), so the two instructions overlap only in column
    # bits while the lane halves differ. Per DESIGN-B0549/B0553/B0555 the
    # RTL overlap compare includes mb_addr[31:16], so a laneID mismatch
    # must let MBSHIFT issue without waiting for the older UMMA.
    # lane16 survives only in half-utilization d-modes (UMMA-DMODE-002:
    # wg0+M64+ws0 = S4x1H, wg1+M128+sp = D4x1H), so the producer UMMA
    # uses the half modes; both sides' wgcnt are still crossed. sp=1
    # makes meta a live MB resource: meta_mb_addr must be pinned to the
    # same lane16 base (c_umma_dmode_mb_lane), otherwise the WITH
    # constraint (default meta fallback 0, lane0) contradicts it and
    # randomize fails - the seq_lib dispatch then has no meta to send.
    for my $producer_wg (0, 1) {
        for my $consumer_wg (0, 1) {
            my $producer_tag = $producer_wg ? '2wg' : '1wg';
            my $consumer_tag = $consumer_wg ? '2wg' : '1wg';
            my $producer_dm = $producer_wg ? 'D4x1H' : 'S4x1H';
            emit_test("umma_directed_dep_umma_mbshift_lane16_prod${producer_tag}_cons${consumer_tag}_partial_overlap_test", undef, [
                "req_num = 2",
                umma_fields(0, resolve_dmode($producer_dm, { n_size=>8, aloc=>0, acc=>0, sp=>1, bs=>0, group_number=>0, qppu_id=>0, d_mb_addr=>((16 << 16) | 256), meta_mb_addr=>((16 << 16) | 320) })),
                mbshift_fields(1, { wg_cnt=>$consumer_wg, group_number=>0, qppu_id=>0, mb_addr=>((0 << 16) | 316) }),
                "instr_gap_cycle = 0",
                "src_req_stall_resource = 2",
                "src_req_done_latency_cycles = 20",
            ], "directed");
        }
    }

    # ---- Dependency: UMMA -> MBSHIFT per-resource read window overlap (TP_022c) ----
    # RTL gc_ppu_mma_depchk.sv gates MBSHIFT on the UMMA's A / meta / SFA /
    # SFB read column windows (WAR) and D write window (RAW). Each resource
    # window has its own width and load enable:
    #   A    [a_ls_desc[15:0],   +8)  when aloc && !a_reuse_hit
    #   meta [meta_mb_addr[15:0],+2)  when sp   && !a_reuse_hit
    #   SFA  [sfa_mb_addr[15:0], +4)  when bs!=0 && !a_reuse_hit
    #   SFB  [sfb_mb_addr[15:0], +sfb_width) when bs!=0
    # with sfb_width = ceil(n_adj/4) (n_adj = n_size for 1WG / 2WG non-2x2).
    # The producer UMMA's D window is placed at column 384 (n_size=8 -> 64
    # columns [384,448)) so it never overlaps the MBSHIFT column under test;
    # only the targeted resource window can create the dependency.
    # Geometry: resource window starts at column 256; MBSHIFT mb_addr column
    # takes same=256, partial_overlap=256+width-1 (one column of overlap at
    # the window tail), disjoint=256+width (no overlap).
    # Both wgcnt are crossed and do not participate in the decision.
    for my $res (['a', 8], ['meta', 2], ['sfa', 4], ['sfb', 2]) {
        my ($res_name, $res_width) = @$res;
        for my $producer_wg (0, 1) {
            for my $consumer_wg (0, 1) {
                for my $rel ('same', 'partial_overlap', 'disjoint') {
                    my $producer_tag = $producer_wg ? '2wg' : '1wg';
                    my $consumer_tag = $consumer_wg ? '2wg' : '1wg';
                    my $producer_dm  = $producer_wg ? 'D2x2F' : 'S4x1F';
                    my $mbshift_col  = $rel eq 'same' ? 256
                                     : $rel eq 'partial_overlap' ? (256 + $res_width - 1)
                                     : (256 + $res_width);
                    my %p = (
                        n_size       => 8,
                        aloc         => 0,
                        acc          => 0,
                        sp           => 0,
                        bs           => 0,
                        group_number => 0,
                        qppu_id      => 0,
                        d_mb_addr    => 384,
                    );
                    if ($res_name eq 'a') {
                        %p = (%p, aloc => 1, a_ls_desc => 256);
                    } elsif ($res_name eq 'meta') {
                        # meta read width depends on the dtype: 16/32-bit
                        # (fp16/tf32) reads one column selected by sp_sel
                        # (start + sp_sel), only 8/4-bit reads
                        # {start, start+1} (gc_qppu_mma_mb_rd_fe_ctrl.sv
                        # d0_meta_rd_cycle_num_m1 / d0_meta_rd_req_column_id).
                        # Use 8-bit f8f6f4 (E4M3, bs=0) so the meta window
                        # really is the two columns the depchk vector checks,
                        # and pin sp_sel=0 so the driven column is fixed.
                        %p = (%p, sp => 1, sp_sel => 0, meta_mb_addr => 256);
                    } elsif ($res_name eq 'sfa') {
                        %p = (%p, bs => 1, sfa_mb_addr => 256);
                    } else {
                        %p = (%p, bs => 1, sfb_mb_addr => 256);
                    }
                    my $producer_dtype =
                        ($res_name eq 'meta')
                        ? 'f8f6f4'
                        : ($res_name eq 'sfa' || $res_name eq 'sfb')
                          ? 'mxf8f6f4' : undef;
                    my @producer_fields =
                        defined $producer_dtype
                        ? umma_fields(0, resolve_dmode($producer_dm,
                              resolve_dtype($producer_dtype, \%p)))
                        : umma_fields(0, resolve_dmode($producer_dm, \%p));
                    emit_test("umma_directed_dep_umma_mbshift_${res_name}_prod${producer_tag}_cons${consumer_tag}_${rel}_test", undef, [
                        "req_num = 2",
                        @producer_fields,
                        mbshift_fields(1, { wg_cnt=>$consumer_wg, group_number=>0, qppu_id=>0, mb_addr=>$mbshift_col }),
                        "instr_gap_cycle = 0",
                        "src_req_stall_resource = 2",
                        "src_req_done_latency_cycles = 20",
                    ], "directed");
                }
            }
        }
    }

    # ---- Dependency: MBSHIFT -> LDLSTMB.4x256b (TP_023) ----
# ----- Dependency: MBSHIFT -> LDLSTMB.4x256b (TP_023) -----

    my @group_profiles = (
        [ 0, 0 ],  # same group 0
        [ 1, 1 ],  # same group 1
        [ 0, 1 ],  # different group 0 -> 1
        [ 1, 0 ],  # different group 1 -> 0
    );

    for my $wg (0, 1) {
        for my $shape ('4x256b', '128x128b') {
            for my $prev_state ('pending', 'partial', 'complete') {
                my $wglabel  = $wg == 0 ? '1wg' : '2wg';
                my $shape_id = $shape_val{$shape};
                my $ldlstmb_addr =
                    $shape eq '4x256b' ? 256 : -1;

                my @reqs;
                my $req_idx = 0;

                for my $src_qppu (0..3) {
                    for my $dst_qppu (0..3) {
                        for my $group_profile (@group_profiles) {
                            my ($src_group, $dst_group) = @$group_profile;

                            push @reqs, mbshift_fields($req_idx++, {
                                wg_cnt       => $wg,
                                group_number => $src_group,
                                qppu_id       => $src_qppu,
                                # LaneID selects the source lane partition
                                # (0/32/64/96, one per QPPU), so src_qppu also
                                # walks every MBSHIFT lane. Column stays 256,
                                # which is what shapes the MBSHIFT -> LDLSTMB
                                # dependency.
                                mb_addr       => (($src_qppu * 32) << 16) | 256,
                            });

                            push @reqs, ldlstmb_fields($req_idx++, {
                                wg_cnt       => $wg,
                                group_number => $dst_group,
                                qppu_id       => $dst_qppu,
                                mb_addr       => $ldlstmb_addr,
                                shape         => $shape_id,
                                multicast     => 0,
                                decompress    => 0,
                            });
                        }
                    }
                }

                emit_test(
                    "umma_directed_dep_mbshift_ldlstmb_"
                    . "${wglabel}_${shape}_${prev_state}_test",
                    undef,
                    [
                        "req_num = $req_idx",
                        @reqs,

                        "instr_gap_cycle = "
                            . ($prev_state eq 'complete' ? 64
                            :  $prev_state eq 'partial'  ? 8
                            :                              0),

                        "src_req_stall_resource = 0",
                        "src_req_done_latency_cycles = 0",
                    ],
                    "directed"
                );
            }
        }
    }
    # ---- Non-adjacent dependency: MBSHIFT -> UMMA (TP_151) ----
    # Identity and address relations use only fields exposed by Plusargs.pl.
    for my $ep ('1wg_q0_sg0', '2wg_q2_sg1') {
        for my $intervene ('diff_wgcnt', 'diff_qppuid', 'diff_sg') {
            my $ep_wg = ($ep =~ /^1wg/) ? 0 : 1;
            my $ep_qppu = ($ep =~ /q0/) ? 0 : 2;
            my $ep_group = ($ep =~ /sg0/) ? 0 : 1;
            my $mid_wg = ($intervene eq 'diff_wgcnt') ? (1 - $ep_wg) : $ep_wg;
            my $mid_qppu = ($intervene eq 'diff_qppuid') ? (($ep_qppu + 1) % 4) : $ep_qppu;
            my $mid_group = ($intervene eq 'diff_sg') ? ($ep_group + 1) : $ep_group;
            emit_test("umma_directed_dep_mbshift_umma_nonadj_${ep}_${intervene}_test", undef, [
                "req_num = 3",
                mbshift_fields(0, { wg_cnt => $ep_wg, qppu_id => $ep_qppu, group_number => $ep_group, mb_addr => 256 }),
                mbshift_fields(1, { wg_cnt => $mid_wg, qppu_id => $mid_qppu, group_number => $mid_group, mb_addr => 504 }),
                umma_fields(2, resolve_dmode($ep_wg ? 'D2x2F' : 'S4x1F', { n_size => 4, aloc => 1, acc => 0, sp => 0, bs => 0, qppu_id => $ep_qppu, group_number => $ep_group, a_ls_desc => 256 })),
                "instr_gap_cycle = 0",
            ], "directed");
        }
    }

    # ---- Non-adjacent dependency: LDLSTMB -> UMMA (TP_152) ----
    for my $ep ('1wg_q0_sg0', '2wg_q2_sg1') {
        for my $intervene ('diff_wgcnt', 'diff_qppuid', 'diff_sg') {
            my $ep_wg = ($ep =~ /^1wg/) ? 0 : 1;
            my $ep_qppu = ($ep =~ /q0/) ? 0 : 2;
            my $ep_group = ($ep =~ /sg0/) ? 0 : 1;
            my $mid_wg = ($intervene eq 'diff_wgcnt') ? (1 - $ep_wg) : $ep_wg;
            my $mid_qppu = ($intervene eq 'diff_qppuid') ? (($ep_qppu + 1) % 4) : $ep_qppu;
            my $mid_group = ($intervene eq 'diff_sg') ? ($ep_group + 1) : $ep_group;
            emit_test("umma_directed_dep_ldlstmb_umma_nonadj_${ep}_${intervene}_test", undef, [
                "req_num = 3",
                ldlstmb_fields(0, { wg_cnt => $ep_wg, qppu_id => $ep_qppu, group_number => $ep_group, mb_addr => 256, shape => 2 }),
                ldlstmb_fields(1, { wg_cnt => $mid_wg, qppu_id => $mid_qppu, group_number => $mid_group, mb_addr => 504, shape => 2 }),
                umma_fields(2, resolve_dmode($ep_wg ? 'D2x2F' : 'S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, qppu_id => $ep_qppu, group_number => $ep_group, b_ls_desc => 256 })),
                "instr_gap_cycle = 0",
            ], "directed");
        }
    }

    # ---- Non-adjacent dependency: UMMA -> UMMA D-MB overlap (TP_153) ----
    # MBADDR_OVERLAP_IGNORES_WGCNT_BEGIN: Non-adjacent UMMA -> UMMA
    for my $producer_wg (0, 1) {
        for my $consumer_wg (0, 1) {
            for my $d_rel ('same', 'partial_overlap', 'disjoint') {
                for my $intervene ('different_wg_middle', 'same_wg_disjoint_middle', 'unrelated_opcode') {
                    my $producer_tag = $producer_wg ? '2wg' : '1wg';
                    my $consumer_tag = $consumer_wg ? '2wg' : '1wg';
                    my $producer_dm = $producer_wg ? 'D2x2F' : 'S4x1F';
                    my $consumer_dm = $consumer_wg ? 'D2x2F' : 'S4x1F';
                    my $consumer_d = $d_rel eq 'same' ? 256 : $d_rel eq 'partial_overlap' ? 264 : 320;
                    my @f = ("req_num = 3");
                    push @f, umma_fields(0, resolve_dmode($producer_dm, {
                        n_size=>8, aloc=>0, acc=>1, sp=>0, bs=>0,
                        qppu_id=>0, group_number=>0, d_mb_addr=>256,
                    }));
                    if ($intervene eq 'unrelated_opcode') {
                        push @f, mbshift_fields(1, { wg_cnt=>(1-$producer_wg), qppu_id=>1, group_number=>1, mb_addr=>384 });
                    } else {
                        my $middle_wg = $intervene eq 'different_wg_middle' ? (1-$producer_wg) : $producer_wg;
                        push @f, umma_fields(1, resolve_dmode($middle_wg ? 'D2x2F' : 'S4x1F', {
                            n_size=>4, aloc=>1, acc=>0, sp=>0, bs=>0,
                            qppu_id=>1, group_number=>1, d_mb_addr=>384, a_ls_desc=>128,
                        }));
                    }
                    push @f, umma_fields(2, resolve_dmode($consumer_dm, {
                        n_size=>8, aloc=>0, acc=>1, sp=>0, bs=>0,
                        qppu_id=>0, group_number=>0, d_mb_addr=>$consumer_d,
                    }));
                    push @f, "instr_gap_cycle = 0", "src_req_done_latency_cycles = 0", "src_req_stall_resource = 0";
                    emit_test("umma_directed_dep_umma_umma_nonadj_prod${producer_tag}_cons${consumer_tag}_${d_rel}_${intervene}_test", undef, \@f, "directed");
                }
            }
        }
    }
    # MBADDR_OVERLAP_IGNORES_WGCNT_END: Non-adjacent UMMA -> UMMA

    # ---- Non-adjacent dependency: UMMA -> MBSHIFT D-MB overlap (TP_154) ----
    # MBADDR_OVERLAP_IGNORES_WGCNT_BEGIN: Non-adjacent UMMA -> MBSHIFT
    for my $producer_wg (0, 1) {
        for my $consumer_wg (0, 1) {
            for my $column_rel ('same', 'partial_overlap', 'disjoint') {
                for my $intervene ('different_wg_middle', 'same_wg_disjoint_middle', 'unrelated_opcode') {
                    my $producer_tag = $producer_wg ? '2wg' : '1wg';
                    my $consumer_tag = $consumer_wg ? '2wg' : '1wg';
                    my $producer_dm = $producer_wg ? 'D2x2F' : 'S4x1F';
                    my $mbshift_addr = $column_rel eq 'same' ? 256 : $column_rel eq 'partial_overlap' ? 316 : 320;
                    my @f = ("req_num = 3");
                    push @f, umma_fields(0, resolve_dmode($producer_dm, {
                        n_size=>8, aloc=>0, acc=>0, sp=>0, bs=>0,
                        qppu_id=>0, group_number=>0, d_mb_addr=>256,
                    }));
                    if ($intervene eq 'unrelated_opcode') {
                        push @f, ldlstmb_fields(1, { wg_cnt=>(1-$producer_wg), qppu_id=>1, group_number=>1, mb_addr=>384, shape=>2 });
                    } else {
                        my $middle_wg = $intervene eq 'different_wg_middle' ? (1-$producer_wg) : $producer_wg;
                        push @f, umma_fields(1, resolve_dmode($middle_wg ? 'D2x2F' : 'S4x1F', {
                            n_size=>4, aloc=>1, acc=>0, sp=>0, bs=>0,
                            qppu_id=>1, group_number=>1, d_mb_addr=>384, a_ls_desc=>128,
                        }));
                    }
                    push @f, mbshift_fields(2, { wg_cnt=>$consumer_wg, qppu_id=>0, group_number=>0, mb_addr=>$mbshift_addr });
                    push @f, "instr_gap_cycle = 0", "src_req_done_latency_cycles = 0", "src_req_stall_resource = 0";
                    emit_test("umma_directed_dep_umma_mbshift_nonadj_prod${producer_tag}_cons${consumer_tag}_${column_rel}_${intervene}_test", undef, \@f, "directed");
                }
            }
        }
    }
    # MBADDR_OVERLAP_IGNORES_WGCNT_END: Non-adjacent UMMA -> MBSHIFT

    # ---- Non-adjacent dependency: MBSHIFT -> LDLSTMB.4x256b (TP_155) ----
    for my $ep ('1wg_repr', '2wg_repr') {
        for my $intervene ('diff_wgcnt_mbshift', 'diff_qppuid_mbshift', 'non4x256_ldlstmb') {
            my $ep_wg = ($ep =~ /^1wg/) ? 0 : 1;
            my $ep_qppu = $ep_wg ? 2 : 0;
            my $ep_group = $ep_wg ? 1 : 0;
            my @f = ("req_num = 3");
            push @f, mbshift_fields(0, { wg_cnt => $ep_wg, qppu_id => $ep_qppu, group_number => $ep_group, mb_addr => 256 });
            if ($intervene eq 'non4x256_ldlstmb') {
                push @f, ldlstmb_fields(1, { wg_cnt => $ep_wg, qppu_id => (($ep_qppu+1)%4), group_number => $ep_group+1, mb_addr => 504, shape => 2 });
            } else {
                my $mid_wg = ($intervene eq 'diff_wgcnt_mbshift') ? (1-$ep_wg) : $ep_wg;
                my $mid_qppu = ($intervene eq 'diff_qppuid_mbshift') ? (($ep_qppu+1)%4) : $ep_qppu;
                push @f, mbshift_fields(1, { wg_cnt => $mid_wg, qppu_id => $mid_qppu, group_number => $ep_group, mb_addr => 504 });
            }
            push @f, ldlstmb_fields(2, { wg_cnt => $ep_wg, qppu_id => $ep_qppu, group_number => $ep_group, mb_addr => 256, shape => 1 });
            push @f, "instr_gap_cycle = 0", "src_req_done_latency_cycles = 0", "src_req_stall_resource = 0";
            emit_test("umma_directed_dep_mbshift_ldlstmb_nonadj_${ep}_${intervene}_test", undef, \@f, "directed");
        }
    }

    # ============================================================
    # Grouped dependency tests (TP_020..TP_023 grouped form).
    #
    # Every non-UMMA->UMMA dependency scenario is covered by ONE grouped
    # test per (wg_cnt x prev_state). Each group is four instructions:
    #
    #     [producer, conflicting consumer, unrelated, unrelated]
    #
    # The producer/consumer pair carries one concrete conflict corner;
    # the two trailing unrelated instructions (other qppu_id/sg, disjoint
    # addresses) prove the dependency state survives independent traffic
    # after the conflict instead of between producer and consumer. The
    # "nonadj" (conflict split by an unrelated middle) dimension stays in
    # its own legacy tests above; here each test concatenates groups for
    # ALL conflict corners of its scenario so the full matrix runs in one
    # regression entry per (wg, prev_state).
    #
    # Group addresses are laid out per group slot so groups never alias:
    # producers/consumers use base column 256..279, unrelated traffic
    # lives at column 384+ (512-column space, d_mb_addr stays within
    # 512-n_size*8).
    # ============================================================
    my $dep_group_unrelated_umma = sub {
        # Two unrelated trailing UMMA instructions: different qppu_id and
        # sg from the pair, aloc=1 (A from MB) with a disjoint column so
        # they touch neither the producer's nor the consumer's resources.
        my ($idx, $wg) = @_;
        return umma_fields($idx, resolve_dmode($wg ? 'D2x2F' : 'S4x1F', {
            n_size=>4, aloc=>1, acc=>0, sp=>0, bs=>0,
            group_number=>1, qppu_id=>2,
            a_ls_desc=>384 + 8*($idx % 4), b_ls_desc=>448 + 8*($idx % 4),
            d_mb_addr=>416 + 8*($idx % 4),
        }));
    };

    # ---- Grouped: MBSHIFT -> UMMA A RAW (TP_020 grouped) ----
    # Conflict corners: MBSHIFT lane {0,32,64,96} x column overlap
    # {same, partial_overlap, disjoint}. Consumer a_ls_desc base matches
    # the producer column relation. MBSHIFT dependency needs the same
    # {wg_cnt, group_id} on both sides, so every pair stays on qppu0/sg0
    # while the laneID sweep walks all four QPPU source partitions.
    for my $wg (0, 1) {
        my $wglabel = $wg == 0 ? "1wg" : "2wg";
        my $dm = $wg == 0 ? 'S4x1F' : 'D2x2F';
        for my $prev_state ('pending', 'partial', 'complete') {
            my @reqs;
            my $req_idx = 0;
            for my $lane (0, 32, 64, 96) {
                for my $col_rel ('same', 'partial_overlap', 'disjoint') {
                    my $producer_col = 256;
                    my $consumer_col = $col_rel eq 'same' ? 256
                                     : $col_rel eq 'partial_overlap' ? 260
                                     : 272;
                    push @reqs, mbshift_fields($req_idx++, {
                        wg_cnt=>$wg, group_number=>0, qppu_id=>0,
                        mb_addr=>(($lane << 16) | $producer_col),
                    });
                    push @reqs, umma_fields($req_idx++, resolve_dmode($dm, {
                        n_size=>4, aloc=>1, acc=>0, sp=>0, bs=>0,
                        group_number=>0, qppu_id=>0, a_ls_desc=>$consumer_col,
                    }));
                    push @reqs, $dep_group_unrelated_umma->($req_idx, $wg); $req_idx++;
                    push @reqs, $dep_group_unrelated_umma->($req_idx, $wg); $req_idx++;
                }
            }
            emit_test("umma_directed_dep_grouped_mbshift_umma_${wglabel}_${prev_state}_test", undef, [
                "req_num = $req_idx",
                @reqs,
                "instr_gap_cycle = " . ($prev_state eq 'complete' ? 64 : $prev_state eq 'partial' ? 8 : 0),
                "src_req_stall_resource = 0",
                "src_req_done_latency_cycles = 0",
            ], "directed");
        }
    }

    # ---- Grouped: LDLSTMB -> UMMA MB RAW (TP_021 grouped) ----
    # Conflict corners: producer/consumer column relation
    # {same, partial_overlap, disjoint} against the consumer b_ls_desc
    # base. LDLSTMB shape 2 (128x128b) is the dependency-relevant shape.
    for my $wg (0, 1) {
        my $wglabel = $wg == 0 ? "1wg" : "2wg";
        my $dm = $wg == 0 ? 'S4x1F' : 'D2x2F';
        for my $prev_state ('pending', 'partial', 'complete') {
            my @reqs;
            my $req_idx = 0;
            for my $col_rel ('same', 'partial_overlap', 'disjoint') {
                my $producer_col = 256;
                my $consumer_col = $col_rel eq 'same' ? 256
                                 : $col_rel eq 'partial_overlap' ? 260
                                 : 272;
                push @reqs, ldlstmb_fields($req_idx++, {
                    wg_cnt=>$wg, group_number=>0, qppu_id=>0,
                    mb_addr=>$producer_col, shape=>2, multicast=>0, decompress=>0,
                });
                push @reqs, umma_fields($req_idx++, resolve_dmode($dm, {
                    n_size=>4, aloc=>0, acc=>0, sp=>0, bs=>0,
                    group_number=>0, qppu_id=>0, b_ls_desc=>$consumer_col,
                }));
                push @reqs, $dep_group_unrelated_umma->($req_idx, $wg); $req_idx++;
                push @reqs, $dep_group_unrelated_umma->($req_idx, $wg); $req_idx++;
            }
            emit_test("umma_directed_dep_grouped_ldlstmb_umma_${wglabel}_${prev_state}_test", undef, [
                "req_num = $req_idx",
                @reqs,
                "instr_gap_cycle = " . ($prev_state eq 'complete' ? 64 : $prev_state eq 'partial' ? 8 : 0),
                "src_req_stall_resource = 0",
                "src_req_done_latency_cycles = 0",
            ], "directed");
        }
    }

    # ---- Grouped: UMMA -> MBSHIFT D-MB overlap (TP_022 grouped) ----
    # Conflict corners: consumer MBSHIFT column {same, partial_overlap,
    # disjoint} x lane {same, mismatch}. Producer D range is
    # [256, 256+8*n_size). Lane domains differ by opcode: UMMA d_mb_addr
    # laneID is the MB half (0/16, half d-mode required for 16), MBSHIFT
    # laneID is the QPPU source partition (0/32/64/96). same_lane pairs
    # UMMA lane0 with MBSHIFT lane0; mismatch_lane pairs UMMA lane16
    # (S/D-4x1H with sp=1, meta pinned to the same half) with MBSHIFT
    # lane0. The whole test uses the half d-mode so both variants fit.
    for my $lane_rel ('same_lane', 'mismatch_lane') {
        for my $wg (0, 1) {
            my $wglabel = $wg == 0 ? "1wg" : "2wg";
            my $dm = $wg == 0 ? 'S4x1H' : 'D4x1H';
            for my $prev_state ('pending', 'partial', 'complete') {
                my @reqs;
                my $req_idx = 0;
                for my $col_rel ('same', 'partial_overlap', 'disjoint') {
                    my $producer_col = 256;
                    my $mbshift_col = $col_rel eq 'same' ? 256
                                    : $col_rel eq 'partial_overlap' ? 316
                                    : 320;
                    my $producer_lane = $lane_rel eq 'same_lane' ? 0 : 16;
                    my $mbshift_lane = 0;
                    push @reqs, umma_fields($req_idx++, resolve_dmode($dm, {
                        n_size=>8, aloc=>0, acc=>0, sp=>1, bs=>0,
                        group_number=>0, qppu_id=>0,
                        d_mb_addr=>(($producer_lane << 16) | $producer_col),
                        meta_mb_addr=>(($producer_lane << 16) | 320),
                    }));
                    push @reqs, mbshift_fields($req_idx++, {
                        wg_cnt=>$wg, group_number=>0, qppu_id=>0,
                        mb_addr=>(($mbshift_lane << 16) | $mbshift_col),
                    });
                    push @reqs, $dep_group_unrelated_umma->($req_idx, $wg); $req_idx++;
                    push @reqs, $dep_group_unrelated_umma->($req_idx, $wg); $req_idx++;
                }
                emit_test("umma_directed_dep_grouped_umma_mbshift_${lane_rel}_${wglabel}_${prev_state}_test", undef, [
                    "req_num = $req_idx",
                    @reqs,
                    "instr_gap_cycle = " . ($prev_state eq 'complete' ? 64 : $prev_state eq 'partial' ? 8 : 0),
                    "src_req_stall_resource = 0",
                    "src_req_done_latency_cycles = 0",
                ], "directed");
            }
        }
    }

    # ---- Grouped: MBSHIFT -> LDLSTMB.4x256b (TP_023 grouped) ----
    # Conflict corners: group profile {same qppu+sg, different sg only,
    # different qppu only, different both}. Only the same-{wg,qid} domain
    # carries the ordering dependency; different qppu/sg must NOT couple.
    # All MBSHIFT producers use laneID = qppu*32 (the source partition
    # selector), column 256; the LDLSTMB consumer is 4x256b (shape 1).
    for my $wg (0, 1) {
        my $wglabel = $wg == 0 ? "1wg" : "2wg";
        for my $prev_state ('pending', 'partial', 'complete') {
            my @reqs;
            my $req_idx = 0;
            for my $src_qppu (0..1) {
                for my $profile ('same_q_sg', 'diff_sg', 'diff_q', 'diff_both') {
                    my $dst_qppu = ($profile =~ /same_q|diff_sg/) ? $src_qppu : 1 - $src_qppu;
                    my $dst_group = ($profile =~ /same_q|diff_q/) ? $src_qppu : 1 - $src_qppu;
                    push @reqs, mbshift_fields($req_idx++, {
                        wg_cnt=>$wg, group_number=>$src_qppu, qppu_id=>$src_qppu,
                        mb_addr=>((($src_qppu * 32) << 16) | 256),
                    });
                    push @reqs, ldlstmb_fields($req_idx++, {
                        wg_cnt=>$wg, group_number=>$dst_group, qppu_id=>$dst_qppu,
                        mb_addr=>256, shape=>1, multicast=>0, decompress=>0,
                    });
                    push @reqs, $dep_group_unrelated_umma->($req_idx, $wg); $req_idx++;
                    push @reqs, $dep_group_unrelated_umma->($req_idx, $wg); $req_idx++;
                }
            }
            emit_test("umma_directed_dep_grouped_mbshift_ldlstmb_${wglabel}_${prev_state}_test", undef, [
                "req_num = $req_idx",
                @reqs,
                "instr_gap_cycle = " . ($prev_state eq 'complete' ? 64 : $prev_state eq 'partial' ? 8 : 0),
                "src_req_stall_resource = 0",
                "src_req_done_latency_cycles = 0",
            ], "directed");
        }
    }


    # ---- UMMA Instruction Table full (TP_030) ----
    emit_test("umma_directed_inst_table_full_4_test", undef, [
        "req_num = 4",
        umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(1, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(2, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(3, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        "src_req_done_latency_cycles = 0",
        "src_req_stall_resource = 0",
    ], "directed");

    my @long_burst_fields = ("req_num = 16");
    for my $idx (0..15) {
        push @long_burst_fields, umma_fields($idx, resolve_dmode('S4x1F', {
            n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0,
        }));
    }
    push @long_burst_fields,
        "src_req_done_latency_cycles = 8",
        "src_req_stall_resource = 1";
    emit_test("umma_directed_inst_table_long_burst_test", undef,
        \@long_burst_fields, "directed");

    # ---- LDLSTMB shape sweep (TP_024) ----
    # Use one ISA-legal representative multicast value for each shape.
    # TP_025 separately covers both shape-3 2x2 multicast encodings.
    my %shape_default_multicast = (
        0 => 0, # 128x256b, none
        1 => 0, # 4x256b,   none
        2 => 0, # 128x128b, none
        3 => 1, # 64x128b,  2x2_02_13
        4 => 3, # 32x128b,  1x4
    );
    for my $shape_id (0..4) {
        for my $wg (0, 1) {
            my $wglabel = $wg == 0 ? "1wg" : "2wg";
            my $shape_name = $shape_name_by_id{$shape_id};
            emit_test("umma_directed_ldlstmb_shape_${shape_name}_${wglabel}_test", undef, [
                "req_num = 1",
                ldlstmb_fields(0, {
                    wg_cnt => $wg,
                    shape => $shape_id,
                    multicast => $shape_default_multicast{$shape_id},
                    decompress => 0,
                }),
            ], "directed");
        }
    }

    # ---- LDLSTMB multicast (TP_025) ----
    for my $mc_id (1..3) {
        for my $wg (0, 1) {
            my $wglabel = $wg == 0 ? "1wg" : "2wg";
            my $mc_name = $multicast_name_by_id{$mc_id};
            # Use the smallest shape that supports this multicast
            my $shape_id = ($mc_id == 3) ? 4 : 3;  # 1x4 uses 32x128b, 2x2 uses 64x128b
            emit_test("umma_directed_ldlstmb_multicast_${mc_name}_${wglabel}_test", undef, [
                "req_num = 1",
                ldlstmb_fields(0, { wg_cnt => $wg, shape => $shape_id, multicast => $mc_id, decompress => 0 }),
            ], "directed");
        }
    }

    # ---- MBSHIFT request/done (TP_029) ----
    for my $wg (0, 1) {
        for my $stall ('none', 'one', 'pair', 'all') {
            my $wglabel = $wg == 0 ? "1wg" : "2wg";
            my @f = (
                "req_num = 1",
                mbshift_fields(0, { wg_cnt => $wg }),
                "src_req_done_latency_cycles = 0",
                "src_req_stall_resource = 0",
            );
            # Add throttle for stall cases
            push @f, "TrRam_throttle_cycle = 5" unless $stall eq 'none';
            emit_test("umma_directed_mbshift_req_done_${wglabel}_${stall}_test", undef, \@f, "directed");
        }
    }

    # WB history shifts on E4 group updates, not elapsed clocks.
    # Use minimum N and distinct filler columns to target slots 2/1/0
    # and eviction. Confirm actual distance at uop_wb_vector_update_valid.
    for my $wg (0, 1) {
        my $label = $wg ? '2wg' : '1wg';
        my $dm = $wg ? 'D2x2F' : 'S4x1F';
        my (@wb, $idx, $pair);
        $idx = $pair = 0;
        for my $acc (0, 1) {
            for my $distance (1 .. 4) {
                # Same-column half-mode controls isolate the lane bypass.
                for my $profile (0, -7, 7, -8, 8, 'half_same', 'half_other') {
                    my $half = $profile =~ /^half_/;
                    my $mode = $half ? ($wg ? 'D4x1H' : 'S4x1H') : $dm;
                    my $delta = $half ? 0 : $profile;
                    # Rotate bases so preceding pairs cannot alias the probe.
                    my $base = 64 + 64 * ($pair++ % 4);
                    for my $j (0 .. $distance) {
                        my $probe = $j == $distance;
                        my $col = $probe ? $base + $delta :
                                  $j == 0 ? $base : 352 + 32 * $j;
                        my $lane = ($probe && $profile eq 'half_other') ? (16 << 16) : 0;
                        push @wb, umma_fields($idx++, resolve_dmode($mode, {
                            n_size => $wg + 1, sp => ($half ? 1 : 0), bs => 0, aloc => 0,
                            acc => ($probe ? $acc : 0), d_mb_addr => ($lane | $col),
                            ($half ? (meta_mb_addr => ($lane | 16), sp_sel => 0) : ()),
                            qppu_id => 0, group_number => 0, mask_en => 0,
                            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
                        }));
                    }
                }
            }
        }
        emit_test("umma_directed_uop_wb_acc_distance_${label}_test", undef, [
            "req_num = $idx", "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0", @wb,
        ], "directed");
    }

    # ---- Per-QPPU MBSHIFT/LDLSTMB taken-fast done-late stress ----
    # For each QPPU: a continuous MBSHIFT + LDLSTMB stream targeted at that
    # single QPPU, with the SAME taken latency (0) on every QPPU and the SAME
    # done latency (500) on every QPPU. Only takens retire during the 500-cycle
    # done window ("only takens, without done"), then the held dones return.
    for my $qppu (0..3) {
        for my $wg (0, 1) {
            my $wglabel = $wg == 0 ? "1wg" : "2wg";
            my @f = ("req_num = 8");
            for my $i (0..7) {
                if ($i % 2 == 0) {
                    push @f, mbshift_fields($i, {
                        wg_cnt => $wg, group_number => ($i % 2),
                        qppu_id => $qppu, mb_addr => 256,
                    });
                } else {
                    push @f, ldlstmb_fields($i, {
                        wg_cnt => $wg, group_number => ($i % 2),
                        qppu_id => $qppu, mb_addr => 256,
                        shape => 2, multicast => 0, decompress => 0,
                    });
                }
            }
            push @f,
                "src_req_stall_resource = 0",
                "src_req_done_latency_cycles = 0",
                # Same taken latency 0 on all four QPPUs.
                "mbshift_taken_delay = 0",
                "qppu0_mbshift_taken_delay = 0",
                "qppu1_mbshift_taken_delay = 0",
                "qppu2_mbshift_taken_delay = 0",
                "qppu3_mbshift_taken_delay = 0",
                "qppu0_ldlstmb_chkdep_taken_delay = 0",
                "qppu1_ldlstmb_chkdep_taken_delay = 0",
                "qppu2_ldlstmb_chkdep_taken_delay = 0",
                "qppu3_ldlstmb_chkdep_taken_delay = 0",
                # Same done latency 500 on all four QPPUs.
                "mbshift_rd_done_latency = 500",
                "qppu0_mbshift_rd_done_latency = 500",
                "qppu1_mbshift_rd_done_latency = 500",
                "qppu2_mbshift_rd_done_latency = 500",
                "qppu3_mbshift_rd_done_latency = 500",
                "ldlstmb_rd_done_latency = 500",
                "qppu0_ldlstmb_rd_done_latency = 500",
                "qppu1_ldlstmb_rd_done_latency = 500",
                "qppu2_ldlstmb_rd_done_latency = 500",
                "qppu3_ldlstmb_rd_done_latency = 500";
            emit_test("umma_directed_qppu${qppu}_mbshift_ldlstmb_stress_fast_taken_late_done_${wglabel}_test",
                      undef, \@f, "directed");
        }
    }

    # ---- LDLSTMB + UMMA data-buffer credit-dec stress (no dependency) ----
    # Large stream of independent LDLSTMB and UMMA instructions (distinct
    # addresses/shapes, no producer/consumer relation) while the A and/or
    # LDLSTMB data-buffer credit return is held by the new plusargs:
    #   A:     a_data_buffer_credit_dec_delay large -> a_credit_cnt climbs
    #   LDLSTMB: ldlstmb_data_buffer_credit_dec_delay large -> ldlstmb_credit_cnt climbs
    #   Both:  both held -> total_credit_cnt climbs to the 27/31 threshold
    for my $credit_kind ('a', 'ldlstmb', 'both') {
        for my $wg (0, 1) {
            my $wglabel = $wg == 0 ? "1wg" : "2wg";
            my @f = ("req_num = 32");
            for my $i (0..31) {
                if ($i % 2 == 0) {
                    push @f, umma_fields($i, resolve_dmode($wg ? 'D2x2F' : 'S4x1F', {
                        n_size => $wg ? 2 : 4, aloc => 0, acc => 0, sp => 0, bs => 0,
                        qppu_id => ($i % 4), group_number => ($i % 2),
                        d_mb_addr => (256 + 8 * ($i % 32)) % 512,
                        a_ls_desc => 1024 + 8 * ($i % 32),
                    }));
                } else {
                    push @f, ldlstmb_fields($i, {
                        wg_cnt => $wg, group_number => ($i % 2),
                        qppu_id => ($i % 4), mb_addr => (256 + 8 * ($i % 32)) % 512,
                        shape => 2, multicast => 0, decompress => 0,
                    });
                }
            }
            push @f,
                "src_req_stall_resource = 0",
                "src_req_done_latency_cycles = 0";
            push @f, "a_data_buffer_credit_dec_delay = " .
                (($credit_kind eq 'a' || $credit_kind eq 'both') ? 400 : -1);
            push @f, "ldlstmb_data_buffer_credit_dec_delay = " .
                (($credit_kind eq 'ldlstmb' || $credit_kind eq 'both') ? 400 : -1);
            emit_test("umma_directed_credit_dec_stress_${credit_kind}_${wglabel}_test",
                      undef, \@f, "directed");
        }
    }

    # ---- Per-class waiting fifo fill (all 8 classids) ----
    # class_id = {qppu_id[1:0], group_number[0]} -> 8 classes. Each test
    # first issues one UMMA per classid whose source read is held > 1000
    # cycles (src_req_stall_resource=4 SFA, src_req_done_latency_cycles=2000),
    # so every class waiting fifo cannot drain, then sends 32 instructions of
    # the target opcode (umma / ldlstmb / mbshift / tembar) in one class with
    # wg_cnt=0 to overflow that class's waiting fifo and hold full backpressure.
    for my $kind ('umma', 'ldlstmb', 'mbshift', 'tembar') {
        for my $qppu (0 .. 3) {
            for my $par (0, 1) {
                my $cls = $qppu * 2 + $par;
                my @f = ("req_num = 40");
                # req0..7: one blocker UMMA per classid (qppu = c/2, parity = c%2)
                for my $c (0 .. 7) {
                    push @f, umma_fields($c, resolve_dmode('S4x1F', {
                        n_size => 4, aloc => 1, acc => 0, sp => 0, bs => 0,
                        qppu_id => ($c >> 1), group_number => ($c & 1),
                        a_ls_desc => 384 + 8 * $c,
                        meta_mb_addr => 256, sfa_mb_addr => 320,
                        d_mb_addr => (256 + 8 * $c) % 512,
                    }));
                }
                # req8..39: 32 instructions of $kind in this class, wg_cnt=0
                for my $i (8 .. 39) {
                    my $d = (256 + 8 * ($i % 32)) % 512;
                    if ($kind eq 'umma') {
                        push @f, umma_fields($i, resolve_dmode('S4x1F', {
                            n_size => 4, aloc => 1, acc => 0, sp => 0, bs => 0,
                            qppu_id => $qppu, group_number => $par,
                            a_ls_desc => 8 * ($i % 32),
                            meta_mb_addr => 256, sfa_mb_addr => 320,
                            d_mb_addr => $d,
                        }));
                    } elsif ($kind eq 'ldlstmb') {
                        push @f, ldlstmb_fields($i, {
                            wg_cnt => 0, group_number => $par, qppu_id => $qppu,
                            mb_addr => $d, shape => 2, multicast => 0, decompress => 0,
                        });
                    } elsif ($kind eq 'mbshift') {
                        push @f, mbshift_fields($i, {
                            wg_cnt => 0, group_number => $par, qppu_id => $qppu,
                            mb_addr => $d,
                        });
                    } else {
                        push @f, tembar_fields($i, {
                            wg_cnt => 0, group_number => $par, qppu_id => $qppu,
                        });
                    }
                }
                push @f,
                    "src_req_stall_resource = 4",
                    "src_req_done_latency_cycles = 2000";
                emit_test("umma_directed_class${cls}_${kind}_waiting_fifo_full_stall_lat2000_test",
                          undef, \@f, "directed");
            }
        }
    }

    # ---- UOP issue gate (TP_039) ----
    for my $dm ('S1x4F', 'S2x2F', 'S4x1H', 'S4x1F', 'D2x2F', 'D4x1H', 'D4x1F') {
        my $dm_lc = lc($dm);
        emit_test("umma_directed_uop_gate_${dm_lc}_test", undef, [
            "req_num = 1",
            umma_fields(0, resolve_dmode($dm, { n_size => 8, aloc => 0, acc => 0, bs => 0 })),
            "TrRam_throttle_cycle = 3",
            "src_req_done_latency_cycles = 0",
        ], "directed");
    }

    # ---- UOP N/8 sequence (TP_040) ----
    for my $dm ('S1x4F', 'S2x2F', 'S4x1H', 'S4x1F', 'D2x2F', 'D4x1H', 'D4x1F') {
        my @legal_N = $dmode_map{$dm}->{wg_cnt} == 1 ? (16, 32, 64, 128, 256)
                    : $dmode_map{$dm}->{ws} == 1
                        ? ($dmode_map{$dm}->{sp} ? (64,128) : (64,128,256))
                        : (8,16,32,64,128,256);
        for my $n (@legal_N) {
            my $dm_lc = lc($dm);
            my $n_size = $n_size_val{$n};
            emit_test("umma_directed_uop_n8_${dm_lc}_n${n}_test", undef, [
                "req_num = 1",
                umma_fields(0, resolve_dmode($dm, { n_size => $n_size, aloc => 0, acc => 0, bs => 0 })),
            ], "directed");
        }
    }

    # ---- TEMBAR async gating (TP_044) ----
    # cp_prior_profile bins every non-empty set of async types that can be
    # pending in the 1WG domain ahead of the barrier: umma, mbshift, ldlstmb,
    # and each pair/triple. A single-type prefix covers only one bin, so the
    # pairwise and all-three cases are emitted explicitly.
    #
    # Keeping them PENDING is the other half: with src_req_done_latency_cycles=0
    # every prefix instruction completes immediately, its outstanding count
    # drops back to zero and the profile bit is cleared before the barrier
    # samples. The mbshift/ldlstmb done return is held for
    # TEMBAR_ASYNC_DONE_HOLD cycles through +mbshift_rd_done_latency /
    # +ldlstmb_rd_done_latency (pscQppuCtrlConfig knobs, applied per QPPU) so
    # the counts are still non-zero when the TEMBAR releases.
    my $TEMBAR_ASYNC_DONE_HOLD = 40;
    for my $wg (0, 1) {
        my $wglabel = $wg == 0 ? "1wg" : "2wg";
        my $dm = $wg == 0 ? 'S4x1F' : 'D2x2F';
        my $u = sub { umma_fields($_[0], resolve_dmode($dm, {
            n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0,
            group_number => 0, qppu_id => 0, d_mb_addr => 64 * $_[0] })) };
        my $m = sub { mbshift_fields($_[0], { wg_cnt => $wg, group_number => 0,
            qppu_id => 0, mb_addr => 256 }) };
        my $l = sub { ldlstmb_fields($_[0], { wg_cnt => $wg, group_number => 0,
            qppu_id => 0, mb_addr => 256, shape => 2, multicast => 0,
            decompress => 0 }) };
        my %prefix_build = (
            none         => [],
            umma         => [$u],
            mbshift      => [$m],
            ldlstmb      => [$l],
            umma_mbshift => [$u, $m],
            umma_ldlstmb => [$u, $l],
            mbshift_ldlstmb => [$m, $l],
            all_three    => [$u, $m, $l],
        );
        for my $prefix (qw(none umma mbshift ldlstmb umma_mbshift umma_ldlstmb
                           mbshift_ldlstmb all_three)) {
            my @mk = @{$prefix_build{$prefix}};
            my @f = ("req_num = " . (scalar(@mk) + 1));
            my $idx = 0;
            push @f, $mk[$_]->($idx++) for (0 .. $#mk);
            push @f, tembar_fields($idx, { wg_cnt => $wg });
            # Hold the async completions so the pending profile survives until
            # the barrier releases. src_req_done_latency_cycles only paces the
            # A/B source reads and does not affect the done return.
            push @f, "src_req_done_latency_cycles = 0";
            push @f, "src_req_stall_resource = 0";
            push @f, "mbshift_rd_done_latency = $TEMBAR_ASYNC_DONE_HOLD";
            push @f, "ldlstmb_rd_done_latency = $TEMBAR_ASYNC_DONE_HOLD";
            emit_test("umma_directed_tembar_async_${prefix}_${wglabel}_test", undef, \@f, "directed");
        }
    }

    # ---- Pipeline 1WG cross-stage (TP_047) ----
    emit_test("umma_directed_pipeline_1wg_cross_stage_test", undef, [
        "req_num = 4",
        umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(1, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(2, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(3, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        "src_req_done_latency_cycles = 0",
    ], "directed");

    # ---- Pipeline 2WG single-PPU (TP_048) ----
    emit_test("umma_directed_pipeline_2wg_local_d2x2f_test", undef, [
        "req_num = 5",
        umma_fields(0, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(1, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(2, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(3, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        tembar_fields(4, { wg_cnt => 1 }),
    ], "directed");

    # ---- Pipeline mixed async merge (TP_049) ----
    emit_test("umma_directed_pipeline_mixed_merge_test", undef, [
        "req_num = 4",
        ldlstmb_fields(0, { wg_cnt => 0, shape => 2, multicast => 0, decompress => 0 }),
        umma_fields(1, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        mbshift_fields(2, { wg_cnt => 0 }),
        tembar_fields(3, { wg_cnt => 0 }),
        "src_req_done_latency_cycles = 0",
        "src_req_stall_resource = 0",
    ], "directed");

    # ---- Pipeline cross-entry remote/local (TP_050) ----
    emit_test("umma_directed_pipeline_cross_entry_d2x2f_s4x1f_test", undef, [
        "req_num = 2",
        umma_fields(0, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(1, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        "src_req_done_latency_cycles = 0",
        "src_req_stall_resource = 0",
    ], "directed");

    # ---- Pipeline 1WG blocks 2WG (TP_051) ----
    emit_test("umma_directed_pipeline_1wg_blocks_2wg_d2x2f_test", undef, [
        "req_num = 4",
        umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(1, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(2, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(3, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        "TrRam_throttle_cycle = 5",
        "src_req_done_latency_cycles = 0",
    ], "directed");

    # ---- UMMA Source Read: Matrix A source (TP_031) ----
    for my $aloc (0, 1) {
        for my $dm ('S1x4F', 'S4x1F', 'D2x2F') {
            my $al = $aloc == 0 ? "ls" : "mb";
            my $dm_lc = lc($dm);
            emit_test("umma_directed_matrix_a_${al}_${dm_lc}_test", undef, [
                "req_num = 1",
                umma_fields(0, resolve_dmode($dm, { n_size => 4, aloc => $aloc, acc => 0, sp => 0, bs => 0 })),
                "src_req_done_latency_cycles = 0",
                "src_req_stall_resource = 0",
            ], "directed");
        }
        my $al = $aloc == 0 ? "ls" : "mb";

        # ---- UMMA Source Read: A/Meta/SFA reuse (TP_032) ----
        # Retain the five-request bursts. Seed each A set with a real
        # read, then keep the full A reuse key and metadata stable.
        my @hit;
        for my $burst (0 .. 12) {
            my $sp = $burst % 2;
            my $dm = ($burst % 4 < 2) ? 'S4x1F' : 'D4x1F';
            for my $j (0 .. 4) {
                my $i = 5 * $burst + $j;
                push @hit, umma_fields($i, resolve_dmode($dm, {
                    n_size => 4, aloc => $aloc, acc => 0, sp => $sp, bs => 0,
                    qppu_id => 0, group_number => 0, a_trans => 0,
                    a_keep => 1, a_reuse => ($j ? 1 : 0), a_ls_desc => 32,
                    b_keep => 0, b_reuse => 0, sp_sel => 0,
                    meta_mb_addr => 128, d_mb_addr => 256 + 32 * $j,
                }));
            }
        }
        emit_test("umma_directed_${al}_a_reuse_hit_test", undef, [
            "req_num = 65", @hit, "src_req_done_latency_cycles = 0",
        ], "directed");
        # keep+reuse miss (different dmode)
        emit_test("umma_directed_${al}_a_reuse_miss_dmode_test", undef, [
            "req_num = 4",
            umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => $aloc, acc => 0, sp => 0, bs => 0, a_keep => 1 })),
            umma_fields(1, resolve_dmode('S2x2F', { n_size => 4, aloc => $aloc, acc => 0, sp => 0, bs => 0, a_keep => 1, a_reuse => 1 })),
            umma_fields(2, resolve_dmode('S4x1F', { n_size => 4, aloc => $aloc, acc => 0, sp => 0, bs => 0, a_keep => 1, a_reuse => 1 })),
            umma_fields(3, resolve_dmode('S2x2F', { n_size => 4, aloc => $aloc, acc => 0, sp => 0, bs => 0, a_keep => 1, a_reuse => 1 })),
            "src_req_done_latency_cycles = 0",
        ], "directed");
        # all sets full
        emit_test("umma_directed_${al}_a_sets_full_test", undef, [
            "req_num = 3",
            umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => $aloc, acc => 0, sp => 0, bs => 0, a_keep => 1 })),
            umma_fields(1, resolve_dmode('S1x4F', { n_size => 4, aloc => $aloc, acc => 0, sp => 0, bs => 0, a_keep => 1 })),
            umma_fields(2, resolve_dmode('S4x1F', { n_size => 4, aloc => $aloc, acc => 0, sp => 0, bs => 0, a_keep => 1 })),
            "src_req_done_latency_cycles = 0",
        ], "directed");
    }

    emit_test("umma_directed_ls_mb_a_reuse_miss_test", undef, [
        "req_num = 8",
        umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, a_keep => 1 })),
        umma_fields(1, resolve_dmode('S4x1F', { n_size => 4, aloc => 1, acc => 0, sp => 0, bs => 0, a_keep => 1, a_reuse => 1 })),
        umma_fields(2, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, a_keep => 1, a_reuse => 1 })),
        umma_fields(3, resolve_dmode('S4x1F', { n_size => 4, aloc => 1, acc => 0, sp => 0, bs => 0, a_keep => 1, a_reuse => 1 })),
        umma_fields(4, resolve_dmode('S2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, a_keep => 1, a_reuse => 1 })),
        umma_fields(5, resolve_dmode('S2x2F', { n_size => 4, aloc => 1, acc => 0, sp => 0, bs => 0, a_keep => 1, a_reuse => 1 })),
        umma_fields(6, resolve_dmode('S2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, a_keep => 1, a_reuse => 1 })),
        umma_fields(7, resolve_dmode('S2x2F', { n_size => 4, aloc => 1, acc => 0, sp => 0, bs => 0, a_keep => 1, a_reuse => 1 })),
        "src_req_done_latency_cycles = 0",
    ], "directed");


    # ---- UMMA Source Read: SFB column resource (TP_033) ----
    # MX block scaling requires M=128 in 1WG; S1x4F/S2x2F are illegal.
    emit_test("umma_directed_sfb_release_s4x1f_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('S4x1F', resolve_dtype('mxf8f6f4', { n_size => 4, aloc => 0, acc => 0, bs => 1 }))),
        "src_req_done_latency_cycles = 0",
    ], "directed");

    # ---- UMMA Source Read: Matrix B request order (TP_034) ----
    for my $dm ('S1x4F', 'S2x2F', 'S4x1H', 'S4x1F', 'D2x2F', 'D4x1H', 'D4x1F') {
        my @legal_N = $dmode_map{$dm}->{ws}
            ? ($dmode_map{$dm}->{sp} ? (64,128) : (64,128,256))
            : (32,64,128,256);
        for my $N (@legal_N) {
            my $dm_lc = lc($dm);
            my $ns = $n_size_val{$N};
            emit_test("umma_directed_b_request_${dm_lc}_n${N}_test", undef, [
                "req_num = 1",
                umma_fields(0, resolve_dmode($dm, { n_size => $ns, aloc => 0, acc => 0, bs => 0 })),
                "src_req_done_latency_cycles = 0",
            ], "directed");
        }
    }

    # ---- UMMA Source Read: B ring allocation (TP_035) ----
    for my $buf (0..3) {
        emit_test("umma_directed_b_ring_b${buf}_advance_test", undef, [
            "req_num = 4",
            umma_fields(0, resolve_dmode('S1x4F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 1, b_buf_sel => $buf })),
            umma_fields(1, resolve_dmode('S1x4F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 1, b_buf_sel => $buf })),
            umma_fields(2, resolve_dmode('S1x4F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 1, b_buf_sel => $buf })),
            umma_fields(3, resolve_dmode('S1x4F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 1, b_buf_sel => $buf })),
            "src_req_done_latency_cycles = 0",
        ], "directed");
    }

    # ---- UMMA Source Read: B keep/reuse (TP_036) ----
    # Keep and reuse use QPPU0/SgId0, buffer0, and the same B reuse key.
    # Insert 0..3 instructions. HIT traffic uses other B buffers/QPPUs and
    # preserves buffer0. MISS traffic overwrites buffer0 with a changed N key
    # on the same QPPU/SgId before the original key is reused.
    for my $intervening_count (0..3) {
        my @reqs;
        push @reqs, umma_fields(0, resolve_dmode('S2x2F', {
            n_size=>4, aloc=>0, acc=>0, sp=>0, bs=>0,
            qppu_id=>0, group_number=>0,
            b_keep=>1, b_reuse=>0, b_buf_sel=>0,
        }));
        for my $i (1..$intervening_count) {
            push @reqs, umma_fields($i, resolve_dmode('S2x2F', {
                n_size=>4, aloc=>0, acc=>0, sp=>0, bs=>0,
                qppu_id=>(1 + (($i - 1) % 3)), group_number=>1,
                b_keep=>1, b_reuse=>0, b_buf_sel=>(1 + (($i - 1) % 3)),
            }));
        }
        my $reuse_idx = $intervening_count + 1;
        push @reqs, umma_fields($reuse_idx, resolve_dmode('S2x2F', {
            n_size=>4, aloc=>0, acc=>0, sp=>0, bs=>0,
            qppu_id=>0, group_number=>0,
            b_keep=>1, b_reuse=>1, b_buf_sel=>0,
        }));
        emit_test("umma_directed_b_keep_reuse_hit_intervene${intervening_count}_test", undef, [
            "req_num = " . ($intervening_count + 2), @reqs,
            "src_req_done_latency_cycles = 0",
            "src_req_stall_resource = 0",
        ], "directed");
    }
    for my $intervening_count (1..3) {
        my @reqs;
        push @reqs, umma_fields(0, resolve_dmode('S2x2F', {
            n_size=>4, aloc=>0, acc=>0, sp=>0, bs=>0,
            qppu_id=>0, group_number=>0,
            b_keep=>1, b_reuse=>0, b_buf_sel=>0,
        }));
        # First middle request overwrites the same buffer with a different N key.
        push @reqs, umma_fields(1, resolve_dmode('S2x2F', {
            n_size=>8, aloc=>0, acc=>0, sp=>0, bs=>0,
            qppu_id=>0, group_number=>0,
            b_keep=>1, b_reuse=>0, b_buf_sel=>0,
        }));
        for my $i (2..$intervening_count) {
            push @reqs, umma_fields($i, resolve_dmode('S2x2F', {
                n_size=>4, aloc=>0, acc=>0, sp=>0, bs=>0,
                qppu_id=>(1 + (($i - 2) % 3)), group_number=>1,
                b_keep=>1, b_reuse=>0, b_buf_sel=>(1 + (($i - 2) % 3)),
            }));
        }
        my $reuse_idx = $intervening_count + 1;
        push @reqs, umma_fields($reuse_idx, resolve_dmode('S2x2F', {
            n_size=>4, aloc=>0, acc=>0, sp=>0, bs=>0,
            qppu_id=>0, group_number=>0,
            b_keep=>1, b_reuse=>1, b_buf_sel=>0,
        }));
        emit_test("umma_directed_b_keep_reuse_miss_intervene${intervening_count}_test", undef, [
            "req_num = " . ($intervening_count + 2), @reqs,
            "src_req_done_latency_cycles = 0",
            "src_req_stall_resource = 0",
        ], "directed");
    }

    # ---- UMMA Source Read: bshift columnShift sweep (TP_037b) ----
    # ISA-B0568: with bshift enabled HW uses column(columnShift) ..
    # column(N-1+columnShift), and ISA-B0571/ISA-B0624 define maxShift as the
    # number of extra columns to load. columnShift is therefore free within
    # 0..maxShift_columns, not 0..3: the old c_column_mask compared the column
    # count against the raw 2-bit max_shift encoding, which capped every
    # columnShift at 3. c_column_mask now decodes max_shift to columns, and
    # these tests walk the whole legal range for each maxShift.
    # d-mode must be ws=1 (bshift requires ws=1, UMMA-BSHIFT-001); maxShift 32
    # uses M=64 (S2x2F) because S1x4F is M=32.
    # The columnShift value rides the default_* fields (not req0_*) because
    # this one-request template is tiled up to the directed minimum; a
    # per-request mask_data would pin only request 0 and the tiled copies would
    # draw a random descriptor. default_mask_en/default_mask_data apply to
    # every request that has no explicit reqN_ override.
    for my $profile (
        ['S1x4F', 1, 8],
        ['S1x4F', 2, 16],
        ['S2x2F', 3, 32],
    ) {
        my ($cs_dm, $cs_ms, $cs_max) = @$profile;
        my $cs_dm_p = resolve_dmode($cs_dm, {
            n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0,
            ws => 1, b_keep => 1, b_reuse => 0, b_buf_sel => 0,
            max_shift => $cs_ms, mask_en => 1,
        });
        my %cs_seen;
        my @cs_values = grep { $_ <= $cs_max } (0, 1, 2, 3, 4, 6, 8, 12, 16, 20, 24, 28, 32);
        for my $cs (@cs_values) {
            next if $cs_seen{$cs}++;
            emit_test("umma_directed_b_column_shift_maxshift${cs_ms}_cs${cs}_test", undef, [
                "req_num = 1",
                umma_fields(0, $cs_dm_p),
                "default_mask_en = 1",
                "default_max_shift = $cs_ms",
                "default_mask_data = " . mask_data_hex(cmask_shift_desc($cs)),
                "default_ws = 1",
                "src_req_done_latency_cycles = 0",
            ], "directed");
        }
    }

    # ---- UMMA Source Read: B maxShift reuse (TP_037) ----
    # M=32 covers maxShift 8/16; maxShift 32 uses legal M=64.
    for my $profile (
        ['S1x4F', 1],
        ['S1x4F', 2],
        ['S2x2F', 3],
    ) {
        my ($maxshift_dm, $ms) = @$profile;
        emit_test("umma_directed_b_maxshift${ms}_reuse_test", undef, [
            "req_num = 5",
            umma_fields(0, resolve_dmode($maxshift_dm, { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 1, b_keep => 1, b_buf_sel => 0, max_shift => $ms })),
            umma_fields(1, resolve_dmode($maxshift_dm, { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 1, b_reuse => 1, b_keep => 1, b_buf_sel => 0, max_shift => $ms, mask_en => 1, mask_data => cmask_shift_desc(1) })),
            umma_fields(2, resolve_dmode($maxshift_dm, { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 1, b_reuse => 1, b_keep => 1, b_buf_sel => 0, max_shift => $ms, mask_en => 1, mask_data => cmask_shift_desc(int($ms / 2)) })),
            umma_fields(3, resolve_dmode($maxshift_dm, { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 1, b_reuse => 1, b_keep => 1, b_buf_sel => 0, max_shift => $ms, mask_en => 1, mask_data => cmask_shift_desc($ms) })),
            umma_fields(4, resolve_dmode($maxshift_dm, { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 1, b_reuse => 1, b_keep => 1, b_buf_sel => 0, max_shift => $ms, mask_en => 1, mask_data => cmask_shift_desc(0) })),
            "src_req_done_latency_cycles = 0",
        ], "directed");
    }

    # ---- Center B Buffer: remote/peer (TP_038) ----
    for my $dm ('D2x2F', 'D4x1H', 'D4x1F') {
        my $dm_lc = lc($dm);
        emit_test("umma_directed_center_b_remote_${dm_lc}_test", undef, [
            "req_num = 1",
            umma_fields(0, resolve_dmode($dm, { n_size => 16, aloc => 0, acc => 0, bs => 0 })),
            "src_req_done_latency_cycles = 0",
            "src_req_stall_resource = 0",
        ], "directed");
    }

    # ---- Center B Buffer: peer-B shortfall (TP_038b) ----
    # cg_umma_ppu2peer_req bins how many B groups an M/N-split uop is short
    # (1..4). The single-request TP_038 tests let the peer data land before the
    # uop is ever gated, so only shortfall == ack_size was reachable.
    #
    # Reachability: a uop counts as pending only while
    #   remote_b_buffer_data_cnt < ack_size   (ack 2 dense / 4 sparse)
    # so shortfall = ack_size - cnt spans 1..ack_size:
    #   dense  (ack 2): cnt=1 -> 1, cnt=0 -> 2
    #   sparse (ack 4): cnt=3 -> 1, cnt=2 -> 2, cnt=1 -> 3, cnt=0 -> 4
    # cnt moves +1 per peer push and -2 (dense) / -4 (sparse) per uop pop, so
    # the value seen at the issue gate depends on how many peer pushes landed
    # before the uop was checked. Holding the B rd-done return for a growing
    # number of cycles walks cnt through those intermediate states, which is
    # what produces the 1 and 3 shortfall bins. The delay sweep is the knob:
    # b_rd_done_latency is a fixed cycle count on the QPPU B return path
    # (pscQppuCtrlConfig, 1 unit = 1 clock), default is `UMMA_B_RD_LATENCY-1.
    for my $profile (
        ['D2x2F', 16, 0, 'dense'],
        ['D4x1H', 16, 1, 'sparse'],
        ['D4x1F', 16, 0, 'dense'],
        ['D4x1F', 32, 1, 'sparse'],
    ) {
        my ($cbr_dm, $cbr_n, $cbr_sp, $cbr_sp_tag) = @$profile;
        for my $cbr_lat (2, 5, 8, 12, 18, 26) {
            my @cbr_reqs;
            for my $i (0 .. 3) {
                push @cbr_reqs, umma_fields($i, resolve_dmode($cbr_dm, {
                    n_size => $n_size_val{$cbr_n}, aloc => 0, acc => 0,
                    sp => $cbr_sp, bs => 0,
                    group_number => $i % 2, qppu_id => $i % 4,
                    d_mb_addr => 64 * $i,
                }));
            }
            emit_test("umma_directed_center_b_remote_short_${cbr_sp_tag}_" . lc($cbr_dm)
                      . "_lat${cbr_lat}_test", undef, [
                "req_num = 4", @cbr_reqs,
                "instr_gap_cycle = 0",
                "b_rd_done_latency = $cbr_lat",
                "src_req_done_latency_cycles = 0",
                "src_req_stall_resource = 0",
            ], "directed");
        }
    }

    # ---- Center B Buffer: peer-B shortfall at high uop ids (TP_038c) ----
    # cp_remote_uop_id bins one bin per remote uop position (0..N/2-1). The
    # shortfall tests above use N=16/32, so their remote uop ids only span
    # 0..15 and the bins above 63 are never reached. N=256 with a D mode has
    # n_size_adj = 128, so the id runs 0..127 and exercises the high half.
    # The B rd-done return is held for the whole burst so that later uops of
    # the instruction are still gated on peer data when they reach the issue
    # check, which is what puts their ids into the pending bins.
    for my $profile (
        ['D2x2F', 0, 'dense'],
        ['D4x1H', 1, 'sparse'],
        ['D4x1F', 0, 'dense'],
    ) {
        my ($cbh_dm, $cbh_sp, $cbh_sp_tag) = @$profile;
        for my $cbh_lat (4, 10, 20, 40) {
            my @cbh_reqs;
            for my $i (0 .. 1) {
                push @cbh_reqs, umma_fields($i, resolve_dmode($cbh_dm, {
                    n_size => $n_size_val{256}, aloc => 0, acc => 0,
                    sp => $cbh_sp, bs => 0,
                    group_number => $i, qppu_id => $i,
                    d_mb_addr => 128 * $i,
                }));
            }
            emit_test("umma_directed_center_b_remote_highid_${cbh_sp_tag}_" . lc($cbh_dm)
                      . "_lat${cbh_lat}_test", undef, [
                "req_num = 2", @cbh_reqs,
                "instr_gap_cycle = 0",
                "b_rd_done_latency = $cbh_lat",
                "src_req_done_latency_cycles = 0",
                "src_req_stall_resource = 0",
            ], "directed");
        }
    }

    # ---- UOP issue: S-2x2-F sequence (TP_041) ----
    for my $N (64, 128, 256) {
        my $ns = $n_size_val{$N};
        emit_test("umma_directed_uop_s2x2f_n${N}_test", undef, [
            "req_num = 1",
            umma_fields(0, resolve_dmode('S2x2F', { n_size => $ns, aloc => 0, acc => 0, sp => 0, bs => 0, b_buf_sel => 0, max_shift => 0 })),
        ], "directed");
    }

    # ---- UOP issue: D-2x2-F 2WG (TP_042) ----
    emit_test("umma_directed_uop_d2x2f_2wg_test", undef, [
        "req_num = 1",
        umma_fields(0, resolve_dmode('D2x2F', { n_size => 16, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        "src_req_done_latency_cycles = 0",
    ], "directed");

    # ---- UOP issue: d-mode sweep (TP_043) ----
    for my $dm ('S1x4F', 'S2x2F', 'S4x1H', 'S4x1F', 'D2x2F', 'D4x1H', 'D4x1F') {
        my $dm_lc = lc($dm);
        emit_test("umma_directed_uop_dmode_${dm_lc}_test", undef, [
            "req_num = 1",
            umma_fields(0, resolve_dmode($dm, { n_size => 8, aloc => 0, acc => 0, bs => 0 })),
        ], "directed");
    }

    # ---- LDLSTMB credit FIFO backpressure (TP_026) ----
    emit_test("umma_directed_ldlstmb_credit_fifo_full_test", undef, [
        "req_num = 4",
        ldlstmb_fields(0, { wg_cnt => 0, shape => 2, multicast => 0, decompress => 0 }),
        ldlstmb_fields(1, { wg_cnt => 0, shape => 2, multicast => 0, decompress => 0 }),
        ldlstmb_fields(2, { wg_cnt => 0, shape => 2, multicast => 0, decompress => 0 }),
        ldlstmb_fields(3, { wg_cnt => 0, shape => 2, multicast => 0, decompress => 0 }),
        "TrRam_throttle_cycle = 200",
        "src_req_done_latency_cycles = 0",
    ], "directed");

    # ---- LDLSTMB QPPU not-taken backpressure (TP_027) ----
    emit_test("umma_directed_ldlstmb_qppu_not_taken_test", undef, [
        "req_num = 2",
        ldlstmb_fields(0, { wg_cnt => 0, shape => 2, multicast => 0, decompress => 0 }),
        ldlstmb_fields(1, { wg_cnt => 0, shape => 2, multicast => 0, decompress => 0 }),
        "TrRam_throttle_cycle = 100",
        "src_req_done_latency_cycles = 0",
    ], "directed");

    # ---- LDLSTMB 4x256b x16 with delayed chkdep credit release, per QPPU ----
    # RTL path: gc_ppu_mma_instr_issue_ctrl.sv instantiates one
    # gc_credit_tx_ifc (NUM_CREDITS = PPU2QPPU_MMA_DEP_CREDIT_NUM+1) per
    # {1WG,2WG} x qppu for the LDLSTMB chkdep handshake. Bench's
    # ppu2qppu_N_*_chkdep_instr_taken releases that qppu's credit; the 4
    # per-qppu ready signals are ANDed into chkdep_fifo_ready
    # (assign one_wg_ldlstmb_chkdep_fifo_ready = ready_0 & ready_1 & ready_2
    # & ready_3), so a slow qppu stalls every later LDLSTMB.
    # 16 back-to-back 1WG 4x256b LDLSTMBs (shape=1) outrun the 10-credit
    # pool while the delayed qppu's taken is held off, forcing the RTL to
    # backpressure on credit exhaustion and resume when the delayed taken
    # finally releases the credits.
    #
    # One test per qppu: the AND tree has four independent inputs, so a test
    # that only stalls qppu2 proves just one branch can pull the shared ready
    # low. Sweeping qppu0..3 activates each AND input on its own and also
    # proves the credit pools are genuinely per-qppu (stalling one qppu must
    # not consume another qppu's credits).
    for my $qp (0 .. 3) {
        my @f = ("req_num = 16",
                 "qppu${qp}_ldlstmb_chkdep_taken_delay = 64",
                 "src_req_done_latency_cycles = 0");
        for my $i (0..15) {
            push @f, ldlstmb_fields($i, {
                wg_cnt => 0, group_number => 0,
                shape => 1, multicast => 0, decompress => 0,
                # columnID wraps within the legal 0..511 domain so all 16
                # requests stay legal (column range is checked at line ~915).
                mb_addr => 64 * ($i % 8),
            });
        }
        emit_test("umma_directed_ldlstmb_4x256b_x16_qppu${qp}_credit_delay_test",
                  undef, \@f, "directed");
    }

    # ---- Broadcast LDLSTMB/MBSHIFT with one slow QPPU done/taken ----
    # RTL path: gc_ppu_mma_ldlstmb_read_ctrl.sv drives qppu_mask=4'b1111 for
    # the 4x256b/32x128b shapes, so one LDLSTMB's done event fans out to all
    # four QPPU drivers. gc_ppu_mma_umma_waiting_fifo.sv gates the pop on
    # (|done_cnt_0)&(|done_cnt_1)&(|done_cnt_2)&(|done_cnt_3): while the slow
    # QPPU has not returned its done, the LDLSTMB stays in the waiting FIFO and
    # the three fast QPPUs' done counters hold their values, so a follow-up
    # instruction of the same class sees the counter non-zero. MBSHIFT uses
    # the same waiting-fifo AND gate on its per-QPPU done counters, and its
    # src-req taken path is a per-QPPU credit release.
    # Per-QPPU knobs: qppu<N>_ldlstmb_rd_done_latency /
    # qppu<N>_mbshift_rd_done_latency pin one QPPU's done return;
    # qppu<N>_mbshift_taken_delay pins one QPPU's MBSHIFT src-req taken.
    # One test per qppu and per knob direction, so every AND input and every
    # credit branch is exercised on its own.
    for my $qp (0 .. 3) {
        # LDLSTMB broadcast + slow done: 8 back-to-back 4x256b LDLSTMBs;
        # the slow QPPU holds each done, later instructions pile up behind
        # the waiting-fifo gate while the fast counters accumulate.
        emit_test("umma_directed_ldlstmb_4x256b_x8_qppu${qp}_done_delay_test",
                  undef, [
            "req_num = 8",
            (map { ldlstmb_fields($_, {
                wg_cnt => 0, group_number => 0,
                shape => 1, multicast => 0, decompress => 0,
                mb_addr => 64 * ($_ % 8),
            }) } 0 .. 7),
            "qppu${qp}_ldlstmb_rd_done_latency = 200",
            "src_req_done_latency_cycles = 0",
        ], "directed");

        # MBSHIFT + slow done: same AND-gate structure on the mbshift side.
        emit_test("umma_directed_mbshift_x8_qppu${qp}_done_delay_test",
                  undef, [
            "req_num = 8",
            (map { mbshift_fields($_, {
                wg_cnt => 0, group_number => 0, qppu_id => 0,
                mb_addr => 64 * ($_ % 8),
            }) } 0 .. 7),
            "qppu${qp}_mbshift_rd_done_latency = 200",
            "src_req_done_latency_cycles = 0",
        ], "directed");

        # MBSHIFT + slow taken: the src-req taken is this QPPU's request
        # handshake credit; holding it stalls the MBSHIFT issue path.
        emit_test("umma_directed_mbshift_x8_qppu${qp}_taken_delay_test",
                  undef, [
            "req_num = 8",
            (map { mbshift_fields($_, {
                wg_cnt => 0, group_number => 0, qppu_id => 0,
                mb_addr => 64 * ($_ % 8),
            }) } 0 .. 7),
            "qppu${qp}_mbshift_taken_delay = 100",
            "src_req_done_latency_cycles = 0",
        ], "directed");
    }

    # ---- Alternating LDLSTMB/MBSHIFT with one slow QPPU done ----
    # 2 wgcnt x 8 group_id x 8 slow-config = 128 directed tests. Each test
    # fixes one group_id and one wg_cnt, then issues 60 instructions that
    # strictly alternate G_LDLSTMB (shape=2, 128x128b: its core requests
    # sweep all four QPPU partitions so the done fans out to every
    # qppu_done_q) and G_MBSHIFT. The slow config holds exactly one QPPU's
    # done return (LDLSTMB or MBSHIFT path) at 500 cycles while the other
    # three QPPUs return immediately, so every waiting-fifo AND input is
    # the blocking one in some test and the fast counters accumulate while
    # the instruction waits behind the slow QPPU.
    # slow 0..3 = qppu<N>_ldlstmb_rd_done_latency = 500 (MBSHIFT normal)
    # slow 4..7 = qppu<N-4>_mbshift_rd_done_latency = 500 (LDLSTMB normal)
    for my $wg (0, 1) {
        for my $grp (0 .. 7) {
            for my $slow (0 .. 7) {
                my $slow_qp  = $slow % 4;
                my $slow_tag = $slow < 4 ? "ldq${slow_qp}" : "mdq${slow_qp}";
                my @f = ("req_num = 60");
                for my $i (0 .. 59) {
                    my $addr = 64 * ($i % 8);
                    if ($i % 2 == 0) {
                        push @f, ldlstmb_fields($i, {
                            wg_cnt => $wg, group_number => $grp,
                            shape => 2, multicast => 0, decompress => 0,
                            mb_addr => $addr,
                        });
                    }
                    else {
                        push @f, mbshift_fields($i, {
                            wg_cnt => $wg, group_number => $grp,
                            qppu_id => 0, mb_addr => $addr,
                        });
                    }
                }
                if ($slow < 4) {
                    push @f, "qppu${slow_qp}_ldlstmb_rd_done_latency = 500";
                }
                else {
                    push @f, "qppu${slow_qp}_mbshift_rd_done_latency = 500";
                }
                push @f, "src_req_done_latency_cycles = 0";
                emit_test("umma_directed_ldlstmb_mbshift_alt_wg${wg}_grp${grp}_slow_${slow_tag}_test",
                          undef, \@f, "directed");
            }
        }
    }

    # ---- LDLSTMB CBData credit hold (TP_028) ----
    emit_test("umma_directed_ldlstmb_cbdata_credit_hold_test", undef, [
        "req_num = 3",
        ldlstmb_fields(0, { wg_cnt => 0, shape => 2, multicast => 0, decompress => 0 }),
        ldlstmb_fields(1, { wg_cnt => 0, shape => 2, multicast => 0, decompress => 0 }),
        ldlstmb_fields(2, { wg_cnt => 0, shape => 2, multicast => 0, decompress => 0 }),
        "TrRam_throttle_cycle = 150",
        "src_req_done_latency_cycles = 0",
    ], "directed");

    # ---- Source-request stall-resource matrix ----
    for my $resource ('A', 'B', 'Meta', 'SFA', 'SFB') {
        my $rid = $stall_res_val{$resource};
        my $tag = lc($resource);
        emit_test("umma_directed_src_stall_${tag}_test", undef, [
            "req_num = 1",
            umma_fields(0, resolve_dmode('S4x1F', resolve_dtype(
                ($resource eq 'SFA' || $resource eq 'SFB') ? 'mxf8f6f4' : 'f16',
                { n_size=>4, aloc=>0, acc=>0, sp=>($resource eq 'Meta' ? 1 : 0), bs=>(($resource eq 'SFA' || $resource eq 'SFB') ? 1 : 0) }
            ))),
            "src_req_stall_resource = $rid",
            "src_req_done_latency_cycles = 20",
        ], "directed");
    }
    emit_test("umma_directed_src_stall_ldlstmb_test", undef, [
        "req_num = 1", ldlstmb_fields(0, { wg_cnt=>0, shape=>2, multicast=>0, decompress=>0 }),
        "src_req_stall_resource = $stall_res_val{LDLSTMB}", "src_req_done_latency_cycles = 20",
    ], "directed");
    emit_test("umma_directed_src_stall_remoteb_test", undef, [
        "req_num = 1", umma_fields(0, resolve_dmode('D2x2F', { n_size=>16, aloc=>0, acc=>0, sp=>0, bs=>0 })),
        "src_req_stall_resource = $stall_res_val{RemoteB}", "src_req_done_latency_cycles = 20",
    ], "directed");

    # ---- Source-request stall-resource LATENCY GRADIENT ----
    # The matrix above only ever used the fixed depth 20. These sweep the
    # hold depth per resource so the RTL sees short (2), deep (200, past
    # most FIFO/credit pools) and max-hold (1000, watchdog-scale) stalls.
    # Each resource uses its own stimulus shape (SFA/SFB need MX+bs, Meta
    # needs sp, LDLSTMB is an LDLSTMB op, RemoteB needs a 2WG UMMA).
    # Test names carry _stall_lat<N>_ so emit_test preserves the authored
    # latency instead of rewriting it to the fixed 20 policy.
    for my $lat (2, 200, 1000) {
        for my $resource ('A', 'B', 'Meta', 'SFA', 'SFB') {
            my $rid = $stall_res_val{$resource};
            my $tag = lc($resource);
            emit_test("umma_directed_src_stall_${tag}_stall_lat${lat}_test", undef, [
                "req_num = 2",
                umma_fields(0, resolve_dmode('S4x1F', resolve_dtype(
                    ($resource eq 'SFA' || $resource eq 'SFB') ? 'mxf8f6f4' : 'f16',
                    { n_size=>4, aloc=>0, acc=>0, sp=>($resource eq 'Meta' ? 1 : 0), bs=>(($resource eq 'SFA' || $resource eq 'SFB') ? 1 : 0) }
                ))),
                umma_fields(1, resolve_dmode('S4x1F', resolve_dtype(
                    ($resource eq 'SFA' || $resource eq 'SFB') ? 'mxf8f6f4' : 'f16',
                    { n_size=>4, aloc=>0, acc=>0, sp=>($resource eq 'Meta' ? 1 : 0), bs=>(($resource eq 'SFA' || $resource eq 'SFB') ? 1 : 0) }
                ))),
                "instr_gap_cycle = 0",
                "src_req_stall_resource = $rid",
                "src_req_done_latency_cycles = $lat",
            ], "directed");
        }
        emit_test("umma_directed_src_stall_ldlstmb_stall_lat${lat}_test", undef, [
            "req_num = 4",
            ldlstmb_fields(0, { wg_cnt=>0, shape=>2, multicast=>0, decompress=>0 }),
            ldlstmb_fields(1, { wg_cnt=>0, shape=>2, multicast=>0, decompress=>0 }),
            ldlstmb_fields(2, { wg_cnt=>0, shape=>2, multicast=>0, decompress=>0 }),
            ldlstmb_fields(3, { wg_cnt=>0, shape=>2, multicast=>0, decompress=>0 }),
            "instr_gap_cycle = 0",
            "src_req_stall_resource = $stall_res_val{LDLSTMB}", "src_req_done_latency_cycles = $lat",
        ], "directed");
        emit_test("umma_directed_src_stall_remoteb_stall_lat${lat}_test", undef, [
            "req_num = 2",
            umma_fields(0, resolve_dmode('D2x2F', { n_size=>16, aloc=>0, acc=>0, sp=>0, bs=>0 })),
            umma_fields(1, resolve_dmode('D2x2F', { n_size=>16, aloc=>0, acc=>0, sp=>0, bs=>0 })),
            "instr_gap_cycle = 0",
            "src_req_stall_resource = $stall_res_val{RemoteB}", "src_req_done_latency_cycles = $lat",
        ], "directed");
    }

    # ---- TEMBAR 2WG direct PPU (TP_045) ----
    emit_test("umma_directed_tembar_2wg_local_test", undef, [
        "req_num = 2",
        umma_fields(0, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        tembar_fields(1, { wg_cnt => 1 }),
        "src_req_done_latency_cycles = 0",
    ], "directed");

    # ---- TEMBAR 1WG/2WG independence (TP_046) ----
    emit_test("umma_directed_tembar_wgcnt_independence_test", undef, [
        "req_num = 4",
        umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        umma_fields(1, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0 })),
        tembar_fields(2, { wg_cnt => 0 }),
        tembar_fields(3, { wg_cnt => 1 }),
        "src_req_done_latency_cycles = 0",
    ], "directed");



    # ---- Completion sweep: legal d-mode x dtype representatives ----
    for my $dm ('S1x4F', 'S2x2F', 'S4x1H', 'S4x1F', 'D2x2F', 'D4x1H', 'D4x1F') {
        for my $dt (sort { $kind_val{$a} <=> $kind_val{$b} } keys %kind_val) {
            # MX kinds require ws=0 and M=128/256. 2WG sparse M=128 is illegal.
            next if ($dt eq 'mxf8f6f4' || $dt eq 'mxf4') &&
                    !($dm eq 'S4x1F' || $dm eq 'D2x2F' || $dm eq 'D4x1F');
            my $dm_lc = lc($dm);
            my $bs = $dt eq 'mxf8f6f4' ? 1 : $dt eq 'mxf4' ? 2 : 0;
            emit_test("umma_directed_mode_dtype_${dm_lc}_${dt}_test", undef, [
                "req_num = 1",
                umma_fields(0, resolve_dmode($dm, resolve_dtype($dt, {
                    n_size => 4, aloc => 0, acc => 0, bs => $bs,
                    a_type => 0, b_type => 0, d_type => 0,
                }))),
            ], "directed");
        }
    }

    # Keep the large format crosses separately selectable in regressions.
    for my $dt (sort keys %type_edge_overflow) {
        my $rows = delete $type_edge_overflow{$dt};
        my @f = ("req_num = " . scalar(@$rows));
        for my $i (0 .. $#$rows) {
            push @f, umma_fields($i, $rows->[$i]);
        }
        emit_test("umma_directed_type_edges_${dt}_test", undef, \@f, "directed");
    }

    # ---- Completion sweep: WS keep/reuse and buffer selection ----
    for my $bsel (0..3) {
        for my $profile ([0,0], [1,0], [1,1], [0,1]) {
            my ($keep, $reuse) = @$profile;
            emit_test("umma_directed_ws_keep${keep}_reuse${reuse}_bsel${bsel}_test", undef, [
                "req_num = 1",
                umma_fields(0, resolve_dmode('S2x2F', {
                    n_size => 4, aloc => 0, acc => 0, bs => 0,
                    b_keep => $keep, b_reuse => $reuse,
                    b_buf_sel => $bsel, max_shift => 1, mask_data => 0,
                })),
            ], "directed");
        }
    }

    # ---- Completion sweep: ISA fields exposed by Plusargs.pl ----
    for my $sp_sel (0,1) {
        for my $bs_type (0,1) {
            emit_test("umma_directed_isa_field_sp_sel${sp_sel}_bs_type${bs_type}_test", undef, [
                "req_num = 1",
                umma_fields(0, resolve_dmode('S4x1F', resolve_dtype($bs_type ? 'mxf8f6f4' : 'f16', {
                    n_size => 4, aloc => 0, acc => 0, sp => 1,
                    sp_sel => $sp_sel, bs => $bs_type, bs_type => $bs_type,
                }))),
            ], "directed");
        }
    }
    # Per-kind scalar type-value closure.  Each legal a_type, b_type and
    # d_type value is represented at least once for its kind.
    my %legal_type_values = (
        f16 => {
            a_type => [0,1],
            b_type => [0,1],
            d_type => [0,1],
        },
        tf32 => {
            a_type => [2],
            b_type => [2],
            d_type => [1],
        },
        i8 => {
            a_type => [0,1],
            b_type => [0,1],
            d_type => [2],
        },
        f8f6f4 => {
            a_type => [0,1,3,4,5],
            b_type => [0,1,3,4,5],
            d_type => [1],
        },
        mxf8f6f4 => {
            a_type => [0,1,3,4,5],
            b_type => [0,1,3,4,5],
            d_type => [1],
        },
        mxf4 => {
            a_type => [1],
            b_type => [1],
            d_type => [1],
        },
    );

    for my $dt (qw(f16 tf32 i8 f8f6f4 mxf8f6f4 mxf4)) {
        for my $type_field ('a_type', 'b_type', 'd_type') {
            for my $value (
                @{$legal_type_values{$dt}{$type_field}}
            ) {
                my %x = (
                    n_size => 4,
                    aloc   => 0,
                    acc    => 0,

                    bs => (
                        $dt eq 'mxf8f6f4' ? 1 :
                        $dt eq 'mxf4'     ? 2 :
                                        0
                    ),
                    decompress => -1,
                );

                $x{$type_field} = $value;

                emit_test(
                    "umma_directed_kind_type_value_"
                    . "${dt}_${type_field}${value}_test",
                    undef,
                    [
                        "req_num = 1",
                        umma_fields(
                            0,
                            resolve_dmode(
                                'S4x1F',
                                resolve_dtype($dt, \%x)
                            )
                        ),
                    ],
                    "directed"
                );
            }
        }
    }
    for my $neg_a (0,1) {
        for my $neg_b (0,1) {
            emit_test("umma_directed_isa_field_aneg${neg_a}_bneg${neg_b}_test", undef, [
                "req_num = 1",
                umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, bs => 0, a_neg => $neg_a, b_neg => $neg_b })),
            ], "directed");
        }
    }
    for my $mask (0,1) {
        for my $clamp (0,1) {
            emit_test("umma_directed_isa_field_mask${mask}_clamp${clamp}_test", undef, [
                "req_num = 1",
                # S4x1F is ws=0, so mask_data is the rmask (row mask), not the
                # cmask descriptor. Keep the legacy literal rmask values; the
                # cmask non_zero_mask bit is only meaningful when ws=1.
                umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, bs => 0, mask_en => $mask, mask_data => ($mask ? 255 : 0), int_clamp => $clamp, dscale => 3 })),
            ], "directed");
        }
    }

    # ---- UMMA WS cmask descriptor closure ----
    # Cmask is active only for 1WG WS modes.  N=256 gives the largest legal
    # sub-mask in each supported geometry:
    #   S1x4F: four 64-column sub-masks, legal offset 0..63
    #   S2x2F: two 128-column sub-masks, legal offset 0..127
    #
    # The boundary matrix closes:
    #   initial masked/nonmasked state
    #   masked atom size 1/256
    #   nonmasked atom size 1/256
    #   offset minimum / d-mode-specific legal maximum
    my @cmask_modes = (
        ['S1x4F', 4],
        ['S2x2F', 2],
    );
    for my $mode (@cmask_modes) {
        my ($dm, $submask_num) = @$mode;
        my $dm_lc = lc($dm);

        # One multi-instruction boundary test per dmode: the whole
        # state x mask x nonmask x offset cross is flattened into consecutive
        # requests instead of one test per corner.
        #   mask/nonmask sizes and offset each sweep the field corners and
        #   geometric midpoints, e.g. 1 / 32 / 128 / 256 for atom sizes
        #   (encoding 0/31/127/255) and 0 / 32 / 128 / 255 for offsets.
        my @boundary_reqs;
        push @boundary_reqs, "req_num = 128";
        my $req_idx = 0;
        for my $initial_state (0, 1) {
            for my $mask_size (1, 32, 128, 256) {
                for my $nonmask_size (1, 32, 128, 256) {
                    # offset field is [7:0] per sub-mask: 0 = start at column
                    # 0, 255 = saturated (clamps to atom_size in RTL).
                    for my $offset (0, 32, 128, 255) {
                        my @offsets = (0, 0, 0, 0);
                        my @states  = (0, 0, 0, 0);
                        for my $sid (0..$submask_num-1) {
                            $offsets[$sid] = $offset;
                            $states[$sid]  = $initial_state;
                        }
                        my $desc = build_cmask_desc(
                            offsets      => \@offsets,
                            states       => \@states,
                            mask_size    => $mask_size,
                            nonmask_size => $nonmask_size,
                            non_zero     => 1,
                        );
                        push @boundary_reqs, umma_fields($req_idx, resolve_dmode($dm, {
                            n_size => 32, aloc => 0, acc => 0,
                            sp => 0, bs => 0, mask_en => 1,
                            mask_data => $desc,
                        }));
                        $req_idx++;
                    }
                }
            }
        }
        emit_test(
            "umma_directed_cmask_boundary_${dm_lc}_all_test",
            undef,
            \@boundary_reqs,
            "directed"
        );

        # Randomized cross: every sub-mask gets an independently drawn
        # state / offset / mask_size / nonmask_size combination, flattened
        # into one multi-instruction test.  Complements the uniform
        # boundary cross above, where all sub-masks share one corner value.
        my @cross_descs = (
            # sid0: state1 offset1   m1    n256
            [[1, 0, 0, 0], [1, 0, 0, 0], 1,   256],
            # sid0: state0 offset255 m32   n1
            [[0, 0, 0, 0], [255, 0, 0, 0], 32, 1],
            # sid0: state1 offset128 m256  n32
            [[1, 0, 0, 0], [128, 0, 0, 0], 256, 32],
            # sid0: state0 offset32  m128  n128
            [[0, 0, 0, 0], [32, 0, 0, 0], 128, 128],
        );
        my @cross_reqs;
        push @cross_reqs, "req_num = " . scalar(@cross_descs);
        my $cross_idx = 0;
        for my $cd (@cross_descs) {
            my ($states, $offsets, $ms, $nms) = @$cd;
            my $desc = build_cmask_desc(
                offsets      => $offsets,
                states       => $states,
                mask_size    => $ms,
                nonmask_size => $nms,
                non_zero     => 1,
            );
            push @cross_reqs, umma_fields($cross_idx, resolve_dmode($dm, {
                n_size => 32, aloc => 0, acc => 0,
                sp => 0, bs => 0, mask_en => 1,
                mask_data => $desc,
            }));
            $cross_idx++;
        }
        emit_test(
            "umma_directed_cmask_cross_${dm_lc}_all_test",
            undef,
            \@cross_reqs,
            "directed"
        );

        # Final UOP cmask result classes: all-zero, all-one and mixed,
        # flattened into one multi-instruction test.
        my @zero_offsets = (0, 0, 0, 0);
        my @zero_states  = (0, 0, 0, 0);
        my $zero_desc = build_cmask_desc(
            offsets => \@zero_offsets, states => \@zero_states,
            mask_size => 1, nonmask_size => 1, non_zero => 0,
        );

        my @one_states = (0, 0, 0, 0);
        $one_states[$_] = 1 for 0..$submask_num-1;
        my $one_desc = build_cmask_desc(
            offsets => \@zero_offsets, states => \@one_states,
            mask_size => 256, nonmask_size => 1, non_zero => 1,
        );

        my @mixed_offsets = (0, 0, 0, 0);
        my @mixed_states  = (0, 0, 0, 0);
        for my $sid (0..$submask_num-1) {
            $mixed_offsets[$sid] = $sid;
            $mixed_states[$sid]  = $sid % 2;
        }
        my $mixed_desc = build_cmask_desc(
            offsets => \@mixed_offsets, states => \@mixed_states,
            mask_size => 1, nonmask_size => 1, non_zero => 1,
        );

        my @pattern_reqs;
        push @pattern_reqs, "req_num = 3";
        my @patterns = (
            [0, $zero_desc],
            [1, $one_desc],
            [2, $mixed_desc],
        );
        for my $pattern (@patterns) {
            my ($idx, $desc) = @$pattern;
            push @pattern_reqs, umma_fields($idx, resolve_dmode($dm, {
                n_size => 32, aloc => 0, acc => 0,
                sp => 0, bs => 0, mask_en => 1,
                mask_data => $desc,
            }));
        }
        emit_test(
            "umma_directed_cmask_pattern_${dm_lc}_all_test",
            undef,
            \@pattern_reqs,
            "directed"
        );

        # One selected sub-mask starts masked while every other active sub-mask
        # starts with a 256-column nonmasked atom.  This makes each legal
        # dmode x submask_id bin independently observable.  All submask_id
        # selections are flattened into one multi-instruction test.
        my @submask_reqs;
        push @submask_reqs, "req_num = $submask_num";
        for my $target_sid (0..$submask_num-1) {
            my @states = (0, 0, 0, 0);
            $states[$target_sid] = 1;
            my $desc = build_cmask_desc(
                offsets => \@zero_offsets, states => \@states,
                mask_size => 1, nonmask_size => 256, non_zero => 1,
            );
            push @submask_reqs, umma_fields($target_sid, resolve_dmode($dm, {
                n_size => 32, aloc => 0, acc => 0,
                sp => 0, bs => 0, mask_en => 1,
                mask_data => $desc,
            }));
        }
        emit_test(
            "umma_directed_cmask_submask_${dm_lc}_all_test",
            undef,
            \@submask_reqs,
            "directed"
        );
    }

    for my $id (0..3) {
        emit_test("umma_directed_isa_field_scale_ids${id}_test", undef, [
            "req_num = 1",
            umma_fields(0, resolve_dmode('S4x1F', resolve_dtype('mxf8f6f4', {
                n_size => 4, aloc => 0, acc => 0, bs => 1,
                sfa_id => $id, sfb_id => $id,
                meta_mb_addr => 128 + $id, sfa_mb_addr => 256 + $id,
                sfb_mb_addr => 384 + $id, d_mb_addr => 512 + $id,
            }))),
        ], "directed");
    }

    # M01/M02: cross scale IDs at N=64 and compare dense with sparse
    # while holding SFB_ID and the B descriptor fixed.
    for my $id (0..3) {
        my @f = ("req_num = 5");
        for my $i (0..4) {
            my $sfb = $i == 4 ? 0 : $i;
            push @f, umma_fields($i, resolve_dmode('S4x1F', resolve_dtype('mxf8f6f4', {
                n_size => 8, aloc => 0, acc => 0, bs => 1,
                sp => $i == 4 ? 1 : 0, a_type => 0, b_type => 0, b_neg => 0,
                a_trans => 0, b_trans => 0, a_reuse => 0, b_reuse => 0,
                b_ls_desc => ((4 << 32) | (4 << 16) | 32),
                sfa_id => $id, sfb_id => $sfb,
                meta_mb_addr => 128, sfa_mb_addr => 256,
                sfb_mb_addr => 384, d_mb_addr => 0,
            })));
        }
        emit_test("umma_corner_mx_scale_ids_sfa${id}_test", undef, \@f, "directed");
    }

    # ---- Completion sweep: B ring wrap, ordered pairs and backpressure ----
    for my $start (0..3) {
        my @f = ("req_num = 5");
        for my $i (0..4) {
            my $buf = ($start + $i) % 4;
            push @f, umma_fields($i, resolve_dmode('S1x4F', {
                n_size => 4, aloc => 0, acc => 0, bs => 0,
                b_buf_sel => $buf, b_ls_desc => 64 * $i,
            }));
        }
        push @f, "qppu0_tr_read_gap_cycle = 0";
        emit_test("umma_directed_b_ring_wrap_start${start}_test", undef, \@f, "directed");
    }
    for my $fail_qppu (0..3) {
        my @f = ("req_num = 4");
        for my $i (0..3) {
            push @f, umma_fields($i, resolve_dmode('S1x4F', {
                n_size => 4, aloc => 0, acc => 0, bs => 0,
                qppu_id => $i, b_buf_sel => $i, b_ls_desc => 64 * $i,
            }));
        }
        push @f, "qppu${fail_qppu}_tr_read_gap_cycle = 64";
        emit_test("umma_directed_b_ring_fail_qppu${fail_qppu}_test", undef, \@f, "directed");
    }

    # ---- Completion sweep: B sub-buffer ring address wrap per d_mode ----
    # RTL ring (gc_ppu_mma_b_read_ctrl.sv:681-798): each UMMA bumps its
    # p_buf_sel start addr by total B lanes (per-quad = N*8 lanes for 1x4/d_*,
    # N*8/2 for s_2x2, *4/2 for sp). Start addr wraps by ONE subtract when
    # >= sub-buffer vaddr_max (b_read_ctrl.sv:706-708: max = 128 /
    # quadrant_num / sub_buf_num; sub_buf_num=1 -> 128 for non-ws modes; WS
    # S1x4F n=16 -> sub_buf_num=2 (max 32), S2x2F n=8 -> sub_buf_num=4
    # (max 16)). 10 back-to-back instructions per d_mode keep the ring
    # spinning so the start/end pointers wrap multiple times (2x-5x per
    # test). This is the A5 corner: once start >= 2*vaddr_max the one-shot
    # subtract (b_read_ctrl.sv:706-708) plus the second one-shot subtract in
    # b_buffer_paddr() (uop_issue_ctrl.sv:556-564) cannot fold the address
    # back into [0, vaddr_max), so paddr crosses the sub-buffer boundary.
    # The existing b_ring_wrap_start* tests never wrap the address (S1x4F
    # n=4 advances only 2 lanes per instr -> b_buf_sel rotation only).
    # WS b_buf_sel additionally selects among 2/4 physical sub buffers:
    # S1x4F n=16 -> {0, v_buf_sel[1]} (bsel0->p0, bsel2->p1), S2x2F n=8 ->
    # v_buf_sel (bsel0->p0, bsel3->p3), so those variants also exercise the
    # physical sub-buffer selection with the smaller-max wrap arithmetic.
    my @wrap_dmode_specs = (
        ['S1x4F' => { n_size => 16, b_buf_sel => 0 }],
        ['S1x4F' => { n_size => 16, b_buf_sel => 2 }],
        ['S2x2F' => { n_size => 8,  b_buf_sel => 0 }],
        ['S2x2F' => { n_size => 8,  b_buf_sel => 3 }],
        ['S4x1H' => { n_size => 16, sp => 1 }],
        ['S4x1F' => { n_size => 32 }],
        ['D2x2F' => { n_size => 32 }],
        ['D4x1H' => { n_size => 32, sp => 1 }],
        ['D4x1F' => { n_size => 32 }],
    );
    for my $spec (@wrap_dmode_specs) {
        my ($dm, $extra) = @$spec;
        my %cfg = (%$extra, aloc => 0, acc => 0, bs => 0);
        my @f = ("req_num = 10");
        for my $i (0..9) {
            $cfg{b_ls_desc} = 48 * $i;
            push @f, umma_fields($i, resolve_dmode($dm, { %cfg }));
        }
        my $dm_lc = lc($dm);
        my $tag = $dm_lc;
        $tag .= "_bsel$extra->{b_buf_sel}" if defined $extra->{b_buf_sel};
        emit_test("umma_directed_b_ring_dmode_${tag}_wrap10_test", undef, \@f, "directed");
    }

    # ---- A2 corner: same-set 1WG + 2WG concurrent retire (use_cnt OR-dec) ----
    # gc_ppu_mma_instr_read_ctrl.sv:1401-1403: umma_a_set_0_use_cnt_dec =
    # ((one_wg_umma_inst_done & !set_id) | (two_wg_umma_inst_done & !set_id));
    # the same OR-dec shape is replicated on 6 counters (a/meta/sfa x set0/1,
    # :1401/1420/1446/1462/1485/1501). If a 1WG (wg_cnt=0) and a 2WG
    # (wg_cnt=1) UMMA that own the SAME a_set retire in the SAME cycle, the
    # counter is decremented once instead of twice; a_stream keeps the set
    # over-allocated and the 3-bit use_cnt wraps after enough leaks
    # (set_available false-true / stall). Drive: 10 iterations of a
    # back-to-back {1WG, 2WG} pair on the SAME a set (a_keep=1 so set0 stays
    # owned, a_reuse=1 so the second instruction reuses set0), same dmode so
    # both retire through the same path, and instr_gap_cycle=0 to maximize
    # the same-cycle retire window.
    {
        my @f = ("req_num = 20", "instr_gap_cycle = 0");
        for my $i (0..9) {
            # 1WG owner of a set 0
            push @f, umma_fields(2*$i, resolve_dmode('S4x1F', {
                n_size => 4, aloc => 0, acc => 0, bs => 0,
                wg_cnt => 0, a_keep => 1, a_reuse => 1,
                a_ls_desc => 64 * $i, b_ls_desc => 48 * $i,
            }));
            # 2WG reusing the same a set 0, same b buffer (same set pressure)
            push @f, umma_fields(2*$i+1, resolve_dmode('S4x1F', {
                n_size => 4, aloc => 0, acc => 0, bs => 0,
                wg_cnt => 1, a_keep => 1, a_reuse => 1,
                a_ls_desc => 64 * $i, b_ls_desc => 48 * $i,
            }));
        }
        emit_test("umma_directed_a2_usecnt_same_set_1wg2wg_test", undef, \@f, "directed");
    }

    # ---- A4/A6 corner: remote uop issued before peer B data arrives ----
    # gc_ppu_mma_uop_issue_check.sv:806: the 2WG remote uop start offset only
    # adds n_size_adj[1:0] (2-bit truncation), so a 2WG D2x2F with
    # n_size>>1 & ~3 != 0 (e.g. n_size=16 -> n_size_adj=8 -> [1:0]=0) starts
    # the second WG at the wrong sfb_set_offset. Needs a 2-PPU topology so a
    # remote uop exists. Combined with src_req_stall_resource=7 (RemoteB) and
    # a done latency, the remote uop is issued while the peer B beat is
    # still in flight, which also stresses the half-fixed A4 shape
    # (center_b_buffer.sv:657 pop is now !empty-gated but a dropped pop is
    # not back-pressured; data shifts by one uop).
    # Run in dut_dppu_2ppu mode via the dut_dppu_2ppu=1 plusarg knob.
    {
        my @f = ("req_num = 8", "dut_dppu_2ppu = 0",
                 "src_req_stall_resource = 7", "src_req_done_latency_cycles = 20");
        for my $i (0..7) {
            push @f, umma_fields($i, resolve_dmode('D2x2F', {
                n_size => 16, aloc => 0, acc => 0, bs => 0,
                wg_cnt => 1, b_ls_desc => 48 * $i,
            }));
        }
        emit_test("umma_directed_remote_2wg_d2x2f_peerb_stall_test", undef, \@f, "directed");
    }

    # ---- Completion sweep: A/Meta/SFA reuse domains ----
    for my $domain ('a', 'meta', 'sfa') {
        for my $hit (0, 1) {
            # Both are legal lane-0 addresses:
            # 256 = {laneID=0, columnID=256}
            # 384 = {laneID=0, columnID=384}
            my $addr0 = 256;
            my $addr1 = $hit ? 256 : 384;

            my %p0 = (
                n_size    => 4,
                aloc      => 0,
                acc       => 0,
                bs        => ($domain eq 'sfa' ? 1 : 0),
                a_keep    => 1,
                d_mb_addr => 0,
            );

            my %p1 = (
                n_size    => 4,
                aloc      => 0,
                acc       => 0,
                bs        => ($domain eq 'sfa' ? 1 : 0),
                a_keep    => 1,
                a_reuse   => 1,
                d_mb_addr => 0,
            );

            if ($domain eq 'a') {
                $p0{a_ls_desc} = $addr0;
                $p1{a_ls_desc} = $addr1;
            }

            if ($domain eq 'meta') {
                $p0{sp} = 1;
                $p1{sp} = 1;
                $p0{meta_mb_addr} = $addr0;
                $p1{meta_mb_addr} = $addr1;
            }

            if ($domain eq 'sfa') {
                $p0{sfa_mb_addr} = $addr0;
                $p1{sfa_mb_addr} = $addr1;
                $p0{kind} = 4;
                $p1{kind} = 4;
            }

            emit_test(
                "umma_directed_${domain}_reuse_"
                    . ($hit ? 'hit' : 'miss')
                    . "_addr_test",
                undef,
                [
                    "req_num = 2",
                    umma_fields(0, resolve_dmode('S4x1F', \%p0)),
                    umma_fields(1, resolve_dmode('S4x1F', \%p1)),
                ],
                "directed"
            );
        }
    }

    # ---- Completion sweep: Center-B traffic profiles ----
    for my $profile ('local_ready','peer_delayed','peer_blocked','mixed_traffic') {
        my @f = ("req_num = 4");
        for my $i (0..3) {
            push @f, umma_fields($i, resolve_dmode('D2x2F', {
                n_size => 16, aloc => 0, acc => 0, bs => 0,
                qppu_id => $i, group_number => ($i % 2), b_ls_desc => 128 * $i,
            }));
        }
        push @f, ($profile eq 'local_ready') ? "qppu0_tr_read_gap_cycle = 0"
               : ($profile eq 'peer_delayed') ? "qppu2_tr_read_gap_cycle = 16"
               : ($profile eq 'peer_blocked') ? "qppu2_tr_read_gap_cycle = 128"
               : "TrRam_throttle_cycle = 8";
        emit_test("umma_directed_center_b_${profile}_test", undef, \@f, "directed");
    }


    # ---- Concrete coverage for previously plan-only Directed categories ----
    emit_test("umma_decode_wgcnt_input_path_sweep_test", undef, [
        "req_num = 4",
        ldlstmb_fields(0, { wg_cnt=>0, group_number=>0, qppu_id=>0, mb_addr=>256, shape=>2 }),
        mbshift_fields(1, { wg_cnt=>1, group_number=>1, qppu_id=>1, mb_addr=>504 }),
        tembar_fields(2, { wg_cnt=>0, group_number=>0, qppu_id=>2, local_bwg_id=>0, mbar_addr=>64, wg_mask=>3 }),
        umma_fields(3, resolve_dmode('D2x2F', { n_size=>4, aloc=>0, acc=>0, sp=>0, bs=>0, group_number=>1, qppu_id=>3 })),
    ], "directed");

    emit_test("umma_decode_ldlstmb_control_fields_sweep_test", undef, [
        "req_num = 12",

        # wg_cnt=0
        ldlstmb_fields(0,  { wg_cnt=>0, shape=>0, multicast=>0 }), # 128x256b, none
        ldlstmb_fields(1,  { wg_cnt=>0, shape=>1, multicast=>0 }), # 4x256b,   none
        ldlstmb_fields(2,  { wg_cnt=>0, shape=>2, multicast=>0 }), # 128x128b, none
        ldlstmb_fields(3,  { wg_cnt=>0, shape=>3, multicast=>1 }), # 64x128b,  2x2_02_13
        ldlstmb_fields(4,  { wg_cnt=>0, shape=>3, multicast=>2 }), # 64x128b,  2x2_01_23
        ldlstmb_fields(5,  { wg_cnt=>0, shape=>4, multicast=>3 }), # 32x128b,  1x4

        # wg_cnt=1
        ldlstmb_fields(6,  { wg_cnt=>1, shape=>0, multicast=>0 }), # 128x256b, none
        ldlstmb_fields(7,  { wg_cnt=>1, shape=>1, multicast=>0 }), # 4x256b,   none
        ldlstmb_fields(8,  { wg_cnt=>1, shape=>2, multicast=>0 }), # 128x128b, none
        ldlstmb_fields(9,  { wg_cnt=>1, shape=>3, multicast=>1 }), # 64x128b,  2x2_02_13
        ldlstmb_fields(10, { wg_cnt=>1, shape=>3, multicast=>2 }), # 64x128b,  2x2_01_23
        ldlstmb_fields(11, { wg_cnt=>1, shape=>4, multicast=>3 }), # 32x128b,  1x4
    ], "directed");

    # ---- ISA Decode: LDLSTMB full field-value sweep ----
    # decompress=3 is reserved; exercise only legal values 0/1/2. One
    # instruction per (wg_cnt, shape/multicast family, decompress) keeps the
    # sweep entirely ISA-legal.
    # Every remaining field also flips across the stream:
    #   mb_addr  : 4 legal column values (0/128/256/504)
    #   ls_desc  : legal swizzle encodings [63:61] in {0,1,2,4,6}, with
    #              non-zero legal LBO/SBO values
    #   group_number : 0/1/2/3 cycled
    #   qppu_id  : 0..3 cycled
    #   age      : 0 and large (32) alternated
    {
        my @combos = (
            # [wg_cnt, shape, multicast]
            [0, 0, 0], [0, 1, 0], [0, 2, 0], [0, 3, 1], [0, 3, 2], [0, 4, 3],
            [1, 0, 0], [1, 1, 0], [1, 2, 0], [1, 3, 1], [1, 3, 2], [1, 4, 3],
        );
        my @swizzles = (0, 1, 2, 4, 6);          # ls_desc[63:61] legal set
        my @mb_addrs = (0, 128, 256, 504);
        my @dc_sweep;
        my $idx = 0;
        for my $dc (0, 1, 2) {
            for my $c (@combos) {
                my ($wg, $shape, $mc) = @$c;
                push @dc_sweep, ldlstmb_fields($idx, {
                    wg_cnt => $wg, shape => $shape, multicast => $mc,
                    decompress => $dc,
                    mb_addr => $mb_addrs[$idx % scalar(@mb_addrs)],
                    # ls_desc[63:61]=swizzle, LBO=1, SBO=4 and base varies
                    # while base+3*LBO/base+3*SBO remain inside 0..511.
                    ls_desc => ($swizzles[$idx % scalar(@swizzles)] << 61)
                             | (4 << 32) | (1 << 16)
                             | (64 + 16 * ($idx % 8)),
                    group_number => ($idx % 4), qppu_id => ($idx % 4),
                    age => ($idx % 2) ? 32 : 0,
                });
                $idx++;
            }
        }
        emit_test("umma_decode_ldlstmb_decompress_sweep_test", undef, [
            "req_num = $idx", @dc_sweep,
        ], "directed");
    }
    emit_test("umma_decode_mbshift_wgcnt_path_sweep_test", undef, [
        "req_num = 2",
        mbshift_fields(0, { wg_cnt=>0, group_number=>0, qppu_id=>0, mb_addr=>256 }),
        mbshift_fields(1, { wg_cnt=>1, group_number=>1, qppu_id=>1, mb_addr=>504 }),
    ], "directed");
    emit_test("umma_decode_tembar_wgcnt_path_sweep_test", undef, [
        "req_num = 2",
        tembar_fields(0, { wg_cnt=>0, group_number=>0, qppu_id=>0, local_bwg_id=>0, mbar_addr=>64, wg_mask=>1 }),
        tembar_fields(1, { wg_cnt=>1, group_number=>1, qppu_id=>1, local_bwg_id=>1, mbar_addr=>128, wg_mask=>3 }),
    ], "directed");

    # ---- PPU1 copies of directed tests are auto-generated: every ppu0
    # directed test is re-emitted as a "_ppu1_test" copy with
    # psc_umma_ppu1_flow_test (ppu_id=1) by emit_ppu1_clones() at section
    # end. The old hand-written ppu1 D_2x2 subset was removed.

    # ---- Long multi-instruction directed tests (bug-hunting) ----
    # More than 7 instructions, each with a different resource need, long N,
    # and large M. These exercise deep instruction-table occupancy, resource
    # deallocation/reuse, and sustained uop issue across the whole test.
    #
    # Long 4x1-F: WL deltas alternate A-source (LS/MB), sp and bs so each
    # instruction has a distinct resource need while N stays long (N=256).
    # A variant is emitted for every stalled resource (src_req_stall_resource
    # =1..7) with a randomized src_req_done_latency_cycles so all resources are
    # exercised under configurable source-request latency.
    my @stall_order = qw(A B Meta SFA SFB LDLSTMB RemoteB);
    for my $res_name (@stall_order) {
        my $res = $stall_res_val{$res_name};
        my @f = ("req_num = 12",
            umma_fields(0, resolve_dmode('S4x1F', { n_size=>32, aloc=>0, acc=>0, sp=>0, bs=>0 })),
            umma_fields(1, resolve_dmode('D4x1F', resolve_dtype('mxf8f6f4', { n_size=>32, aloc=>1, acc=>0, sp=>0, bs=>1 }))),
            umma_fields(2, resolve_dmode('S4x1F', { n_size=>24, aloc=>1, acc=>0, sp=>1, bs=>0 })),
            umma_fields(3, resolve_dmode('D4x1F', { n_size=>32, aloc=>0, acc=>0, sp=>0, bs=>0 })),
            umma_fields(4, resolve_dmode('S4x1F', resolve_dtype('mxf8f6f4', { n_size=>32, aloc=>0, acc=>0, sp=>1, bs=>1 }))),
            umma_fields(5, resolve_dmode('D4x1F', { n_size=>16, aloc=>1, acc=>0, sp=>0, bs=>0 })),
            umma_fields(6, resolve_dmode('S4x1F', { n_size=>32, aloc=>0, acc=>0, sp=>0, bs=>0 })),
            umma_fields(7, resolve_dmode('D4x1F', resolve_dtype('mxf4', { n_size=>32, aloc=>0, acc=>0, sp=>0, bs=>2 }))),
            umma_fields(8, resolve_dmode('S4x1F', { n_size=>16, aloc=>0, acc=>0, sp=>1, bs=>0 })),
            umma_fields(9, resolve_dmode('D4x1F', { n_size=>32, aloc=>1, acc=>0, sp=>0, bs=>0 })),
            umma_fields(10, resolve_dmode('S4x1F', { n_size=>32, aloc=>1, acc=>0, sp=>0, bs=>0 })),
            umma_fields(11, resolve_dmode('D4x1F', resolve_dtype('mxf8f6f4', { n_size=>32, aloc=>1, acc=>0, sp=>0, bs=>1 }))),
            "src_req_done_latency_cycles = " . ($res * 2),  # deterministic varied latency
            "src_req_stall_resource = $res",
        );
        emit_test("umma_directed_long_burst_4x1f_stall_${res_name}_test", undef, \@f, "directed");
    }

    # Long 4x1-H: sp=1 intrinsic, WG and A-source alternate, N=256.
    for my $res_name (@stall_order) {
        my $res = $stall_res_val{$res_name};
        my @f = ("req_num = 8",
            umma_fields(0, resolve_dmode('S4x1H', { n_size=>32, aloc=>0, acc=>0, sp=>1, bs=>0 })),
            umma_fields(1, resolve_dmode('D4x1H', { n_size=>32, aloc=>1, acc=>0, sp=>1, bs=>0 })),
            umma_fields(2, resolve_dmode('S4x1H', { n_size=>32, aloc=>1, acc=>0, sp=>1, bs=>0 })),
            umma_fields(3, resolve_dmode('D4x1H', { n_size=>32, aloc=>0, acc=>0, sp=>1, bs=>0 })),
            umma_fields(4, resolve_dmode('S4x1H', { n_size=>32, aloc=>0, acc=>0, sp=>1, bs=>0 })),
            umma_fields(5, resolve_dmode('D4x1H', { n_size=>32, aloc=>1, acc=>0, sp=>1, bs=>0 })),
            umma_fields(6, resolve_dmode('S4x1H', { n_size=>32, aloc=>1, acc=>0, sp=>1, bs=>0 })),
            umma_fields(7, resolve_dmode('D4x1H', { n_size=>32, aloc=>0, acc=>0, sp=>1, bs=>0 })),
            "src_req_done_latency_cycles = " . ($res * 2),
            "src_req_stall_resource = $res",
        );
        emit_test("umma_directed_long_burst_4x1h_stall_${res_name}_test", undef, \@f, "directed");
    }

    # Long 2x2-F: WG and A-source alternate, N=256, WS keep/reuse on the
    # S2x2F profile so the B-buffer resource domain is exercised.
    for my $res_name (@stall_order) {
        my $res = $stall_res_val{$res_name};
        my @f = ("req_num = 8",
            umma_fields(0, resolve_dmode('S2x2F', { n_size=>32, aloc=>0, acc=>0, sp=>0, bs=>0, b_buf_sel=>0, max_shift=>0 })),
            umma_fields(1, resolve_dmode('D2x2F', { n_size=>32, aloc=>1, acc=>0, sp=>0, bs=>0 })),
            umma_fields(2, resolve_dmode('S2x2F', { n_size=>32, aloc=>1, acc=>0, sp=>0, bs=>0, b_buf_sel=>1, max_shift=>0 })),
            umma_fields(3, resolve_dmode('D2x2F', { n_size=>32, aloc=>0, acc=>0, sp=>0, bs=>0 })),
            umma_fields(4, resolve_dmode('S2x2F', { n_size=>32, aloc=>0, acc=>0, sp=>0, bs=>0, b_buf_sel=>0, max_shift=>0 })),
            umma_fields(5, resolve_dmode('D2x2F', { n_size=>32, aloc=>1, acc=>0, sp=>0, bs=>0 })),
            umma_fields(6, resolve_dmode('S2x2F', { n_size=>32, aloc=>1, acc=>0, sp=>0, bs=>0, b_buf_sel=>1, max_shift=>0 })),
            umma_fields(7, resolve_dmode('D2x2F', { n_size=>32, aloc=>0, acc=>0, sp=>0, bs=>0 })),
            "src_req_done_latency_cycles = " . ($res * 2),
            "src_req_stall_resource = $res",
        );
        emit_test("umma_directed_long_burst_2x2f_stall_${res_name}_test", undef, \@f, "directed");
    }

    # ---- Long cross-geometry burst: transitions across 1x4 / 2x2 / 4x1 ----
    # Mixes different geometry families in one stream, alternating A-source,
    # sp and bs so each instruction has a distinct resource need while N stays
    # long. A variant per stalled resource is emitted.
    for my $res_name (@stall_order) {
        my $res = $stall_res_val{$res_name};
        my @f = ("req_num = 12",
            umma_fields(0, resolve_dmode('S1x4F', { n_size=>32, aloc=>0, acc=>0, sp=>0, bs=>0, b_buf_sel=>0, max_shift=>0 })),
            umma_fields(1, resolve_dmode('S2x2F', { n_size=>32, aloc=>1, acc=>0, sp=>0, bs=>0, b_buf_sel=>1, max_shift=>0 })),
            umma_fields(2, resolve_dmode('D2x2F', { n_size=>32, aloc=>0, acc=>0, sp=>0, bs=>0 })),
            umma_fields(3, resolve_dmode('S4x1F', { n_size=>32, aloc=>0, acc=>0, sp=>0, bs=>0 })),
            umma_fields(4, resolve_dmode('D4x1F', resolve_dtype('mxf8f6f4', { n_size=>32, aloc=>1, acc=>0, sp=>0, bs=>1 }))),
            umma_fields(5, resolve_dmode('S4x1H', { n_size=>32, aloc=>1, acc=>0, sp=>1, bs=>0 })),
            umma_fields(6, resolve_dmode('D4x1H', { n_size=>32, aloc=>0, acc=>0, sp=>1, bs=>0 })),
            umma_fields(7, resolve_dmode('S1x4F', { n_size=>32, aloc=>1, acc=>0, sp=>0, bs=>0, b_buf_sel=>0, max_shift=>0 })),
            umma_fields(8, resolve_dmode('D4x1F', resolve_dtype('mxf4', { n_size=>32, aloc=>0, acc=>0, sp=>0, bs=>2 }))),
            umma_fields(9, resolve_dmode('S4x1F', { n_size=>32, aloc=>1, acc=>0, sp=>0, bs=>0 })),
            umma_fields(10, resolve_dmode('D2x2F', { n_size=>32, aloc=>1, acc=>0, sp=>0, bs=>0 })),
            umma_fields(11, resolve_dmode('S4x1H', { n_size=>32, aloc=>0, acc=>0, sp=>1, bs=>0 })),
            "src_req_done_latency_cycles = " . ($res * 2),
            "src_req_stall_resource = $res",
        );
        emit_test("umma_directed_long_burst_geom_stall_${res_name}_test", undef, \@f, "directed");
    }

    # ---- UMMA uop arbiter CSR mode x d-mode crossed tests ----
    # umma_arbiter_mode selects the PPU MMA ctrl uop arbiter policy:
    #   0=LOCAL_FIRST, 1=REMOTE_FIRST (remote uops issued first, so remote
    #   requests are prioritized by d-mode-dependent QPPU routing), 2=ROUND_ROBIN,
    #   3=DATA_MORE_FIRST (grant the fifo with more data; differing N per mode
    #   gives different fifo depths per request).
    # Every mode is crossed with each representative d-mode family, with a
    # second instruction of a different geometry to force arbitration between
    # local/remote and differently-loaded uop fifos within one test.
    # Each original arb profile is split into three tests. All 8 instructions
    # in a test share the same 12-bit instr_age: 0, mid=2048, max=4095.
    my %arb_mode_name = (
        0 => 'local_first',
        1 => 'remote_first',
        2 => 'round_robin',
        3 => 'data_more_first',
    );
    my @arb_dmodes = (
        ['S1x4F', 'D2x2F'],   # WS 1x4 (remote B) then 2x2 dense
        ['S2x2F', 'D4x1F'],   # WS 2x2 then 2WG 4x1
        ['S4x1F', 'D2x2F'],   # 1WG 4x1 then 2x2 dense (remote B)
        ['S4x1H', 'D4x1H'],   # SP pair
        ['D2x2F', 'S1x4F'],   # 2x2 dense (remote B) then WS 1x4
        ['D4x1F', 'S4x1F'],   # 2WG 4x1 then 1WG 4x1
        ['D4x1F', 'D2x2F'],   # 2WG 4x1 then 1WG 2x2
    );
    my @arb_ages = (
        [0,    'age0'],
        [2048, 'age2048'],
        [4095, 'age4095'],
    );
    for my $mode (sort { $a <=> $b } keys %arb_mode_name) {
        my $mode_name = $arb_mode_name{$mode};
        for my $pair (@arb_dmodes) {
            my ($dm0, $dm1) = @$pair;
            my $dm0_lc = lc($dm0);
            my $dm1_lc = lc($dm1);
            # b_buf_sel/max_shift are only legal in 1WG WS mode (S1x4F/S2x2F):
            # c_b_buf_sel requires wg_cnt==0 && ws==0 -> b_buf_sel==0, and
            # max_shift is a WS-only field. S4x1F/S4x1H are 1WG but ws=0.
            my $is_ws_1wg = ($dm0 eq 'S1x4F' || $dm0 eq 'S2x2F');
            my @bsel = $is_ws_1wg ? (b_buf_sel => 0) : ();
            my @bsel_alt = $is_ws_1wg ? (b_buf_sel => 1) : ();
            my @msel = $is_ws_1wg ? (max_shift => 0) : ();
            for my $age_profile (@arb_ages) {
                my ($age, $age_tag) = @$age_profile;
                my @f = ("req_num = 8",
                    umma_fields(0, resolve_dmode($dm0, { n_size=>32, aloc=>0, acc=>0, sp=>0, bs=>0, age=>$age, @bsel, @msel })),
                    umma_fields(1, resolve_dmode($dm1, { n_size=>16, aloc=>1, acc=>0, sp=>0, bs=>0, age=>$age })),
                    umma_fields(2, resolve_dmode($dm0, { n_size=>16, aloc=>1, acc=>0, sp=>0, bs=>0, age=>$age, @bsel_alt, @msel })),
                    umma_fields(3, resolve_dmode($dm1, { n_size=>32, aloc=>0, acc=>0, sp=>0, bs=>0, age=>$age })),
                    umma_fields(4, resolve_dmode($dm0, { n_size=>32, aloc=>1, acc=>0, sp=>0, bs=>0, age=>$age, @bsel, @msel })),
                    umma_fields(5, resolve_dmode($dm1, { n_size=>8, aloc=>0, acc=>0, sp=>0, bs=>0, age=>$age })),
                    umma_fields(6, resolve_dmode($dm0, { n_size=>8, aloc=>0, acc=>0, sp=>0, bs=>0, age=>$age, @bsel_alt, @msel })),
                    umma_fields(7, resolve_dmode($dm1, { n_size=>32, aloc=>1, acc=>0, sp=>0, bs=>0, age=>$age })),
                    "umma_arbiter_mode = $mode",
                );
                emit_test("umma_directed_arb_${mode_name}_${dm0_lc}_${dm1_lc}_${age_tag}_test", undef, \@f, "directed");
            }
        }
    }

    emit_test(
        "umma_directed_ldlstmb_waitfifo_empty_test",
        undef,
        [
            "req_num = 9",
            (map { ldlstmb_fields($_, { wg_cnt => 0, shape => 2, multicast => 0, decompress => 0, mb_addr => $_ * 8 }) } (0..7)),
            tembar_fields(8, { wg_cnt => 0, mbar_addr => 128, wg_mask => 1 }),
            "instr_gap_cycle = 0",
            "src_req_stall_resource = 0",
            "src_req_done_latency_cycles = 20",
        ],
        "directed"
    );

    # TS5GPU-707 additional 1WG waiting-FIFO pressure stimuli.
    # The FIFO key is {qppu_id, group_number[0]}; each burst retains the
    # original test's eight shape=2 LDLSTMB requests and trailing TEMBAR.
    # Eight requests is a stimulus choice, not an assertion of FIFO depth.
    # Full, full-to-release, and rotating-full order require RTL observation;
    # the generated instruction order alone does not guarantee those events.
    # SC-TEMBAR / CP-DEP-006, CP-EOT-001.
    for my $qppu (0..3) {
        for my $sg_bit (0..1) {
            emit_test(
                "umma_directed_waitfifo_pressure_q${qppu}_sg${sg_bit}_test",
                undef,
                [
                    "req_num = 9",
                    (map { ldlstmb_fields($_, {
                        wg_cnt => 0, qppu_id => $qppu, group_number => $sg_bit,
                        shape => 2, multicast => 0, decompress => 0,
                        mb_addr => $_ * 8
                    }) } (0..7)),
                    tembar_fields(8, { wg_cnt => 0, qppu_id => $qppu,
                        group_number => $sg_bit, mbar_addr => 128, wg_mask => 1 }),
                    "instr_gap_cycle = 0",
                    "src_req_stall_resource = 0",
                    "src_req_done_latency_cycles = 20",
                ],
                "directed"
            );
        }
    }

    # Four successive bursts target three FIFO keys and then revisit the
    # first (A -> B -> C -> A). Rotate A across all eight keys. TEMBAR is
    # appended in each phase; it is not assumed to serialize other keys.
    for my $start_key (0..7) {
        my @reqs;
        my $idx = 0;
        for my $phase (0..3) {
            my $offset = (0, 1, 2, 0)[$phase];
            my $key = ($start_key + $offset) % 8;
            my $qppu = int($key / 2);
            my $sg_bit = $key % 2;
            for my $i (0..7) {
                push @reqs, ldlstmb_fields($idx++, {
                    wg_cnt => 0, qppu_id => $qppu, group_number => $sg_bit,
                    shape => 2, multicast => 0, decompress => 0,
                    mb_addr => $i * 8
                });
            }
            push @reqs, tembar_fields($idx++, {
                wg_cnt => 0, qppu_id => $qppu, group_number => $sg_bit,
                mbar_addr => 128 + 64 * $phase , wg_mask => 1
            });
        }
        emit_test("umma_directed_waitfifo_rotate_from${start_key}_test",
            undef, [ "req_num = $idx", @reqs,
                     "instr_gap_cycle = 0", "src_req_stall_resource = 0",
                     "src_req_done_latency_cycles = 20" ], "directed");
    }

    # TS5GPU-557: local/remote B mux select uses the d1-flopped is_local
    # while B data arrives 2 cycles after uop issue, so the last B beat of
    # a uop is muxed to the wrong side when adjacent uops flip is_local
    # back-to-back, dropping that beat. Stimulus: four back-to-back G_UMMA
    # alternating aloc (LS-A vs MB-A) with zero instruction gap. In the
    # dut_mma topology the remote side is bench-modeled, so the dropped
    # beat surfaces through the golden B compare / lane refcount.
    emit_test(
        "umma_directed_is_local_mux_b2b_test",
        undef,
        [
            "req_num = 4",
            umma_fields(0, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, group_number => 0, qppu_id => 0, d_mb_addr => 0 })),
            umma_fields(1, resolve_dmode('D2x2F', { n_size => 4, aloc => 1, acc => 0, sp => 0, bs => 0, group_number => 1, qppu_id => 1, d_mb_addr => 64 })),
            umma_fields(2, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, group_number => 2, qppu_id => 2, d_mb_addr => 128 })),
            umma_fields(3, resolve_dmode('D2x2F', { n_size => 4, aloc => 1, acc => 0, sp => 0, bs => 0, group_number => 3, qppu_id => 3, d_mb_addr => 192 })),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ],
        "directed"
    );

    # TS5GPU-519/517: one/two_wg_umma_uop_info_fifo depth 5 with full
    # unused relies on UMMA_DEP_DEPTH=5 backpressure to never overflow;
    # the 2-bit done counters (max count 3) wrap when more than 3
    # last-uops complete per WG. Stimulus: six back-to-back 2WG D-2x2F
    # N=256 (n_size=32) instructions: one more than the 5-deep uop info
    # FIFO / UMMA_DEP_DEPTH. Correct DUT: backpressure serializes and all
    # retire (CP-UOP-003 per-instr issue/done masks + CP-EOT-001).
    emit_test(
        "umma_directed_uop_info_fifo_depth_test",
        undef,
        [
            "req_num = 6",
            (map { umma_fields($_, resolve_dmode('D2x2F', {
                n_size => 32, aloc => 0, acc => 0, sp => 0, bs => 0,
                group_number => $_ % 4, qppu_id => $_ % 4, d_mb_addr => 0,
            })) } (0..5)),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ],
        "directed"
    );

    # TS5GPU-477: B read start/end pointers accumulate at 8-bit width
    # without wrapping at the current sub-buffer capacity; helpers only
    # subtract one capacity, so more than one wrap breaks the offset.
    # Stimulus: single WS-mode 1WG S1x4F with N=256 so the B read pointer
    # walks past the sub-buffer capacity multiple times (dense reuse ring
    # wraps twice at capacity 32 with 64 reads). Golden B compare
    # (CP-UOP-003) catches the mis-addressed beats.
    emit_test(
        "umma_directed_b_rd_ptr_wrap_test",
        undef,
        [
            "req_num = 2",
            umma_fields(0, resolve_dmode('S1x4F', { n_size => 32, aloc => 0, acc => 0, sp => 0, bs => 0, group_number => 0, qppu_id => 0, d_mb_addr => 0, b_keep => 1 })),
            umma_fields(1, resolve_dmode('S1x4F', { n_size => 32, aloc => 0, acc => 1, sp => 0, bs => 0, group_number => 0, qppu_id => 0, d_mb_addr => 0, b_keep => 1, b_reuse => 1 })),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ],
        "directed"
    );

    # TS5GPU-458: SwizzleN B address generation misses the intra-group
    # 16B offset remainder, so D16..31 re-read D0..15's addresses. The
    # bench driver drives B source data with per-16B-group distinct
    # patterns; golden B compare (CP-UOP-003) catches duplicated columns.
    # b_ls_desc = {LBO[29:16]=1(16B), SBO[45:32]=4, swizzle[63:61]=1}.
    emit_test(
        "umma_directed_swizzle_n_group_offset_test",
        undef,
        [
            "req_num = 1",
            umma_fields(0, resolve_dmode('S4x1F', {
                n_size => 32, aloc => 0, acc => 0, sp => 0, bs => 0,
                group_number => 0, qppu_id => 0, d_mb_addr => 0,
                b_trans => 0, b_ls_desc => (1 << 16) | (4 << 32) | (1 << 61),
            })),
            "src_req_done_latency_cycles = 0",
        ],
        "directed"
    );

    # TS5GPU-260: transposed/non-transposed output mux at the b_data_trans
    # output stage selects transposed data when no transpose happened.
    # Stimulus: 1WG i8 UMMA with b_trans=0 followed by b_trans=1 (i8
    # transpose is the only transpose-capable kind with distinct output
    # layouts), N large enough for multiple uops. Golden B compare
    # (CP-UOP-003) catches the wrongly-swapped payload on the b_trans=0
    # leg; the pair isolates the mux error to the non-transposed path.
    emit_test(
        "umma_directed_jira260_b_trans_output_mux_test",
        undef,
        [
            "req_num = 2",
            umma_fields(0, resolve_dmode('S4x1F', { n_size => 16, aloc => 0, acc => 0, sp => 0, bs => 0, kind => 2, group_number => 0, qppu_id => 0, d_mb_addr => 0, b_trans => 0 })),
            umma_fields(1, resolve_dmode('S4x1F', { n_size => 16, aloc => 0, acc => 0, sp => 0, bs => 0, kind => 2, group_number => 0, qppu_id => 1, d_mb_addr => 128, b_trans => 1 })),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ],
        "directed"
    );

    # ============================================================
    # GAC local BWG ls_vbase table coverage (gc_ppu_mma_ls_vbase_table)
    #
    # The GAC local BWG stream is configured purely through the
    # +local_bwg_id_seq / +local_bwg_instr_num / +ppu{0,1}_ls_vbase_seq
    # plusarg queues (no per-request fields): umma_local_bwg_schedule()
    # turns them into [assign, instr*, release] blocks per tag, one block
    # at a time (a release must wait for the tag's inflight drain), so at
    # most one tag is normally live.
    #   A: sequential multi-tag alloc/release with distinct vbases, tag
    #      reuse after release with a DIFFERENT vbase, tag width corners
    #      (0/63/64/511), one tag shared by umma+ldlstmb+tembar (the three
    #      query ports hit the same entry array), tembar-only tag.
    #   B: local_bwg_hold_en=1 defers every release to end-of-stream, so
    #      all tags are live at once; each streamed id must open exactly
    #      one block (scheduler fatals on a duplicate id). The traversal
    #      walks 64 DISTINCT tags (entry index 0..63, all eight 8-entry
    #      stage-1 groups, every stage-2 select) and the sub-64 variants
    #      hit the group boundaries 15/16 and 31/32.
    # ============================================================
    {
        # ---- A1: three tags in sequence, distinct vbases ----
        # tag 0 -> vbase 0x010, tag 1 -> 0x020, tag 2 -> 0x030; each block
        # holds 2 instructions, so the table sees alloc/clear/alloc of
        # different tags with the vbase actually changing between blocks.
        emit_test("umma_corner_local_bwg_seq3_test", undef, [
            "req_num = 6",
            "local_bwg_id_seq = 0.1.2",
            "local_bwg_instr_num = 2.2.2",
            "ppu0_ls_vbase_seq = 16.32.48",
            "ppu1_ls_vbase_seq = 16.32.48",
            (map { umma_fields($_, resolve_dmode('S4x1F', {
                    n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0,
                    group_number => 0, qppu_id => ($_ % 4),
                    d_mb_addr => 64 * $_ })) } 0 .. 5),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ], "directed");

        # ---- A2: tag 0 reused after its release, with a different vbase ----
        # block1: tag 0 vbase 0x001; after the release the same tag 0 is
        # re-allocated with vbase 0x0ff: the re-alloc must overwrite the
        # old mapping (duplicate live tag would be an RTL assert) and every
        # query of the second block must return the NEW vbase.
        emit_test("umma_corner_local_bwg_tag0_realloc_test", undef, [
            "req_num = 6",
            "local_bwg_id_seq = 0.0",
            "local_bwg_instr_num = 3.3",
            "ppu0_ls_vbase_seq = 1.255",
            "ppu1_ls_vbase_seq = 1.255",
            (map { umma_fields($_, resolve_dmode('S4x1F', {
                    n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0,
                    group_number => 0, qppu_id => ($_ % 4),
                    d_mb_addr => 64 * $_ })) } 0 .. 5),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ], "directed");

        # ---- A3: tag width corners 0 / 63 / 64 / 511 ----
        # 0 and 63 straddle the entry-0/63 structural ends, 63/64 straddle
        # the last stage-1 group boundary, 511 is the 9-bit tag all-ones.
        # Sequential blocks keep only one tag live at a time.
        emit_test("umma_corner_local_bwg_tag_corner_test", undef, [
            "req_num = 8",
            "local_bwg_id_seq = 0.63.64.511",
            "local_bwg_instr_num = 2.2.2.2",
            "ppu0_ls_vbase_seq = 16.32.48.64",
            "ppu1_ls_vbase_seq = 16.32.48.64",
            (map { umma_fields($_, resolve_dmode('S4x1F', {
                    n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0,
                    group_number => 0, qppu_id => ($_ % 4),
                    d_mb_addr => 64 * $_ })) } 0 .. 7),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ], "directed");

        # ---- A4: one tag queried by all three ports (umma+ldlstmb+tembar) ----
        # tag 7 vbase 0x070 carries an UMMA, an LDLSTMB and a TEMBAR in the
        # same block: the umma/ldlstmb/tembar query ports all hit the same
        # entry array with the same tag in (nearly) the same window.
        emit_test("umma_corner_local_bwg_share3ports_test", undef, [
            "req_num = 9",
            "local_bwg_id_seq = 7.7.7",
            "local_bwg_instr_num = 3.3.3",
            "ppu0_ls_vbase_seq = 112.112.112",
            "ppu1_ls_vbase_seq = 112.112.112",
            umma_fields(0, resolve_dmode('S4x1F', {
                n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0,
                group_number => 0, qppu_id => 0, d_mb_addr => 0 })),
            ldlstmb_fields(1, { wg_cnt => 0, group_number => 0, qppu_id => 1,
                                mb_addr => 256, shape => 2, multicast => 0,
                                decompress => 0 }),
            tembar_fields(2, { wg_cnt => 0, group_number => 0, qppu_id => 2,
                               local_bwg_id => 7, mbar_addr => 64, wg_mask => 3 }),
            umma_fields(3, resolve_dmode('S4x1F', {
                n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0,
                group_number => 0, qppu_id => 3, d_mb_addr => 64 })),
            ldlstmb_fields(4, { wg_cnt => 0, group_number => 0, qppu_id => 0,
                                mb_addr => 320, shape => 2, multicast => 0,
                                decompress => 0 }),
            tembar_fields(5, { wg_cnt => 0, group_number => 0, qppu_id => 1,
                               local_bwg_id => 7, mbar_addr => 128, wg_mask => 3 }),
            umma_fields(6, resolve_dmode('S4x1F', {
                n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0,
                group_number => 1, qppu_id => 2, d_mb_addr => 128 })),
            ldlstmb_fields(7, { wg_cnt => 0, group_number => 1, qppu_id => 3,
                                mb_addr => 384, shape => 2, multicast => 0,
                                decompress => 0 }),
            tembar_fields(8, { wg_cnt => 0, group_number => 1, qppu_id => 0,
                               local_bwg_id => 7, mbar_addr => 192, wg_mask => 3 }),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ], "directed");

        # ---- A5: tembar-only tag ----
        # A tag whose block only ever carries TEMBAR instructions: the
        # tembar query port is the only user (depchk lookup), so the entry
        # lives and dies without any umma/ldlstmb query.
        emit_test("umma_corner_local_bwg_tembar_only_test", undef, [
            "req_num = 4",
            "local_bwg_id_seq = 5",
            "local_bwg_instr_num = 4",
            "ppu0_ls_vbase_seq = 80",
            "ppu1_ls_vbase_seq = 80",
            (map { tembar_fields($_, { wg_cnt => 0, group_number => 0,
                                       qppu_id => ($_ % 4), local_bwg_id => 5,
                                       mbar_addr => 64 * $_, wg_mask => 3 }) }
                 0 .. 3),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ], "directed");

        # ---- B1: hold mode, full 64-tag traversal ----
        # local_bwg_hold_en=1: all 64 tags are allocated at once and stay
        # live to the end of the stream (64-entry table exactly full; the
        # 65th alloc would drop). All 64 tags are DISTINCT (hold mode
        # fatals on a duplicate): the entries fill index 0..63, so every
        # stage-1 group (0..7) and every stage-2 select is exercised, and
        # each query walks the full 64:1 compare. One instruction per tag
        # keeps the stream short while still querying each tag once.
        {
            my @tags = (0 .. 63);
            my $id_seq  = join('.', @tags);
            my $vb_seq  = join('.', map { ($_ * 3) & 4095 } @tags);
            my $num_seq = join('.', map { 1 } @tags);
            my @f = ("req_num = 64",
                     "local_bwg_hold_en = 1",
                     "local_bwg_id_seq = " . $id_seq,
                     "local_bwg_instr_num = " . $num_seq,
                     "ppu0_ls_vbase_seq = " . $vb_seq,
                     "ppu1_ls_vbase_seq = " . $vb_seq);
            for my $i (0 .. 63) {
                push @f, umma_fields($i, resolve_dmode('S4x1F', {
                    n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0,
                    group_number => 0, qppu_id => ($i % 4),
                    d_mb_addr => 64 * ($i % 8) }));
            }
            push @f, "instr_gap_cycle = 0", "src_req_done_latency_cycles = 0";
            emit_test("umma_corner_local_bwg_hold_64tag_test", undef, [@f], "directed");
        }

        # ---- B4: hold mode, 64 tags, 3 ops each, then drain-release ----
        # Full-table alloc-then-use-then-drain: all 64 distinct tags are
        # allocated up front (hold mode, 64-entry table exactly full) and
        # every tag carries one UMMA + one LDLSTMB + one TEMBAR, so each of
        # the 64 entries is queried by all three query ports (umma/
        # ldlstmb/tembar) while the whole table is live. At end of stream
        # the deferred releases fire in first-seen tag order; each release
        # waits for that tag's inflight drain (3 instrs each), so the 64
        # entries clear one by one as the tags retire.
        {
            my @tags = (0 .. 63);
            my @f = ("req_num = 192",
                     "local_bwg_hold_en = 1",
                     "local_bwg_id_seq = " . join('.', @tags),
                     "local_bwg_instr_num = " . join('.', map { 3 } @tags),
                     "ppu0_ls_vbase_seq = " . join('.', map { ($_ * 3) & 4095 } @tags),
                     "ppu1_ls_vbase_seq = " . join('.', map { ($_ * 3) & 4095 } @tags));
            my $idx = 0;
            for my $tag (@tags) {
                push @f, umma_fields($idx, resolve_dmode('S4x1F', {
                    n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0,
                    group_number => 0, qppu_id => ($tag % 4),
                    d_mb_addr => 64 * ($tag % 8) }));
                $idx++;
                push @f, ldlstmb_fields($idx, { wg_cnt => 0, group_number => 0,
                                                qppu_id => (($tag + 1) % 4),
                                                mb_addr => 256 + ($tag % 8) * 32,
                                                shape => 2, multicast => 0,
                                                decompress => 0 });
                $idx++;
                push @f, tembar_fields($idx, { wg_cnt => 0, group_number => 0,
                                               qppu_id => (($tag + 2) % 4),
                                               local_bwg_id => $tag,
                                               mbar_addr => 64 * ($tag % 8),
                                               wg_mask => 3 });
                $idx++;
            }
            push @f, "instr_gap_cycle = 0", "src_req_done_latency_cycles = 0";
            emit_test("umma_corner_local_bwg_hold_64tag_3ops_release_test", undef, [@f], "directed");
        }

        # ---- B2: hold mode, 32 tags (stage-1 group boundary 31/32) ----
        # Same hold-mode walk with 32 distinct tags: the last entry lands
        # in stage-1 group 3 / the stage-2 32nd position, so the boundary
        # between "half the table full" and the full walk is covered.
        {
            my @tags = (0 .. 31);
            my @f = ("req_num = 32",
                     "local_bwg_hold_en = 1",
                     "local_bwg_id_seq = " . join('.', @tags),
                     "local_bwg_instr_num = " . join('.', map { 1 } @tags),
                     "ppu0_ls_vbase_seq = " . join('.', map { ($_ * 5) & 4095 } @tags),
                     "ppu1_ls_vbase_seq = " . join('.', map { ($_ * 5) & 4095 } @tags));
            for my $i (0 .. 31) {
                push @f, umma_fields($i, resolve_dmode('S4x1F', {
                    n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0,
                    group_number => 0, qppu_id => ($i % 4),
                    d_mb_addr => 64 * ($i % 8) }));
            }
            push @f, "instr_gap_cycle = 0", "src_req_done_latency_cycles = 0";
            emit_test("umma_corner_local_bwg_hold_32tag_test", undef, [@f], "directed");
        }

        # ---- B3: hold mode, 16 tags (stage-1 group boundary 15/16) ----
        {
            my @tags = (0 .. 15);
            my @f = ("req_num = 16",
                     "local_bwg_hold_en = 1",
                     "local_bwg_id_seq = " . join('.', @tags),
                     "local_bwg_instr_num = " . join('.', map { 1 } @tags),
                     "ppu0_ls_vbase_seq = " . join('.', map { ($_ * 7) & 4095 } @tags),
                     "ppu1_ls_vbase_seq = " . join('.', map { ($_ * 7) & 4095 } @tags));
            for my $i (0 .. 15) {
                push @f, umma_fields($i, resolve_dmode('S4x1F', {
                    n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0,
                    group_number => 0, qppu_id => ($i % 4),
                    d_mb_addr => 64 * ($i % 8) }));
            }
            push @f, "instr_gap_cycle = 0", "src_req_done_latency_cycles = 0";
            emit_test("umma_corner_local_bwg_hold_16tag_test", undef, [@f], "directed");
        }
    }

    # ---- B5..B7: ls_vbase_table full toggle + complement + overflow ----
    # Three tests for gc_ppu_mma_ls_vbase_table toggle closure
    # (dut_umma only, ppu1 clones excluded):
    #  B5 full_toggle_test: hold mode fills all 64 entries; every tag
    #     carries UMMA+LDLSTMB+TEMBAR so all three query ports sweep the
    #     whole tag space; tag = (k*75)%512 (64 distinct 9-bit, each
    #     8-entry group toggles all 9 bits both ways); vbase = the 8-value
    #     group pattern {FFF,FFE,403,57D,EBA,377,CDC,0F2} repeated 8x so
    #     each 8-entry group toggles all 12 vbase bits both ways.
    #  B6 complement_test: same shape with the bitwise complement of the
    #     B5 tag/vbase content -> merged with B5 every entry bit gets
    #     both a 0->1 and a 1->0 edge.
    #  B7 overflow_test: 65 tags WITHOUT hold mode. Legal GAC behavior
    #     requires a prior bwg to be released/cleared before a new alloc
    #     is issued, so the stream is serialized block-by-block and the
    #     64-entry table must never overflow. Keep this test as a
    #     release-before-next regression check; the old hold-mode 65th
    #     alloc was illegal stimulus (alloc dropped + query-miss assert).
    {
        my @vb8  = (4095, 4094, 1027, 1405, 3770, 887, 3292, 242);
        my @base = map { (($_ * 75) & 511) } (0 .. 63);
        my @vbase_base = map { $vb8[$_ % 8] } (0 .. 63);

        my $emit_ls_vbase_3op_test = sub {
            my ($tname, $tags_ref, $vbase_ref, $hold_en) = @_;
            $hold_en = 1 unless defined $hold_en;
            my @tags = @$tags_ref;
            my @vb   = @$vbase_ref;
            my $n    = scalar @tags;
            my @f = ("req_num = " . (3 * $n));
            push @f, "local_bwg_hold_en = 1" if $hold_en;
            push @f, "local_bwg_id_seq = " . join('.', @tags),
                     "local_bwg_instr_num = " . join('.', map { 3 } @tags),
                     "ppu0_ls_vbase_seq = " . join('.', @vb),
                     "ppu1_ls_vbase_seq = " . join('.', @vb);
            my $idx = 0;
            for my $i (0 .. $n - 1) {
                my $tag = $tags[$i];
                my $q   = $i % 4;
                my $a   = ($i % 16) * 32;
                push @f, umma_fields($idx, resolve_dmode('S4x1F', {
                    n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0,
                    group_number => 0, qppu_id => $q,
                    d_mb_addr => $a }));
                $idx++;
                push @f, ldlstmb_fields($idx, { wg_cnt => 0, group_number => 0,
                                                qppu_id => $q,
                                                mb_addr => $a, shape => 2,
                                                multicast => 0,
                                                decompress => 0 });
                $idx++;
                push @f, tembar_fields($idx, { wg_cnt => 0, group_number => 0,
                                               qppu_id => $q,
                                               local_bwg_id => $tag,
                                               mbar_addr => $a,
                                               wg_mask => 3 });
                $idx++;
            }
            push @f, "instr_gap_cycle = 0", "src_req_done_latency_cycles = 0";
            emit_test($tname, undef, [@f], "directed");
        };

        $emit_ls_vbase_3op_test->(
            "umma_corner_local_bwg_ls_vbase_table_full_toggle_test",
            \@base, \@vbase_base);

        my @base_c = map { 511 - $_ } @base;
        my @vb_c   = map { 4095 - $_ } @vbase_base;
        $emit_ls_vbase_3op_test->(
            "umma_corner_local_bwg_ls_vbase_table_full_toggle_complement_test",
            \@base_c, \@vb_c);

        my @ovf_tags = (@base, 1);
        my @ovf_vb   = (@vbase_base, 0);
        $emit_ls_vbase_3op_test->(
            "umma_corner_local_bwg_ls_vbase_table_overflow_toggle_test",
            \@ovf_tags, \@ovf_vb, 0);
    }

    # Corner streams now live inside the directed section (user
    # directive): they are handwritten directed cases and run with the
    # directed list/group like every other directed test.
    gen_corner_content();

    gen_mma_ctrl_pin_coverage();
    gen_mma_ctrl_counter_coverage();

    print_section_end("directed");
}


# ============================================================
# gc_ppu_mma_depchk / instr_issue_ctrl / instr_read_ctrl counter
# toggle coverage.
#
# Every one of these counters only ever reaches 2 in the existing tests, so
# the upper bits of each *_done_cnt / wr_done_cnt / rd_mb_done_cnt field
# never toggle. The tests below push many instructions through one QPPU at a
# time and stagger the four QPPUs done returns, so a counter has to count
# past 1 on the same QPPU and the four per-QPPU instances retire in a known
# order.
# ============================================================
sub gen_mma_ctrl_counter_coverage {
    # The depchk class counters are per (class, qppu_id) leaky buckets: a
    # counter only increments on ITS OWN qppu's done of ITS OWN class, and the
    # class drain needs all four qppu counters non-zero, which cannot happen
    # for a single-class group. So a counter climbs monotonically with every
    # done that group returns, and bit[3] needs at least 8 dones on the same
    # (qppu_id, group_number) pair before anything drains it.
    #
    # The done responses used to interleave with the instruction stream, so a
    # counter never got past ~7. +mma_done_stagger_delay now holds every done
    # (uop / a-rd / mbshift / ldlstmb) for that many extra cycles, and
    # +mma_done_qppu0_extra_delay holds QPPU0 longer still, so a group's dones
    # land back-to-back after the last instruction was accepted.
    my @done_delay = ("mma_done_stagger_delay = 1000",
                      "mma_done_qppu0_extra_delay = 100");
    my @done_delay_long = ("mma_done_stagger_delay = 2000",
                           "mma_done_qppu0_extra_delay = 100");

    # ---- 1WG / 2WG x LDLSTMB / MBSHIFT: one group per (qppu_id,group) ----
    # TP: 8 groups x 20 instructions, one group per (qppu_id, group_number)
    # pair 0/0, 0/1, 1/0, 1/1, 2/0, 2/1, 3/0, 3/1, 200 cycles apart. Within a
    # group all 20 instructions target that one qppu_id so its class group_id
    # matches, so all 20 dones of the group land on the same class counter and
    # it climbs to 20 -> bit[3] toggles both directions. shape=0 for LDLSTMB
    # per the TP.
    for my $wg (0, 1) {
        my $wg_tag = $wg ? "2wg" : "1wg";
        for my $op ("ldlstmb", "mbshift") {
            my @f = ("req_num = 160",
                     "instr_gap_cycle = 0",
                     "mma_group_size = 20",
                     "mma_group_gap_cycle = 200",
                     "src_req_done_latency_cycles = 0",
                     @done_delay);
            my $i = 0;
            for my $qp (0 .. 3) {
                for my $gn (0, 1) {
                    for my $k (0 .. 19) {
                        if ($op eq "ldlstmb") {
                            push @f, ldlstmb_fields($i++, {
                                wg_cnt => $wg, shape => 0, multicast => 0,
                                decompress => 0, mb_addr => (64 * ($k % 8)),
                                group_number => $gn, qppu_id => $qp,
                            });
                        }
                        else {
                            push @f, mbshift_fields($i++, {
                                wg_cnt => $wg, mb_addr => (64 * ($k % 8)),
                                group_number => $gn, qppu_id => $qp,
                            });
                        }
                    }
                }
            }
            my $nm = "umma_directed_mma_" . $wg_tag . "_" . $op . "_8grp_donecnt_test";
            emit_test($nm, undef, [@f], "directed");
        }
    }

    # ---- TEMBAR wg_mask[15:1] toggle ----
    # TP: 7 groups x 3 one-WG tembar instructions, groups on the
    # (0,1) (1,0) (1,1) (2,0) (2,1) (3,0) (3,1) (qppu_id,group_number)
    # sequence, each group using wg_mask 0xffff / 0x0000 / 0xffff so every
    # wg_mask bit both rises and falls inside one group. This is what makes
    # class_1..7 tcmbar_instr_out_info.wg_mask[15:1] toggle.
    {
        my @pairs = ([0,1], [1,0], [1,1], [2,0], [2,1], [3,0], [3,1]);
        my @f = ("req_num = 21",
                 "instr_gap_cycle = 0",
                 "mma_group_size = 3",
                 "mma_group_gap_cycle = 200",
                 @done_delay);
        my $i = 0;
        for my $pr (@pairs) {
            my ($qp, $gn) = @$pr;
            for my $mask (0xffff, 0x0000, 0xffff) {
                push @f, tembar_fields($i, {
                    wg_cnt => 0, local_bwg_id => ($i % 16),
                    mbar_addr => (64 * ($i % 8)), wg_mask => $mask,
                    group_number => $gn, qppu_id => $qp,
                });
                $i++;
            }
        }
        emit_test("umma_directed_mma_tembar_wgmask_7grp_test", undef, [@f], "directed");
    }

    # ---- instr_issue_ctrl chkdep_ready ----
    # TP: 6 ldlstmb instructions on qppu 0, then the QPPU chkdep taken returns
    # 1000 cycles after each capture, so one_wg_ldlstmb_chkdep_ready_0/1/2/3
    # and two_wg_ldlstmb_chkdep_ready_0/1/2/3 each rise and fall.
    for my $wg (0, 1) {
        my $wg_tag = $wg ? "2wg" : "1wg";
        my @f = ("req_num = 6",
                 "instr_gap_cycle = 0",
                 "src_req_done_latency_cycles = 0",
                 "qppu0_ldlstmb_chkdep_taken_delay = 1000",
                 "qppu1_ldlstmb_chkdep_taken_delay = 1000",
                 "qppu2_ldlstmb_chkdep_taken_delay = 1000",
                 "qppu3_ldlstmb_chkdep_taken_delay = 1000");
        for my $i (0 .. 5) {
            push @f, ldlstmb_fields($i, {
                wg_cnt => $wg, shape => 0, multicast => 0, decompress => 0,
                mb_addr => (64 * $i), group_number => 0, qppu_id => 0,
            });
        }
        my $nm = "umma_directed_mma_" . $wg_tag . "_ldlstmb_chkdep_ready_test";
        emit_test($nm, undef, [@f], "directed");
    }

    # ---- instr_issue_ctrl umma_wr_done_cnt ----
    # TP: 3 UMMA instructions on qppu 0 with the uop done of qppu1/2/3 held by
    # 2000 cycles and qppu0's held 100 cycles longer still, so
    # one_wg_umma_wr_done_cnt_0[1] (and its two_wg twin) both rise and fall.
    for my $wg (0, 1) {
        my $wg_tag = $wg ? "2wg" : "1wg";
        my $dmode = $wg ? "D2x2F" : "S4x1F";
        my @f = ("req_num = 3",
                 "instr_gap_cycle = 0",
                 @done_delay_long);
        for my $i (0 .. 2) {
            push @f, umma_fields($i, resolve_dmode($dmode, {
                n_size => 4, aloc => 0, acc => 0, bs => 0, wg_cnt => $wg,
                group_number => 0, qppu_id => 0,
                d_mb_addr => 128 * $i,
            }));
        }
        my $nm = "umma_directed_mma_" . $wg_tag . "_umma_wr_donecnt_test";
        emit_test($nm, undef, [@f], "directed");
    }

    # ---- instr_read_ctrl A rd-mb done cnt ----
    # TP: 3 UMMA instructions on qppu 0 whose A operand comes from the MB
    # (aloc=1) so an A rd-mb is required, with the A rd done of qppu1/2/3 held
    # by 2000 cycles and qppu0's held 100 cycles longer, so
    # one_wg_inst_a_rd_mb_done_cnt_0[1] (and its two_wg twin) both toggle.
    for my $wg (0, 1) {
        my $wg_tag = $wg ? "2wg" : "1wg";
        my $dmode = $wg ? "D2x2F" : "S4x1F";
        my @f = ("req_num = 3",
                 "instr_gap_cycle = 0",
                 @done_delay_long);
        for my $i (0 .. 2) {
            push @f, umma_fields($i, resolve_dmode($dmode, {
                n_size => 4, aloc => 1, acc => 0, bs => 0, wg_cnt => $wg,
                group_number => 0, qppu_id => 0,
                d_mb_addr => 128 * $i,
            }));
        }
        my $nm = "umma_directed_mma_" . $wg_tag . "_a_rd_mb_donecnt_test";
        emit_test($nm, undef, [@f], "directed");
    }
}



# ============================================================
# gc_ppu_mma_ctrl static-pin / idle-toggle coverage (dut_mma mode).
#
# These target mma ctrl inputs that sit at one value in every other test,
# so their toggle coverage never scores:
#   - power-ramp CSRs (warm_up / ramp_down / short_term / long_term),
#     umma_arbiter_mode,
#   - ECCEN, csr_profiling_enable, mcReg_registerTimingControl,
#   - the per-QPPU mem_tensor_cycles_active_inc pulses,
#   - the 2-credit A data-buffer release,
#   - reset_ (mid-run pulse),
#   - the group_id[3:2] bits.
# All of them run on the single gc_ppu_mma_ctrl (dut_mma) instance.
# ============================================================
sub gen_mma_ctrl_pin_coverage {
    # ---- power-ramp / profiling CSR sweep ----
    # TP: warm_up_cycle, ramp_down_wait_cycle, ramp_down_cycle, the short/long
    # term window+threshold pairs and umma_arbiter_mode must each toggle both
    # directions. They feed the WARM_UP -> ACTIVE -> RAMP_DOWN FSM, so they may
    # only change while the DUT is drained. A per-test pinned value leaves every
    # bit stuck at one level and scores no toggle, so instead ONE test drives
    # traffic and then walks every CSR through its documented special values,
    # one value per idle window.
    # ---- power-ramp CSR special values ----
    # Legacy per-value warm_up pinning kept runnable: each test pins
    # mma_warm_up_cycle to one documented value (16/32/64/128/256 uop warm-up
    # mask entry) with a short traffic burst so the WARM_UP -> ACTIVE ->
    # RAMP_DOWN FSM walks the entry that value selects. Never 0: a zero
    # terminal compare stalls the FSM in that state.
    for my $wm (16, 32, 64, 128, 256) {
        emit_test("umma_directed_mma_csr_warm_up_w${wm}_test", undef, [
            "req_num = 4",
            "mma_warm_up_cycle = $wm",
            "mma_ramp_down_wait_cycle = 16",
            "mma_ramp_down_cycle = 16",
            (map { umma_fields($_, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0 })) } 0 .. 3),
        ], "directed");
    }
    emit_test("umma_directed_mma_csr_idle_sweep_test", undef, [
        "req_num = 8",
        "mma_csr_toggle_num = 20",
        "mma_csr_toggle_start_cycles = 100",
        (map { umma_fields($_, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0 })) } 0 .. 7),
    ], "directed");
    for my $rd (16, 32, 48, 64) {
        emit_test("umma_directed_mma_csr_ramp_down_r${rd}_test", undef, [
            "req_num = 4",
            "mma_warm_up_cycle = 32",
            "mma_ramp_down_wait_cycle = 8",
            "mma_ramp_down_cycle = $rd",
            (map { umma_fields($_, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0 })) } 0 .. 3),
        ], "directed");
    }
    # TP: sweep every legal short_term_window encoding (the RTL maps any
    # other value to 0) with a fixed threshold, so the activity-window
    # select and the ramp-up comparator both see multiple values.
    for my $sw (0, 2, 4, 6, 8, 10, 12, 14, 16, 20, 24, 28, 32, 40, 48, 64) {
        emit_test("umma_directed_mma_csr_short_term_w${sw}_test", undef, [
            "req_num = 3",
            "mma_warm_up_cycle = 32",
            "mma_ramp_down_cycle = 32",
            "mma_short_term_window = $sw",
            "mma_short_term_threshold = 8",
            "mma_long_term_window = 8",
            "mma_long_term_threshold = 64",
            (map { umma_fields($_, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0 })) } 0 .. 2),
        ], "directed");
    }
    # TP: long_term_window selects 1-of-16 precomputed sums and
    # long_term_threshold is the comparator; sweep the extremes and middle.
    for my $lw (0, 1, 15) {
        emit_test("umma_directed_mma_csr_long_term_w${lw}_test", undef, [
            "req_num = 3",
            "mma_warm_up_cycle = 32",
            "mma_ramp_down_cycle = 32",
            "mma_short_term_window = 16",
            "mma_short_term_threshold = 8",
            "mma_long_term_window = $lw",
            "mma_long_term_threshold = 1023",
            (map { umma_fields($_, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0 })) } 0 .. 2),
        ], "directed");
    }
    # ---- uop arbiter mode sweep ----
    # TP: 0=LOCAL_FIRST / 1=REMOTE_FIRST / 2=ROUND_ROBIN /
    # 3=DATA_MORE_FIRST. 2WG traffic creates both a local and a remote uop
    # stream, so the arbitration policy actually has to choose.
    for my $am (0, 1, 2, 3) {
        emit_test("umma_directed_mma_arb_mode${am}_test", undef, [
            "req_num = 6",
            "umma_arbiter_mode = $am",
            (map { umma_fields($_, resolve_dmode('D2x2F', { n_size => 4, aloc => $_ % 2, acc => 0 })) } 0 .. 5),
        ], "directed");
    }
    # ---- idle-window pin toggling: ECCEN / profiling / mcReg ----
    # TP: run traffic (B-buffer RAMs used with ECCEN=0), wait for 100 idle
    # cycles, then flip ECCEN, csr_profiling_enable and
    # mcReg_registerTimingControl 4 times while the DUT stays idle.
    emit_test("umma_directed_mma_idle_pin_toggle_test", undef, [
        "req_num = 8",
        "mma_eccen = 0",
        "mma_csr_profiling_enable = 0",
        "mma_reg_timing_control = 0",
        "mma_idle_toggle_num = 4",
        "mma_idle_toggle_start_cycles = 100",
        (map { umma_fields($_, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0 })) } 0 .. 7),
    ], "directed");
    # TP: start with ECCEN=1 and profiling enabled so the 1->0 direction of
    # both pins is exercised too.
    emit_test("umma_directed_mma_idle_pin_toggle_from1_test", undef, [
        "req_num = 8",
        "mma_eccen = 1",
        "mma_csr_profiling_enable = 1",
        "mma_reg_timing_control = 4294967295",
        "mma_idle_toggle_num = 4",
        "mma_idle_toggle_start_cycles = 100",
        (map { umma_fields($_, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0 })) } 0 .. 7),
    ], "directed");
    # ---- mid-run reset pulse ----
    # TP: after the traffic drains (DUT idle 100 cycles), pull reset_ low
    # for 5 cycles and release it, twice. The RTL reset is asynchronous
    # active-low, so this clears every flop of gc_ppu_mma_ctrl a second
    # time in the same simulation. The env checkers have no post-reset
    # recovery, so they run in monitor-only mode here.
    emit_test("umma_directed_mma_reset_pulse_test", undef, [
        "req_num = 6",
        "umma_ctrl_checks_enable = MON_DISABLE",
        "psc_checks_enable = MON_DISABLE",
        "mma_reset_pulse_num = 2",
        "mma_reset_pulse_cycles = 5",
        "mma_reset_pulse_idle_cycles = 100",
        (map { umma_fields($_, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0 })) } 0 .. 5),
    ], "directed");
    # ---- mem_tensor active-inc pulses + 2-credit A release ----
    # TP: drive the four qppu2ppu_*_mem_tensor_cycles_active_inc inputs with
    # a walking-1 pattern (each input toggles) while returning 2 A-data
    # credits per beat, so the OR-reduced perf pulse and the 2-bit credit
    # decrement both score.
    emit_test("umma_directed_mma_active_inc_credit2_test", undef, [
        "req_num = 6",
        "mma_mem_tensor_active_inc_mode = 1",
        "mma_a_credit_dec_num = 2",
        (map { umma_fields($_, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0 })) } 0 .. 5),
    ], "directed");
    emit_test("umma_directed_mma_active_inc_toggle_test", undef, [
        "req_num = 6",
        "mma_mem_tensor_active_inc_mode = 3",
        "mma_a_credit_dec_num = 1",
        (map { umma_fields($_, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0 })) } 0 .. 5),
    ], "directed");
    # ---- remote-B data pattern ----
    # TP: the legacy peer remote-B generator only ever produced all-zeros /
    # all-ones, so the 1024-bit data field never scored per-bit toggles.
    # Pattern 1 walks a single 1, pattern 2 alternates 0xAAAA.../0x5555...,
    # pattern 3 randomizes every beat so all 1024 bits toggle both ways.
    for my $pat (1, 2, 3) {
        emit_test("umma_directed_remote_b_data_pattern${pat}_test", undef, [
            "req_num = 4",
            "remote_b_data_pattern = $pat",
            umma_fields(0, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0 })),
            umma_fields(1, resolve_dmode('D2x2F', { n_size => 4, aloc => 1, acc => 0 })),
            umma_fields(2, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0 })),
            umma_fields(3, resolve_dmode('D2x2F', { n_size => 4, aloc => 1, acc => 0 })),
        ], "directed");
    }
}




# ============================================================
# Performance section - latest 1 UOP / 4 cycles testplan
# (LS-A work-rate tests issue 5 instructions and belong to Level 2)
# ============================================================

# Performance tests intentionally disable injected stalls.  The checker owns
# the 1-UOP/4-cycle pass/fail decision; this generator only creates sustained,
# eligible instruction streams.
sub performance_tail_fields {
    return (
        # UMMA uop arbiter policy: 2 = ROUND_ROBIN, so the sustained-rate
        # performance measurement is not biased to local/remote priority.
        "umma_arbiter_mode = 2",
        "L1_128B = 0" ,
        "src_req_done_latency_cycles = 0",
        "src_req_stall_resource = 0",
        "TrRam_throttle_cycle = 0",
        "qppu0_tr_read_gap_cycle = 0",
        "qppu1_tr_read_gap_cycle = 0",
        "qppu2_tr_read_gap_cycle = 0",
        "qppu3_tr_read_gap_cycle = 0",
        "UmmaUopIssue_perf_check_on = 1",
        "UmmaPerfReport_on = 1",
        "default_age = 0",
    );
}

sub performance_default_sp {
    my ($dm) = @_;
    return ($dm eq 'S4x1H' || $dm eq 'D4x1H') ? 1 : 0;
}

# Legal local-memory descriptor for one performance instruction.
# All performance streams are f16 (16-bit) with trans=0 (K-major).  Per ISA
# Table 6 (major-ness x A/B type) the legal swizzles for K-major 16-bit are
# all except 128B-with-32B-atomicity, i.e. encodings 0/2/4/6.  Every
# performance instruction pins its descriptor so the random solver cannot
# emit a reserved encoding or change swizzle inside a keep/reuse chain.
# Format: [13:0] start addr, [29:16] LBO, [45:32] SBO, [63:61] swizzle.
sub performance_ls_desc {
    return (0 << 61) | (1 << 16) | (4 << 32);
}

# Build one legal performance UMMA request.  BS=1 uses mxf8f6f4; BS=2/3
# uses mxf4.  resolve_dmode()/normalize_umma_fields() remain the source of
# truth for raw MX m_size, type encodings and shape legality.
sub performance_umma_fields {
    my ($idx, $dm, $N, $aloc, $sp, $bs, $dcol, $exact_n) = @_;
    $sp //= performance_default_sp($dm);
    $bs //= 0;
    $dcol //= 0;
    my $n_size = $n_size_val{$N} // die("Unknown performance N=$N");
    my %p = (
        n_size => $n_size,
        aloc => $aloc,
        acc => 0,
        sp => $sp,
        bs => $bs,
        d_mb_addr => $dcol,
        group_number => 0,
        qppu_id => 0,
        mask_en => 0,
        a_ls_desc => performance_ls_desc(),
        b_ls_desc => performance_ls_desc(),
    );
    # Keep N exactly at the ALU-utilization threshold for Level 2. This is
    # needed for 1WG 1x4-F N=16 and 1WG 2x2-F N=32.
    $p{performance_n_size} = $n_size if $exact_n;
    my $resolved;
    if ($bs == 1) {
        $resolved = resolve_dmode($dm, resolve_dtype('mxf8f6f4', \%p));
    } elsif ($bs == 2 || $bs == 3) {
        $resolved = resolve_dmode($dm, resolve_dtype('mxf4', \%p));
    } else {
        $resolved = resolve_dmode($dm, resolve_dtype('f16', \%p));
    }
    return umma_fields($idx, $resolved);
}

# D-column plan mirrors the performance testplan workbook:
#   N=256 -> two-range ping-pong [0,256,0,256,...]
#   N=128 -> three-region rotation [0,128,256,0,128,...]
#   N<=96 -> five disjoint regions [0,N,2N,3N,4N,...]
sub performance_dcol {
    my ($i, $N) = @_;
    return ($i % 2) * 256 if $N == 256;
    return ($i % 3) * 128 if $N == 128;
    return ($i % 5) * $N;
}

sub performance_emit_stream {
    my ($name, $dms, $N, $alocs, $sps, $bss, $exact_n) = @_;
    my $req_num = scalar(@$dms);
    die "Empty performance stream for $name" unless $req_num;
    die "A-source count mismatch for $name" unless @$alocs == $req_num;
    die "SP count mismatch for $name" if defined($sps) && @$sps != $req_num;
    die "BS count mismatch for $name" if defined($bss) && @$bss != $req_num;
    my @f = ("req_num = $req_num");
    for my $i (0..$req_num-1) {
        my $sp = defined($sps) ? $sps->[$i] : performance_default_sp($dms->[$i]);
        my $bs = defined($bss) ? $bss->[$i] : 0;
        push @f, performance_umma_fields(
            $i, $dms->[$i], $N, $alocs->[$i], $sp, $bs,
            performance_dcol($i, $N), $exact_n
        );
    }
    push @f, performance_tail_fields();
    emit_test($name, 'psc_umma_flow_test', \@f, 'performance');
}


# Emit an explicitly enumerated stream.  Each profile is a hash with dm, N,
# aloc, sp, bs and dcol.  This is used when all legal combinations require
# per-request N values or a manually controlled non-overlap D-column plan.
sub performance_emit_profiles {
    my ($name, $profiles) = @_;
    my $req_num = scalar(@$profiles);
    die "Empty performance profile stream for $name" unless $req_num;
    my @f = ("req_num = $req_num");
    for my $i (0..$req_num-1) {
        my $p = $profiles->[$i];
        for my $key (qw(dm N aloc sp bs dcol)) {
            die "Missing $key in $name profile $i" unless exists $p->{$key};
        }
        push @f, performance_umma_fields(
            $i, $p->{dm}, $p->{N}, $p->{aloc}, $p->{sp}, $p->{bs}, $p->{dcol}
        );
    }
    push @f, performance_tail_fields();
    emit_test($name, 'psc_umma_flow_test', \@f, 'performance');
}

# ALU 100% utilization minimum N by physical d-mode (Table 5).
# S*=1WG and D*=2WG in this generator's d-mode naming.
my %performance_level2_min_n = (
    'S4x1F' => 64,
    'S4x1H' => 32,
    'S2x2F' => 64,
    'S1x4F' => 64,
    'D4x1F' => 128,
    'D4x1H' => 64,
    'D2x2F' => 64,
);

sub performance_level2_min_n {
    my ($dm) = @_;
    return $performance_level2_min_n{$dm}
        // die "No Level-2 minimum N for d-mode=$dm";
}

sub validate_performance_level2_n {
    my ($name, $dm, $N) = @_;
    my $min_n = performance_level2_min_n($dm);
    die "Level-2 test $name uses N=$N below $dm minimum N=$min_n"
        if $N < $min_n;
    return $N;
}

# Emit one Build Test=1 row from Performance Target.docx.
# A/B min reuse is the number of following, same-profile instructions that
# consecutively reuse the resource kept by request 0. A and B reuse are
# mutually exclusive. Rows with no reuse use five requests for sustained-rate
# measurement.
# loop (8th table element, default 1) repeats the whole instruction stream:
# every repetition starts with its own keep-loader (reuse=0) followed by the
# reuse consumers. D-column rotation is continuous across repetitions. The
# table loop is a lower bound for reuse rows; extend by whole rounds to 65+.
sub performance_emit_target_case {
    my ($name, $dm, $N, $ws, $sp, $a_min_reuse, $b_min_reuse, $loop) = @_;

    $loop //= 1;
    die "Illegal loop=$loop for $name" if $loop < 1;

    die "A/B reuse cannot both be enabled for $name"
        if $a_min_reuse > 0 && $b_min_reuse > 0;

    my $reuse_count = $a_min_reuse > 0 ? $a_min_reuse : $b_min_reuse;
    my $base_req_num = $reuse_count > 0 ? 1 + $reuse_count : 5;
    my $loop_eff = $reuse_count > 0 ? $loop : 1;
    my $min_loops = int(($MIN_REQ_NUM + $base_req_num - 1) / $base_req_num);
    $loop_eff = $min_loops if $loop_eff < $min_loops;
    my $req_num = $base_req_num * $loop_eff;
    my $n_size = $n_size_val{$N} // die "Unknown performance N=$N";
    my @f = ("req_num = $req_num");

    for my $j (0..$req_num-1) {
        my $i = $j % $base_req_num;
        my %p = (
            n_size => $n_size,
            performance_n_size => $n_size,
            aloc => 0,
            acc => 0,
            age => 0 ,
            ws => $ws,
            sp => $sp,
            bs => 0,
            d_mb_addr => performance_dcol($j, $N),
            group_number => 0,
            qppu_id => 0,
            mask_en => 0,
            a_ls_desc => performance_ls_desc(),
            b_ls_desc => performance_ls_desc(),
        );

        if ($a_min_reuse > 0) {
            $p{a_keep} = 1;
            $p{a_reuse} = 1 if $i > 0;
        }
        elsif ($b_min_reuse > 0) {
            $p{b_keep} = 1;
            $p{b_reuse} = 1 if $i > 0;
            $p{b_buf_sel} = 0;
        }

        push @f, umma_fields(
            $j,
            resolve_dmode($dm, resolve_dtype('f16', \%p))
        );
    }

    push @f, performance_tail_fields();
    emit_test($name, 'psc_umma_flow_test', \@f, 'performance');
}

sub gen_performance {
    print_section_begin("performance");

    # Every entry below is one Build Test=1 row in the updated
    # Performance Target.docx.
    # Format: [name, d-mode, N, ws, sp, A min reuse, B min reuse, loop]
    # loop: minimum repetition count for reuse rows (keep-loader, then
    # min_reuse consumers). All rows are extended to at least 65 requests.
    my @performance_target_tests = (
        # S-4x1-F, ws=0, A from LS, dense
        ['umma_perf_1wg_s4x1f_ws0_dense_n128_test', 'S4x1F', 128, 0, 0, 0, 0, 3],
        ['umma_perf_1wg_s4x1f_ws0_dense_n256_test', 'S4x1F', 256, 0, 0, 0, 0, 3],

        # S-4x1-F, ws=1, A from LS, dense
        ['umma_perf_1wg_s4x1f_ws1_dense_n64_a_reuse1_test', 'S4x1F', 64, 1, 0, 1, 0, 3],
        ['umma_perf_1wg_s4x1f_ws1_dense_n128_test',          'S4x1F', 128, 1, 0, 0, 0, 3],
        ['umma_perf_1wg_s4x1f_ws1_dense_n256_test',          'S4x1F', 256, 1, 0, 0, 0, 3],

        # S-4x1-H, ws=0, A from LS, dense
        ['umma_perf_1wg_s4x1h_ws0_dense_n64_test',  'S4x1H',  64, 0, 0, 0, 0, 3],
        ['umma_perf_1wg_s4x1h_ws0_dense_n128_test', 'S4x1H', 128, 0, 0, 0, 0, 3],
        ['umma_perf_1wg_s4x1h_ws0_dense_n256_test', 'S4x1H', 256, 0, 0, 0, 0, 3],

        # D-4x1-F, ws=0, A from LS, dense/sparse
        ['umma_perf_2wg_d4x1f_ws0_dense_n128_test',  'D4x1F', 128, 0, 0, 0, 0, 3],
        ['umma_perf_2wg_d4x1f_ws0_dense_n256_test',  'D4x1F', 256, 0, 0, 0, 0, 3],
        ['umma_perf_2wg_d4x1f_ws0_sparse_n128_test', 'D4x1F', 128, 0, 1, 0, 0, 3],
        ['umma_perf_2wg_d4x1f_ws0_sparse_n256_test', 'D4x1F', 256, 0, 1, 0, 0, 3],

        # D-4x1-H, ws=0, A from LS, sparse only
        ['umma_perf_2wg_d4x1h_ws0_sparse_n128_test', 'D4x1H', 128, 0, 1, 0, 0, 3],
        ['umma_perf_2wg_d4x1h_ws0_sparse_n256_test', 'D4x1H', 256, 0, 1, 0, 0, 3],

        # S-2x2, ws=1, A from LS, dense/sparse
        ['umma_perf_1wg_s2x2f_ws1_dense_n128_b_reuse1_test',  'S2x2F', 128, 1, 0, 0, 1, 4],
        ['umma_perf_1wg_s2x2f_ws1_dense_n256_b_reuse1_test',  'S2x2F', 256, 1, 0, 0, 1, 4],
        ['umma_perf_1wg_s2x2f_ws1_sparse_n128_b_reuse4_test', 'S2x2F', 128, 1, 1, 0, 4, 2],

        # D-2x2, ws=0, A from LS, dense
        ['umma_perf_2wg_d2x2f_ws0_dense_n128_test',         'D2x2F', 128, 0, 0, 0, 0, 1],
        ['umma_perf_2wg_d2x2f_ws0_dense_n256_test',         'D2x2F', 256, 0, 0, 0, 0, 1],

        # S-1x4, ws=1, A from LS, dense/sparse
        ['umma_perf_1wg_s1x4f_ws1_dense_n256_b_reuse2_test',  'S1x4F', 256, 1, 0, 0, 2, 4],

        # R031-R045: 1WG dense MB/TMEM A-reuse comparison, M128/N32/K16.
    );

    for my $t (@performance_target_tests) {
        performance_emit_target_case(@$t);
    }

    print_section_end("performance");
}

# ============================================================
# Random section脙聝脗聝脙聜脗聝脙聝脗聜脙聜脗聝脙聝脗聝脙聜脗聜脙聝脗聜脙聜脗聜脙聝脗聝脙聜脗聜脙聝脗聜脙聜脗聜脙聝脗聝脙聜脗聝脙聝脗聜脙聜脗聝脙聝脗聝脙聜脗聜脙聝脗聜脙聜脗聝脙聝脗聝脙聜脗聜脙聝脗聜脙聜脗聜脙聝脗聝脙聜脗聝脙聝脗聜脙聜脗聝脙聝脗聝脙聜脗聜脙聝脗聜脙聜脗聜脙聝脗聝脙聜脗聜脙聝脗聜脙聜脗隆脙聝脗聝脙聜脗聝脙聝脗聜脙聜脗聝脙聝脗聝脙聜脗聜脙聝脗聜脙聜脗聝脙聝脗聝脙聜脗聜脙聝脗聜脙聜脗聝脙聝脗聝脙聜脗聝脙聝脗聜脙聜脗聝脙聝脗聝脙聜脗聜脙聝脗聜脙聜脗聜脙聝脗聝脙聜脗聜脙聝脗聜脙聜脗聜脙聝脗聝脙聜脗聝脙聝脗聜脙聜脗聝脙聝脗聝脙聜脗聜脙聝脗聜脙聜脗聝脙聝脗聝脙聜脗聜脙聝脗聜脙聜脗聜脙聝脗聝脙聜脗聝脙聝脗聜脙聜脗聝脙聝脗聝脙聜脗聜脙聝脗聜脙聜脗聜脙聝脗聝脙聜脗聜脙聝脗聜脙聜脗陋one test per random testplan entry
# ============================================================

# Keep the original name as replica 1 for existing regression selectors.
# Replicas use the same profile; the regression launcher owns simulation seeds.
# Normal: subfeature and plan-completion. Large: feature, global and long-burst.
sub emit_random_variants {
    my ($name, $size, $fields_ref) = @_;
    my %replicas = (normal => 3, large => 5);
    my $count = $replicas{$size} // die "Unknown random size '$size' for $name";
    my ($stem) = $name =~ /^(.*)_test$/ or die "Invalid random test name: $name";
    for my $rep (1 .. $count) {
        my $variant = $rep == 1 ? $name : "${stem}_rep${rep}_test";
        emit_test($variant, undef, [@$fields_ref], 'random');
    }
}

# Let the MMA transaction solver choose one of its four regular opcodes
# and jointly solve the instruction fields. Bus, PPU selection and BWG
# allocation keep using the flow-test setup.
sub random_umma_stream_lines {
    my ($resource, $arb) = @_;
    my @profile = (
        "ppu0_ls_vbase_seq = -1",
        "ppu1_ls_vbase_seq = -1",
        "local_bwg_id_seq = -1 ",
        "local_bwg_instr_num = -1",
        (map { "default_$_ = -1" } qw(wg_cnt qppu_id group_number mbar_addr wg_mask)),
    );
    return random_test_lines('', 1, ["req0_opcode = -1", @profile])
        unless defined $resource;

    # Reserve one request per group to exercise the selected resource.
    # The other three slots use the regular MMA solver opcode set.
    if ($resource eq 'LDLSTMB') {
        push @profile, "req0_opcode = OPCODE_G_LDLSTMB";
    } else {
        push @profile, "req0_opcode = OPCODE_G_UMMA";
        push @profile, "req0_aloc = 0", "req0_a_reuse = 0" if $resource eq 'A';
        push @profile, "req0_b_reuse = 0" if $resource eq 'B' || $resource eq 'RemoteB';
        push @profile, "req0_sp = 1", "req0_a_reuse = 0" if $resource eq 'Meta';
        if ($resource eq 'SFA' || $resource eq 'SFB') {
            push @profile, "req0_kind = 4", "req0_bs = 1", "req0_ws = 0",
                           "req0_a_reuse = 0", "req0_b_reuse = 0";
        }
        if ($resource eq 'RemoteB') {
            push @profile, "req0_wg_cnt = 1", "req0_ws = 0", "req0_sp = 0",
                           "req0_kind = 0", "req0_m_size = 4";
        }
    }
    push @profile, map { "req${_}_opcode = -1" } 1 .. 3;
    push @profile, "src_req_stall_resource = $stall_res_val{$resource}",
                   "src_req_done_latency_cycles = 40",
                   "instr_gap_cycle = 0",
                   "default_ppu0_mma_issue_gap_cycle = -1",
                   "default_ppu1_mma_issue_gap_cycle = -1",
                   "umma_arbiter_mode = $arb";
    return random_test_lines('', 4, \@profile);
}

sub gen_random {
    print_section_begin("random");

    # Subfeature random tests (51 entries)
    my @subfeature_tests = (
        ['isa_decode_g_ldlstmb',           'wgcnt'],
        ['isa_decode_g_mbshift',           'wgcnt'],
        ['isa_decode_g_tembar',            'wgcnt'],
        ['isa_decode_g_umma_base',         'wgcnt,dmode'],
        ['isa_decode_g_umma_ws',           'dmode,M,N,dtype,bufferSel,a_keep,a_reuse,b_keep,b_reuse,maxShift,columnShift'],
        ['isa_decode_g_umma_sp',           'wgcnt,ws,sp,bs,dtype,m_size'],
        ['isa_decode_g_umma_bs',           'wgcnt,ws,sp,bs,dtype,m_size'],
        ['isa_decode_g_umma_ws_sp',        'dmode,M,N,dtype,bufferSel,b_keep,b_reuse,maxShift,columnShift'],
        ['isa_decode_g_umma_sp_bs',        'wgcnt,ws,sp,bs,dtype,m_size'],
        ['isa_decode_wgcnt_input_path',    'opcode,wgcnt'],
        ['isa_decode_ldlstmb_ctrl',        'wgcnt,shape,multicast'],
        ['isa_decode_mbshift_ctrl',        'wgcnt'],
        ['isa_decode_tembar_ctrl',         'wgcnt'],
        ['isa_decode_umma_geometry',       'M,N,wgcnt,ws,sp,expected_dmode'],
        ['isa_decode_umma_dtype',          'mode,dtype'],
        ['isa_decode_umma_source_ctrl',    'mode,aloc,a_trans,b_trans,dtype'],
        ['isa_decode_umma_ws_fields',      'mode,a_keep,a_reuse,b_keep,b_reuse,b_buf_sel,maxShift,columnShift'],
        ['isa_decode_umma_sp_bs_ctrl',     'mode,bs,N,dtype,ws,sp,kind,m_size'],
        ['dep_umma_umma_d_raw',            'wgcnt,dmode,D_relation,src_req_done_latency_cycles,src_req_stall_resource'],
        ['dep_mbshift_umma_a_raw',         'wgcnt,previous_mbshift_state,src_req_done_latency_cycles,src_req_stall_resource'],
        ['dep_ldlstmb_umma_mb_raw',        'wgcnt,previous_ldlstmb_state,src_req_done_latency_cycles,src_req_stall_resource'],
        ['dep_umma_mbshift',               'wgcnt,src_req_done_latency_cycles,src_req_stall_resource'],
        ['dep_mbshift_ldlstmb_4x256b',     'wgcnt,shape,previous_mbshift_state,src_req_done_latency_cycles,src_req_stall_resource'],
        ['ldlstmb_shape_split',            'shape,wgcnt'],
        ['ldlstmb_multicast',              'multicast_profile,wgcnt'],
        ['ldlstmb_credit_fifo',           'wgcnt,shape'],
        ['ldlstmb_qppu_not_taken',        'wgcnt,shape,qppu_block_mask,release_pattern,src_req_done_latency_cycles,src_req_stall_resource'],
        ['ldlstmb_cbdata_credit',         'wgcnt,shape,src_req_done_latency_cycles,src_req_stall_resource'],
        ['mbshift_req_done',              'wgcnt,qppu_stall,src_req_done_latency_cycles,src_req_stall_resource'],
        ['umma_inst_table_full',          'opcode,wgcnt,dmode,N,dtype'],
        ['umma_matrix_a_source',          'A_src,dtype,transposeA,dmode,shared_path_state,src_req_done_latency_cycles,src_req_stall_resource'],
        ['umma_a_meta_sfa_reuse',         'wgcnt,dmode,a_keep,a_reuse,sp,bs'],
        ['umma_sfb_column',               'dmode,N,release_group,expected_release_mask,wrap,qppu_stall_pattern,src_req_done_latency_cycles,src_req_stall_resource'],
        ['umma_b_request_order',          'dmode,dtype,transposeB,sp,N,ls_stall,src_req_done_latency_cycles,src_req_stall_resource'],
        ['umma_b_ring_lanerefcnt',        'dmode,target_buffer,subbuffer_relation,ordered_buffer_pair,allocation_case,N,dtype,transposeB,sp,lane_size,reschk_result,reschk_fail_laneid,src_req_done_latency_cycles,src_req_stall_resource'],
        ['umma_b_keep_reuse',             'wgcnt,dmode,b_keep,b_reuse,bufferSel'],
        ['umma_b_maxshift_reuse',         'dmode,M,N,dtype,sp,maxShift,reuse_consumer_count,columnShift_sequence,src_req_done_latency_cycles,src_req_stall_resource'],
        ['center_b_remote',               'dmode,src_req_done_latency_cycles,src_req_stall_resource'],
        ['uop_issue_gate',                'dmode,block_source,stall_len,release_pattern,src_req_done_latency_cycles,src_req_stall_resource'],
        ['uop_n8_sequence',               'dmode,N,dummy_case,stall_pattern,src_req_done_latency_cycles,src_req_stall_resource'],
        ['uop_s2x2f_sequence',            'N,qppu_ready_pattern,mode_transition,stall_pattern,src_req_done_latency_cycles,src_req_stall_resource'],
        ['uop_d2x2f_2wg',                 ''],
        ['uop_dmode_sequence',            'dmode,N,qppu_stall,src_req_done_latency_cycles,src_req_stall_resource'],
        ['tembar_async_gating',           'wgcnt,async_mix,local_output_stall,src_req_done_latency_cycles,src_req_stall_resource'],
        ['tembar_2wg_local',              'wgcnt'],
        ['tembar_wgcnt_independence',     'wgcnt'],
        ['pipeline_1wg_cross_stage',     'opcode,wgcnt'],
        ['pipeline_2wg_local',           'opcode,wgcnt,dmode'],
        ['pipeline_mixed_merge',         'opcode,wgcnt'],
        ['pipeline_cross_entry',         'wgcnt,dmode'],
        ['pipeline_1wg_blocks_2wg',      'wgcnt,dmode'],
    );

    for my $entry (@subfeature_tests) {
        my ($name, $fields) = @$entry;
        my @lines = $name eq 'isa_decode_wgcnt_input_path'
            ? random_umma_stream_lines()
            : random_test_lines($fields, 4, [random_request_profile($name, 4)], $name);
        emit_random_variants("umma_random_sub_${name}_test", 'normal', \@lines);
    }

    # Feature random tests (11 entries)
    my @feature_tests = (
        ['isa_decode_full',     'wgcnt,dmode,M,N,dtype,bufferSel,a_keep,a_reuse,b_keep,b_reuse,maxShift,columnShift,opcode,shape,multicast,ws,sp,bs,mode,aloc,a_trans,b_trans,b_buf_sel'],
        ['instr_issue_ctrl_full', 'wgcnt,dmode,D_relation,previous_mbshift_state,previous_ldlstmb_state,shape,src_req_done_latency_cycles,src_req_stall_resource'],
        ['instr_issue_ctrl_full_dependency_hit', 'dependency_type,wgcnt,qppu_id,group_number,D_relation,producer_state_at_consumer_issue,intervening_count,intervening_relation,src_req_done_latency_cycles,src_req_stall_resource'],
        ['ldlstmb_ctrl_full',   'shape,wgcnt,multicast_profile,stall_source,qppu_block_mask,release_pattern,src_req_done_latency_cycles,src_req_stall_resource, multicast'],
        ['mbshift_ctrl_full',   'wgcnt,qppu_stall,src_req_done_latency_cycles,src_req_stall_resource'],
        ['umma_inst_table_full','opcode,wgcnt,dmode,N,dtype'],
        ['umma_src_read_full',  'A_src,dtype,transposeA,dmode,shared_path_state,reuse_domain,instruction_count,N,release_group,wrap,qppu_stall_pattern,transposeB,sp,ls_stall,target_buffer,subbuffer_relation,allocation_case,lane_size,reschk_result,reschk_fail_laneid,M,maxShift,columnShift_sequence,reuse_pair_type,keep_wg_id,reuse_wg_id,keep_wgcnt,reuse_wgcnt,keep_dmode,reuse_dmode,keep_resource_domain,reuse_resource_domain,keep_target_buffer,reuse_target_buffer,reuse_result,src_req_done_latency_cycles,src_req_stall_resource'],
        ['center_b_full',       'dmode'],
        ['uop_issue_full',      'dmode,block_source,stall_len,release_pattern,N,dummy_case,stall_pattern,qppu_ready_pattern,mode_transition,peer_data_latency,remote_pattern,local_ready_pattern,qppu_stall,src_req_done_latency_cycles,src_req_stall_resource'],
        ['tembar_full',         'wgcnt,async_mix,local_output_stall,local_done_stall,wgcnt_mix,src_req_done_latency_cycles,src_req_stall_resource'],
        ['pipeline_full',       'opcode,wgcnt,dmode'],
    );

    for my $entry (@feature_tests) {
        my ($name, $fields, $extra_ref) = @$entry;
        my @lines = ($name eq 'pipeline_full' || $name eq 'isa_decode_full')
            ? random_umma_stream_lines()
            : random_test_lines($fields, 8, [
                random_request_profile($name, 8), @{$extra_ref // []},
            ], $name);
        emit_random_variants("umma_random_feat_${name}_test", 'large', \@lines);
    }

    emit_random_variants("umma_random_global_test", 'large', [
        random_umma_stream_lines(),
    ]);


    # ---- Concrete coverage for previously plan-only Random categories ----
    my @plan_completion_random_tests = (
        ['isa_decode_g_ldlstmb_control_fields_ldlstmb_behavior_control_field_sweep', 'wgcnt,shape,multicast', 4],
        ['isa_decode_g_mbshift_control_fields_mbshift_one_wg_two_wg_path_sweep', 'wgcnt', 4],
        ['isa_decode_g_tembar_control_fields_tembar_one_wg_two_wg_path_sweep', 'wgcnt', 4],
        ['isa_decode_g_umma_geometry_m_n_and_d_mode_field_sweep', 'wgcnt,M,N,ws,sp', 4],
        ['isa_decode_g_umma_data_type_data_type_control_sweep_by_mode', 'dtype,mode', 4],
        ['isa_decode_g_umma_ws_fields_ws_state_field_sweep', 'a_keep,a_reuse,b_keep,b_reuse,maxShift,columnShift,mode', 4],
        ['isa_decode_g_umma_sp_bs_control_sp_bs_resource_control_sweep', 'N,dtype,bs,mode,ws,sp,kind,m_size', 4],
        ['mbshift_stress_random', 'wgcnt', 8],
        ['umma_instruction_table_instruction_table_full_resource_check', 'wgcnt,opcode', 8],
        ['center_b_buffer_remote_b_fifo_and_peer_backpressure', 'dmode', 4],
        ['uop_issue_ctrl_uop', 'dmode', 4],
        ['uop_issue_ctrl_s_2x2_f_sequence', 'N', 4],
        ['uop_issue_ctrl_d_2x2_f_two_wg', 'wgcnt,opcode', 4],
        ['uop_issue_ctrl_d_mode_uop_sequence', 'dmode,N', 4],
        ['tembar_two_wg_tembar_direct_ppu_input_and_local_completion_0', 'wgcnt,opcode', 4],
        ['pipeline_interaction_two_wg_single_ppu_lifecycle', 'wgcnt,opcode', 8],
    );
    for my $entry (@plan_completion_random_tests) {
        my ($name, $fields, $req_num) = @$entry;
        my @profile = random_request_profile($name, $req_num);
        emit_random_variants("umma_random_${name}_test", 'normal', [
            random_test_lines($fields, $req_num, \@profile),
        ]);
    }

    # ---- Random long-burst tests ----
    # Sustained >8-instruction randomized streams where every stall resource is
    # enabled (one variant per resource) and the source-request done latency is
    # randomized (a distinct value per resource). The 16-request template
    # is repeated in full while the selected stall resource / latency are
    # applied by the driver across the whole long stream.
    my @random_stall_res = qw(A B Meta SFA SFB LDLSTMB RemoteB);
    my %random_long_fields = (
        # long mixed-mode stream (4x1/2x2 geometries)
        'long_4x1_mix'  => 'dmode,M,N,dtype,aloc,a_trans,b_trans,sp,bs,bufferSel,wgcnt',
        'long_geom_mix' => 'dmode,M,N,dtype,aloc,sp,bs,wgcnt',
    );
    for my $flavor (sort keys %random_long_fields) {
        for my $res_name (@random_stall_res) {
            my $res = $stall_res_val{$res_name};
            my @profile = (random_request_profile('global', 16));
            push @profile,
                "src_req_stall_resource = $res",
                "src_req_done_latency_cycles = " . ($res * 2 - 1);
            emit_random_variants("umma_random_${flavor}_stall_${res_name}_test", 'large', [
                random_test_lines($random_long_fields{$flavor}, 16, \@profile),
            ]);
        }
    }

    # ---- Random long-burst stress with per-resource backpressure ----
    for my $res_name (@random_stall_res) {
        for my $arb (0 .. 3) {
            emit_random_variants("umma_random_stress_backpressure_${res_name}_arb${arb}_test",
                                 'large', [random_umma_stream_lines($res_name, $arb)]);
        }
    }

    print_section_end("random");
}

# ============================================================
# Group definitions
# ============================================================

sub gen_groups {
    print "\n// ============================================================\n";
    print "// Group definitions\n";
    print "// ============================================================\n\n";

    my $total = 0;
    for my $s (@section_list) {
        printf "group ummactrl_%s_group: umma_ctrl%s_test             // test_number = %d\n",
            $s, $s, $test_cnter{$s};
        $total += $test_cnter{$s};
    }

    print "group ummactrl_all_group:";
    my @groups = grep { $_ ne 'base' } @section_list;
    my @group_sections = map { "umma_ctrl" . $_ . "_test" } @groups;
    print join(", ", @group_sections);
    print "\n";
    print "//total number: $total\n";
}

# ============================================================
# Corner tests: user-handwritten instruction streams
#
# Hand-write corner tests directly in gen_corner_content() below using
# emit_test(name, parent, [fields...], "directed"). Parent defaults to
# psc_umma_flow_test. Field lines use the same syntax as the directed
# section (see gen_directed for examples). The tests are emitted inside
# the directed section (called from gen_directed before its section
# end), so the directed list/group includes them.
# ============================================================

sub gen_corner_content {

    # ---- Handwritten corner tests below; edit freely ----------------
    # Use the same umma_fields/resolve_dmode style as gen_directed:
    #
    # emit_test(
    #     "umma_corner_<name>_test",
    #     undef,
    #     [
    #         "req_num = 4",
    #         umma_fields(0, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, group_number => 0, qppu_id => 0, d_mb_addr => 0 })),
    #         umma_fields(1, resolve_dmode('D2x2F', { n_size => 4, aloc => 1, acc => 0, sp => 0, bs => 0, group_number => 1, qppu_id => 1, d_mb_addr => 64 })),
    #         umma_fields(2, resolve_dmode('D2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, group_number => 2, qppu_id => 2, d_mb_addr => 128 })),
    #         umma_fields(3, resolve_dmode('D2x2F', { n_size => 4, aloc => 1, acc => 0, sp => 0, bs => 0, group_number => 3, qppu_id => 3, d_mb_addr => 192 })),
    #         "instr_gap_cycle = 0",
    #         "src_req_done_latency_cycles = 0",
    #     ],
    #     "directed"
    # );

    # TS5GPU-509: MBSHIFT dependency check RAW/WAR window. Entry release
    # at last-uop issue (before QPPU done) lets a 4th UMMA pop and evict
    # the oldest slot, losing its MBSHIFT dependency vector entry; valid
    # register shifts on done while the address register shifts on push
    # (misaligned), and push/done same-cycle drops the done branch. Here:
    # MBSHIFT then three UMMA A-from-MB readers back-to-back so the 4th
    # dependent instruction (a second MBSHIFT) issues inside the eviction
    # window. Checker dependency checks (CP-DEP-*) catch the missed stall.
    emit_test(
        "umma_corner_mbshift_dep_eviction_test",
        undef,
        [
            "req_num = 5",
            mbshift_fields(0, { wg_cnt => 0, group_number => 0, qppu_id => 0, mb_addr => 256 }),
            umma_fields(1, resolve_dmode('S4x1F', { n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 0, group_number => 0, qppu_id => 0, d_mb_addr => 256 })),
            umma_fields(2, resolve_dmode('S4x1F', { n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 0, group_number => 0, qppu_id => 0, d_mb_addr => 320 })),
            umma_fields(3, resolve_dmode('S4x1F', { n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 0, group_number => 0, qppu_id => 0, d_mb_addr => 384 })),
            mbshift_fields(4, { wg_cnt => 0, group_number => 0, qppu_id => 0, mb_addr => 256 }),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 20",
        ],
        "directed"
    );
    # WS B-buffer keep/reuse corner with b_sel rotation and ws switch.
    # Phase 1 (ws=1, M=128, N=64, 4x1F/S-4x1-F): first instruction is
    # keep-only on b_sel0; each following keep+reuse instruction uses a
    # different b_sel (1,2,3), so every reuse targets a sub-buffer that
    # was never kept -- all are reuse misses (legal, fresh B read).
    # Phase 2 (ws=0, M=128, N=16): b_sel=0 only. keep_clear fires on the
    # first ws=0 instruction (ws==0 term), so its reuse misses; the same
    # ws=0 keep+reuse repeats, giving a miss on entry then hits while the
    # ws=0 keep persists across the remaining instructions.
    emit_test(
        "umma_corner_ws_switch_bsel_rotate_reuse_test",
        undef,
        [
            "req_num = 9",
            umma_fields(0, resolve_dmode('S4x1F', { m_size => 32, wg_cnt => 0, n_size => 8, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 1, qppu_id => 0, group_number => 0, b_keep => 1, b_reuse => 0, b_buf_sel => 0 })),
            umma_fields(1, resolve_dmode('S4x1F', { m_size => 32, wg_cnt => 0, n_size => 8, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 1, qppu_id => 0, group_number => 0, b_keep => 1, b_reuse => 1, b_buf_sel => 1 })),
            umma_fields(2, resolve_dmode('S4x1F', { m_size => 32, wg_cnt => 0, n_size => 8, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 1, qppu_id => 0, group_number => 0, b_keep => 1, b_reuse => 1, b_buf_sel => 2 })),
            umma_fields(3, resolve_dmode('S4x1F', { m_size => 32, wg_cnt => 0, n_size => 8, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 1, qppu_id => 0, group_number => 0, b_keep => 1, b_reuse => 1, b_buf_sel => 3 })),
            umma_fields(4, resolve_dmode('S4x1F', { m_size => 32, wg_cnt => 0, n_size => 2, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 0, qppu_id => 0, group_number => 0, b_keep => 1, b_reuse => 1, b_buf_sel => 0 })),
            umma_fields(5, resolve_dmode('S4x1F', { m_size => 32, wg_cnt => 0, n_size => 2, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 0, qppu_id => 0, group_number => 0, b_keep => 1, b_reuse => 1, b_buf_sel => 0 })),
            umma_fields(6, resolve_dmode('S4x1F', { m_size => 32, wg_cnt => 0, n_size => 2, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 0, qppu_id => 0, group_number => 0, b_keep => 1, b_reuse => 1, b_buf_sel => 0 })),
            umma_fields(7, resolve_dmode('S4x1F', { m_size => 32, wg_cnt => 0, n_size => 2, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 0, qppu_id => 0, group_number => 0, b_keep => 1, b_reuse => 1, b_buf_sel => 0 })),
            umma_fields(8, resolve_dmode('S4x1F', { m_size => 32, wg_cnt => 0, n_size => 2, aloc => 0, acc => 0, sp => 0, bs => 0, ws => 0, qppu_id => 0, group_number => 0, b_keep => 1, b_reuse => 1, b_buf_sel => 0 })),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ],
        "directed"
    );

    # A and B double keep+reuse with maxShift=32 (raw 3). Back-to-back
    # adjacent instructions (same 1WG S2x2F geometry, same b_buf_sel) so both
    # the A adjacency chain and the B kept sub-buffer chain hit: the first
    # keeps A and B with max_shift=32, the immediately following one sets
    # a_reuse+b_reuse (forced a_keep) with the identical max_shift=32.
    emit_test(
        "umma_corner_a_b_keep_reuse_maxshift32_test",
        undef,
        [
            "req_num = 2",
            umma_fields(0, resolve_dmode('S2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, a_keep => 1, b_keep => 1, b_buf_sel => 0, max_shift => 32 })),
            umma_fields(1, resolve_dmode('S2x2F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, a_reuse => 1, a_keep => 1, b_reuse => 1, b_keep => 1, b_buf_sel => 0, max_shift => 32 })),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ],
        "directed"
    );

   emit_test(
        "umma_corner_dummp_interupt_test",
        undef,
        [
            "req_num = 30",
            # 30-instruction accumulate chain: every instruction targets D
            # column 0 with acc=1, so each G_UMMA depends on the previous
            # one's D write. The first four keep the ws=1 b_sel rotation
            # (phase 1); req4 and later use the ws=0 b_sel=0 shape below.
            # The remaining requests are described by the default_* fields
            # instead of repeating reqN_ lines: the bench falls back to
            # default_<field> for any absent per-request plusarg.
            "default_opcode = OPCODE_G_UMMA",
            "default_wg_cnt = 0",
            "default_m_size = 2",
            "default_n_size = 8",
            "default_ws = 1",
            "default_sp = 1",
            "default_aloc = 0",
            "default_acc = 1",
            "default_bs = 0",
            "default_d_mb_addr = 0",
            "default_qppu_id = 0",
            "default_group_number = 0",
            "default_b_keep = 1",
            "default_b_reuse = 1",
            "default_b_buf_sel = 0",
            umma_fields(0, resolve_dmode('S4x1H', { m_size => 32, wg_cnt => 0, n_size => 2, aloc => 0, acc => 1, sp => 0, bs => 0, ws => 1, d_mb_addr=>0, qppu_id => 0, group_number => 0, b_keep => 1, b_reuse => 0, b_buf_sel => 0 })),
            umma_fields(1, resolve_dmode('S4x1H', { m_size => 32, wg_cnt => 0, n_size => 2, aloc => 0, acc => 1, sp => 0, bs => 0, ws => 1, d_mb_addr=>0, qppu_id => 0, group_number => 0, b_keep => 1, b_reuse => 1, b_buf_sel => 1 })),
            umma_fields(2, resolve_dmode('S4x1H', { m_size => 32, wg_cnt => 0, n_size => 2, aloc => 0, acc => 1, sp => 0, bs => 0, ws => 1, d_mb_addr=>0, qppu_id => 0, group_number => 0, b_keep => 1, b_reuse => 1, b_buf_sel => 2 })),
            umma_fields(3, resolve_dmode('S4x1H', { m_size => 32, wg_cnt => 0, n_size => 2, aloc => 0, acc => 1, sp => 0, bs => 0, ws => 1, d_mb_addr=>0, qppu_id => 0, group_number => 0, b_keep => 1, b_reuse => 1, b_buf_sel => 3 })),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ],
        "directed"
    );

    emit_test(
        "umma_corner_entry1_alloc_done_entry2_stall_entry3_nodep_bs_test",
        undef,
        [
            "req_num = 4",
            umma_fields(0,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 1, ws => 0, qppu_id => 0, group_number => 0, m_size => 1, kind =>4,  d_mb_addr => 256 }),
            ldlstmb_fields(1, { wg_cnt => 0, qppu_id => 0, group_number => 1, shape => 2, multicast => 0, decompress => 0 }),
            umma_fields(2,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 1, ws => 0, qppu_id => 0, group_number => 1, m_size => 1, kind =>4,  d_mb_addr => 352 }),
            umma_fields(3,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 1, ws => 0, qppu_id => 0, group_number => 2, m_size => 1, kind =>4,  d_mb_addr => 416 }),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ],
        "directed"
    );

    emit_test(
        "umma_corner_entry1_alloc_done_entry2_stall_entry3_nodep_bs_sp_test",
        undef,
        [
            "req_num = 4",
            umma_fields(0,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 1, ws => 0, qppu_id => 0, group_number => 0, m_size => 1, kind =>4,  d_mb_addr => 256 }),
            ldlstmb_fields(1, { wg_cnt => 0, qppu_id => 0, group_number => 1, shape => 2, multicast => 0, decompress => 0 }),
            umma_fields(2,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 1, ws => 0, sp=>1, qppu_id => 0, group_number => 1, m_size => 1, kind =>4,  d_mb_addr => 352 }),
            umma_fields(3,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 1, ws => 0, qppu_id => 0, group_number => 2, m_size => 1, kind =>4,  d_mb_addr => 416 }),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ],
        "directed"
    );

    emit_test(
        "umma_corner_entry1_alloc_done_entry2_stall_entry3_nodep_sp_test",
        undef,
        [
            "req_num = 4",
            umma_fields(0,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 1, ws => 0, qppu_id => 0, group_number => 0, m_size => 1, kind =>4,  d_mb_addr => 256 }),
            ldlstmb_fields(1, { wg_cnt => 0, qppu_id => 0, group_number => 1, shape => 2, multicast => 0, decompress => 0 }),
            umma_fields(2,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 0, ws => 0, sp=>1, qppu_id => 0, group_number => 1, m_size => 1, kind =>4,  d_mb_addr => 352 }),
            umma_fields(3,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 1, ws => 0, qppu_id => 0, group_number => 2, m_size => 1, kind =>4,  d_mb_addr => 416 }),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ],
        "directed"
    );

    emit_test(
        "umma_corner_entry1_alloc_done_entry2_stall_entry3_nodep_bs_2wg_test",
        undef,
        [
            "req_num = 4",
            umma_fields(0,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 1, ws => 0, qppu_id => 0, group_number => 0, m_size => 1, kind =>4,  d_mb_addr => 256 }),
            ldlstmb_fields(1, { wg_cnt => 1, qppu_id => 0, group_number => 1, shape => 2, multicast => 0, decompress => 0 }),
            umma_fields(2,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 1, ws => 0, qppu_id => 0, group_number => 1, m_size => 1, kind =>4,  d_mb_addr => 352 }),
            umma_fields(3,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 1, ws => 0, qppu_id => 0, group_number => 2, m_size => 1, kind =>4,  d_mb_addr => 416 }),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ],
        "directed"
    );

    emit_test(
        "umma_corner_entry1_alloc_done_entry2_stall_entry3_nodep_bs_sp_2wg_test",
        undef,
        [
            "req_num = 4",
            umma_fields(0,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 1, ws => 0, qppu_id => 0, group_number => 0, m_size => 1, kind =>4,  d_mb_addr => 256 }),
            ldlstmb_fields(1, { wg_cnt => 1, qppu_id => 0, group_number => 1, shape => 2, multicast => 0, decompress => 0 }),
            umma_fields(2,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 1, ws => 0, sp=>1, qppu_id => 0, group_number => 1, m_size => 1, kind =>4,  d_mb_addr => 352 }),
            umma_fields(3,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 1, ws => 0, qppu_id => 0, group_number => 2, m_size => 1, kind =>4,  d_mb_addr => 416 }),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ],
        "directed"
    );

    emit_test(
        "umma_corner_entry1_alloc_done_entry2_stall_entry3_nodep_sp_2wg_test",
        undef,
        [
            "req_num = 4",
            umma_fields(0,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 1, ws => 0, qppu_id => 0, group_number => 0, m_size => 1, kind =>4,  d_mb_addr => 256 }),
            ldlstmb_fields(1, { wg_cnt => 1, qppu_id => 0, group_number => 1, shape => 2, multicast => 0, decompress => 0 }),
            umma_fields(2,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 0, ws => 0, sp=>1, qppu_id => 0, group_number => 1, m_size => 1, kind =>4,  d_mb_addr => 352 }),
            umma_fields(3,  { wg_cnt => 0, n_size => 8, aloc => 1, acc => 0, sp => 0, bs => 1, ws => 0, qppu_id => 0, group_number => 2, m_size => 1, kind =>4,  d_mb_addr => 416 }),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ],
        "directed"
    );


    emit_test(
        "umma_corner_maxshift32_following_umma_interupt_b_clear_test",
        undef,
        [
            "req_num = 2",
            # Producer: 1WG FP16 S4x1F (M=128, ws=1) with maxShift=32 and
            # b_keep=1. ws=1 + kind=0 is the only combination that keeps
            # max_shift and b_keep legal (MX kinds force ws=0, and ws=0
            # clears both max_shift and b_keep in normalize_umma_fields).
            umma_fields(0, { wg_cnt => 0, n_size => 64, qppu_id => 0, group_number => 0,
                             m_size => 4, kind => 0, ws => 1, sp => 1, bs => 0,
                             d_mb_addr => 256, max_shift => 32, b_keep => 1,
                             b_buf_sel => 0 , column_shift => 0}),
            # Consumer: 1WG UMMA with b_reuse=1. Its sp=1 (vs the producer's
            # sp=0) fires the RTL d0_b_buffer_keep_clear
            # (ws&&(sparse change) term), so the reuse must MISS and a
            # fresh full B read must be issued.
            umma_fields(1, { wg_cnt => 0, n_size => 1, qppu_id => 1, group_number => 0,
                              ws => 0, sp => 0, bs => 0,
                             b_reuse =>0 }),
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ],
        "directed"
    );
    # ============================================================
    # B keep/reuse coverage chain (RTL d0_bN_reuse_hit) - CORNER.
    #
    # Three covergroups (cg_b_clear_conditions_by_seen_buf,
    # cg_b_buf_switch_reuse, cg_b_reuse_distance) all sample behind
    #   b_chain_reuse_hits[p_buf_sel] === 1'b1
    # which is the RTL pulse
    #   d0_bN_reuse_hit = !d0_b_buffer_keep_clear & d0_valid_rise_edge
    #                     & b_reuse & d1_instr_bN_keep
    #                     & (reuse_index == d1_instr_bN_reuse_index)
    # That pulse needs ALL of:
    #   * keep_clear quiet: same d_mode and b_sub_buf_num, and with ws=1
    #     the same n_size and sparse as the previous B instruction;
    #   * b_reuse=1 on the current instruction;
    #   * d1_instr_bN_keep=1: an earlier instruction landed in the SAME
    #     physical sub-buffer with b_keep=1;
    #   * the full 33-bit reuse_index to match:
    #       {wg_cnt, ppu_id, group_id, v_buf_sel, kind, b_type, m_size,
    #        n_size, b_trans_en, b_sw, sparse, ws}
    #     where b_sw is the b_ls_desc swizzle field. Leaving b_ls_desc or
    #     b_trans to randomize makes the two instructions' indices differ,
    #     which is why the random / old directed tests never lit these bins.
    # Every request below therefore pins the whole index (incl. b_ls_desc
    # and b_trans) and the instructions are issued back-to-back so the
    # instruction-accept pulse overlaps the b_read_ctrl rise-edge cycle.
    # n_size=8 dense 1WG ws=1 gives b_sub_buf_num=4, i.e. p_buf_sel is the
    # logical b_buf_sel and all four sub-buffers exist.
    # ============================================================
    my $b_idx = {
        kind => 0, b_type => 0, m_size => 2, n_size => 8,
        ws => 1, wg_cnt => 0, sp => 0, bs => 0,
        b_trans => 0, b_ls_desc => 256,
        qppu_id => 0, group_number => 0,
    };
    # Build one B-path UMMA with an explicit buffer/keep/reuse triple.
    my $b_req = sub {
        my ($idx, $buf, $keep, $reuse, $extra) = @_;
        my %p = (%$b_idx, %{$extra // {}},
                 b_buf_sel => $buf, b_keep => $keep, b_reuse => $reuse);
        return umma_fields($idx, resolve_dmode('S2x2F', \%p));
    };

    # ---- 1. Dense hit chain: keeper then back-to-back reusers ----
    # Lights b_instr_chain_match / cg_b_reuse_hit_chain and marks buffer 0
    # as a seen reuse buffer (b_reuse_seen_bufs[0]).
    emit_test(
        "umma_corner_b_reuse_hit_dense_chain_test",
        undef,
        [
            "req_num = 9",
            $b_req->(0, 0, 1, 0),                        # keeper buf0
            (map { $b_req->($_, 0, 1, 1) } 1..8),        # 8 reusers buf0
            "instr_gap_cycle = 0",
            "src_req_done_latency_cycles = 0",
        ],
        "directed"
    );

    # ---- 2. Sub-buffer switch reuse: keeper(curr), middle(prev), reuser(curr) ----
    # The middle instruction lands in a different physical sub-buffer, so the
    # accepted predecessor of the reuser is prev != curr while the kept
    # buffer curr still holds its keep/index from the keeper. Covers all 12
    # non-diagonal (prev_buf, curr_buf) crosses of cg_b_buf_switch_reuse.
    {
        my @f = ("req_num = 36",
                 "instr_gap_cycle = 0",
                 "src_req_done_latency_cycles = 0");
        my $i = 0;
        for my $curr (0..3) {
            for my $prev (0..3) {
                next if $prev == $curr;
                push @f, $b_req->($i++, $curr, 1, 0);   # keeper  -> curr
                push @f, $b_req->($i++, $prev, 1, 0);   # middle  -> prev
                push @f, $b_req->($i++, $curr, 1, 1);   # reuser  -> curr (hit)
            }
        }
        emit_test("umma_corner_b_reuse_switch_buf_test", undef, \@f, "directed");
    }

    # ---- 3. Keep-clear reason x seen sub-buffer ----
    # For each sub-buffer: hit once (marks the buffer seen), then issue one
    # instruction per RTL keep_clear term (d_mode change, ws+n_size change,
    # ws+sparse change). Covers 4 x 3 = 12 crosses of
    # cg_b_clear_conditions_by_seen_buf.
    {
        my @f = ("req_num = 20",
                 "instr_gap_cycle = 0",
                 "src_req_done_latency_cycles = 0");
        my $i = 0;
        for my $buf (0..3) {
            push @f, $b_req->($i++, $buf, 1, 0);              # keeper
            push @f, $b_req->($i++, $buf, 1, 1);              # hit -> seen
            # d_mode change: m_size 2 -> 4 (S2x2F -> S4x1F)
            push @f, $b_req->($i++, $buf, 0, 0, { m_size => 4 });
            # n_size change (ws=1): 8 -> 16
            push @f, $b_req->($i++, $buf, 0, 0, { n_size => 16 });
            # sparse change (ws=1): sp 0 -> 1
            push @f, $b_req->($i++, $buf, 0, 0, { sp => 1 });
        }
        emit_test("umma_corner_b_reuse_clear_reason_test", undef, \@f, "directed");
    }

    # ---- 4. Reuse distance: other-buffer instructions between keeper and reuser ----
    # keeper(buf), 1 / 2 / 4 instructions on a DIFFERENT buffer (identical
    # geometry so no keep_clear), then reuser(buf). Covers
    # cp_b_buf_sel x cp_b_other_buf_count {1, 2-3, 4+} of cg_b_reuse_distance.
    {
        my @f = ("req_num = 52",
                 "instr_gap_cycle = 0",
                 "src_req_done_latency_cycles = 0");
        my $i = 0;
        for my $buf (0..3) {
            my $other = ($buf + 1) % 4;
            for my $dist (1, 2, 4) {
                push @f, $b_req->($i++, $buf, 1, 0);          # keeper
                for (1 .. $dist) {
                    push @f, $b_req->($i++, $other, 0, 0);    # unrelated buffer
                }
                push @f, $b_req->($i++, $buf, 1, 1);          # reuser (hit)
            }
        }
        emit_test("umma_corner_b_reuse_distance_test", undef, \@f, "directed");
    }

    # ---- 5. dmode x sub-buffer x long reuse chain ----
    # Long keep+reuse chains per (ws=1 dmode, b_buf_sel): keeper then 4
    # consecutive keep+reuse instructions on the SAME sub-buffer with the
    # full reuse_key held constant (b_ls_desc swizzle and b_trans pinned,
    # same n_size/sparse so keep_clear stays quiet). Each chain member
    # carries b_keep=1 so the chain keeps extending:
    #   keeper        -> chain_len 1  (b_keep only)
    #   reuse #1      -> chain_len 2  -> bin chain_2  (already covered)
    #   reuse #2      -> chain_len 3  -> bin chain_3
    #   reuse #3..#4  -> chain_len 4+ -> bin chain_4plus
    # Swept over the ws=1 dmode shapes (S1x4F M=32, S2x2F M=64, S4x1F
    # M=128 with the ws-bit forced to 1) and over every legal sub-buffer
    # b0..b3 (n_size=8 dense 1WG ws=1 -> b_sub_buf_num=4, p_buf_sel passes
    # the logical b_buf_sel straight through). Covers
    # cx_dmode_buf_chain (dmode x b_buf_sel x chain_len) of
    # cg_umma_b_instr_reuse_chain and cx_buf_reuse_chain of
    # cg_b_reuse_hit_chain.
    # dmode S4x1H is ws=0 by the f16 shape constraint (c_b_keep_reuse forces
    # b_keep=0 there), so it cannot host a b reuse chain and is not swept.
    for my $dmode_w (['S1x4F', 1], ['S2x2F', 2], ['S4x1F', 4]) {
            my ($dm, $ms) = @$dmode_w;
            my $tag = lc($dm);
            my @f = ("req_num = 20",
                     "instr_gap_cycle = 0",
                     "src_req_done_latency_cycles = 0");
        my $i = 0;
        for my $buf (0..3) {
            my %base = (
                kind => 0, b_type => 0, m_size => $ms, n_size => 8,
                ws => 1, wg_cnt => 0, sp => 0, bs => 0,
                b_trans => 0, b_ls_desc => 256,
                qppu_id => 0, group_number => 0,
                b_buf_sel => $buf,
            );
            push @f, umma_fields($i++, resolve_dmode($dm, { %base, b_keep => 1, b_reuse => 0 }));
            for my $j (1..4) {
                push @f, umma_fields($i++, resolve_dmode($dm, { %base, b_keep => 1, b_reuse => 1 }));
            }
        }
        emit_test("umma_corner_b_reuse_chain_dmode_${tag}_test", undef, \@f, "directed");
    }

    # ---- 6. Reuse-key fields on a successful hit: max_shift x v_buf_sel ----
    # cg_umma_b_reuse_key_fields samples only when the RTL d0_bN_reuse_hit
    # verdict is 1.  B reuse is legal only for ws=1 and 1WG, so the variable
    # fields are max_shift (0/8/16/32) x logical v_buf_sel (b_buf_sel 0..3).
    # A keeper plus a reuser on the same buffer lights one hit per
    # (max_shift, v_buf_sel) bin (16 total).  instr_gap_cycle=2 supplies the
    # d0_valid_rise_edge that the hit pulse needs.
    {
        my @f = ("req_num = 32",
                 "instr_gap_cycle = 2",
                 "src_req_done_latency_cycles = 0");
        my $i = 0;
        for my $ms (0, 8, 16, 32) {
            for my $buf (0..3) {
                push @f, $b_req->($i++, $buf, 1, 0, { max_shift => $ms });
                push @f, $b_req->($i++, $buf, 1, 1, { max_shift => $ms });
            }
        }
        emit_test("umma_corner_b_reuse_key_fields_test", undef, \@f, "directed");
    }

    # Exercise all four group_number[3:2] values with the default PC sequence.
    # Keep the legacy test names for regression compatibility.
    emit_test(
        "umma_corner_mma_pc_groupid_highbits_test",
        undef,
        [
            "req_num = 8",
            ldlstmb_fields(0, { wg_cnt => 0, shape => 0, multicast => 0, decompress => 0,
                                mb_addr => 0, group_number => 12, qppu_id => 0 }),
            mbshift_fields(1, { wg_cnt => 0, mb_addr => 64, group_number => 0, qppu_id => 1 }),
            ldlstmb_fields(2, { wg_cnt => 0, shape => 0, multicast => 0, decompress => 0,
                                mb_addr => 128, group_number => 4, qppu_id => 2 }),
            mbshift_fields(3, { wg_cnt => 0, mb_addr => 192, group_number => 8, qppu_id => 3 }),
            ldlstmb_fields(4, { wg_cnt => 1, shape => 0, multicast => 0, decompress => 0,
                                mb_addr => 256, group_number => 0, qppu_id => 0 }),
            mbshift_fields(5, { wg_cnt => 1, mb_addr => 320, group_number => 12, qppu_id => 1 }),
            ldlstmb_fields(6, { wg_cnt => 1, shape => 0, multicast => 0, decompress => 0,
                                mb_addr => 384, group_number => 4, qppu_id => 2 }),
            mbshift_fields(7, { wg_cnt => 1, mb_addr => 448, group_number => 8, qppu_id => 3 }),
        ],
        "directed"
    );
    # Exercise the same group_number[3:2] transitions on TEMBAR packets.
    {
        my @pairs = ([0, 12], [1, 0], [2, 4], [3, 8], [0, 0], [1, 12], [2, 4], [3, 8]);
        my @f = ("req_num = 8",
                 "instr_gap_cycle = 0");
        my $i = 0;
        for my $pr (@pairs) {
            my ($qp, $gn) = @$pr;
            push @f, tembar_fields($i, {
                wg_cnt => 0, local_bwg_id => ($i % 16),
                mbar_addr => (64 * $i), wg_mask => 0xffff,
                group_number => $gn, qppu_id => $qp,
            });
            $i++;
        }
        emit_test("umma_corner_mma_tembar_pc_groupid_highbits_test", undef, [@f], "directed");
    }
    # One LDLSTMB with the existing source-stall control set to 100 cycles.
    emit_test("umma_corner_ldlstmb_128x256b_cbdata_credit_stall_lat100_test", undef, [
        "req_num = 1",
        "src_req_stall_resource = $stall_res_val{LDLSTMB}",
        "src_req_done_latency_cycles = 100",
        ldlstmb_fields(0, { wg_cnt => 0, shape => 0, multicast => 0,
                           decompress => 0, qppu_id => 0, group_number => 0, mb_addr => 0 }),
    ], "directed");

    # A MB -> A LS -> A MB. In the middle request the high half of
    # a_ls_desc[31:0] is a live LS stride; 16 is legal while 0xffff is not.
    # Half mode also admits 16 on the unused auxiliary MB addresses.
    {
        my @f = ("req_num = 3", "instr_gap_cycle = 0");
        for my $i (0 .. 2) {
            my $ls = $i == 1;
            my $lane_addr = $ls ? (16 << 16) : 0;
            push @f, umma_fields($i, resolve_dmode('S4x1H', {
                kind => 0, sp => 0, bs => 0, aloc => $ls ? 0 : 1, acc => 0,
                n_size => 4, qppu_id => 0, group_number => 0,
                a_keep => 0, a_reuse => 0, a_trans => 0, b_trans => 0,
                meta_mb_addr => $lane_addr | 64, sfa_mb_addr => $lane_addr | 128,
                sfb_mb_addr => $lane_addr | 192, d_mb_addr => $lane_addr | 256,
            }));
            # Keep LBO nonzero under the existing descriptor constraint.
            # LBO=32 keeps the low five lane bits zero on the MB requests.
            my $a_desc = $ls ? ((32 << 32) | (16 << 16)) : 0;
            push @f, "req${i}_a_ls_desc=$a_desc";
        }
        emit_test("umma_corner_a_mb_ls_mb_lane_switch_test", undef, \@f, "directed");
    }

    # WS sparse ends at N=128, and B reuse requires 1WG WS. Keep a
    # separate sparse N=256 case in non-WS 4x1 to cover that geometry.
    for my $reuse_chain (0, 1) {
        my $count = $reuse_chain ? 5 : 1;
        my @f = ("req_num = $count", "instr_gap_cycle = 0");
        for my $i (0 .. $count - 1) {
            push @f, umma_fields($i, resolve_dmode('S4x1F', {
                kind => 0, wg_cnt => 0, ws => $reuse_chain, sp => 1, bs => 0,
                n_size => $reuse_chain ? 16 : 32, qppu_id => 0, group_number => 0,
                a_type => 0, b_type => 0, d_type => 0, aloc => 0, acc => 0,
                a_keep => 0, a_reuse => 0, b_keep => $reuse_chain, b_reuse => $i ? 1 : 0,
                b_buf_sel => 0, a_trans => 0, b_trans => 0, b_ls_desc => 0,
                max_shift => 0, mask_en => 0, mask_data => 0,
                d_mb_addr => 256, meta_mb_addr => 128, sp_sel => 0,
            }));
        }
        my $tag = $reuse_chain ? 'n128_b_reuse_x4' : 'n256_no_shift';
        emit_test("umma_corner_4x1_sparse_${tag}_test", undef, \@f, "directed");
    }

    # D04: M128 WS uses the first CMASK submask only.
    for my $dt ('tf32', 'f8f6f4') {
        my @f = ("req_num = 3");
        my @n = (8, 16, 32);
        for my $i (0 .. $#n) {
            push @f, umma_fields($i, resolve_dmode('S4x1F', resolve_dtype($dt, {
                ws => 1, sp => 0, bs => 0, n_size => $n[$i], aloc => 0,
                acc => 0, a_trans => 0, b_trans => 0, a_reuse => 0, b_reuse => 0,
                a_type => $dt eq 'tf32' ? 2 : 0, b_type => $dt eq 'tf32' ? 2 : 0,
                d_type => 1, b_keep => 0, mask_en => 1, max_shift => 0, d_mb_addr => 256,
                mask_data => build_cmask_desc(states => [1, 0, 0, 0]),
            })));
        }
        emit_test("umma_corner_ws_m128_single_cmask_${dt}_test", undef, \@f, "directed");
    }

    # S01/S03/S04: isolate the SFB span from A, SFA and D. One producer
    # and one SHIFT per test keeps the boundary probe free of prior pairs.
    my @sfb_edges = (
        ['single', 'S4x1F', 32, 64, 64, 72],
        ['half_n', 'D2x2F', 128, 64, 65, 66],
    );
    for my $dm ('S4x1F', 'D2x2F') {
        my $wg = $dmode_map{$dm}->{wg_cnt};
        my @n = $wg ? (48, 64, 80, 240, 256) : (24, 32, 40, 248, 256);
        for my $n (@n) {
            my $width = int(($n + ($wg ? 63 : 31)) / ($wg ? 64 : 32));
            push @sfb_edges, ['tail', $dm, $n, 96, 95 + $width, 96 + $width];
        }
    }
    for my $edge (@sfb_edges) {
        my ($tag, $dm, $n, $sfb, $overlap, $disjoint) = @$edge;
        my $wg = $dmode_map{$dm}->{wg_cnt};
        for my $probe (['overlap', $overlap], ['disjoint', $disjoint]) {
            my ($relation, $column) = @$probe;
            my $mode = lc($dm);
            emit_test("umma_corner_sfb_${tag}_${mode}_n${n}_${relation}_test", undef, [
                "req_num = 2", "instr_gap_cycle = 0",
                "src_req_stall_resource = $stall_res_val{SFB}",
                "src_req_done_latency_cycles = 20",
                umma_fields(0, resolve_dmode($dm, resolve_dtype('mxf8f6f4', {
                    n_size => $n / 8, aloc => 0, acc => 0, ws => 0, sp => 0, bs => 1,
                    a_type => 0, b_type => 0, a_trans => 0, b_trans => 0,
                    a_reuse => 0, b_reuse => 0, sfa_id => 0, sfb_id => 0,
                    qppu_id => 0, group_number => 0, sfa_mb_addr => 16,
                    sfb_mb_addr => $sfb, d_mb_addr => 256,
                }))),
                mbshift_fields(1, { wg_cnt => $wg, qppu_id => 0, group_number => 0,
                                    mb_addr => $column }),
            ], "directed");
        }
    }

    # U01: mask one 8-column slice at the beginning, middle or end,
    # then mask the entire N=64 range. ACC is explicit on every request.
    for my $acc (0, 1) {
        my @f = ("req_num = 4", "instr_gap_cycle = 0");
        my @windows = ([0, 8], [24, 8], [56, 8], [0, 64]);
        for my $i (0 .. $#windows) {
            my ($start, $width) = @{$windows[$i]};
            # Start within a 256-column unmasked atom, leaving start
            # columns before the masked slice; the next gap exceeds N.
            my $desc = build_cmask_desc(
                offsets => [$start ? 256 - $start : 0, 0, 0, 0],
                states => [$start == 0 ? 1 : 0, 0, 0, 0],
                mask_size => $width, nonmask_size => 256,
            );
            push @f, umma_fields($i, resolve_dmode('S4x1F', {
                kind => 0, ws => 1, sp => 0, bs => 0, n_size => 8,
                aloc => 0, acc => $acc, a_type => 0, b_type => 0, d_type => 0,
                a_trans => 0, b_trans => 0, a_reuse => 0, b_reuse => 0,
                mask_en => 1, mask_data => $desc, max_shift => 0,
                d_mb_addr => 256, qppu_id => 0, group_number => 0,
            }));
        }
        emit_test("umma_corner_cmask_ff_position_acc${acc}_test", undef, \@f, "directed");
    }

    # ---- Coverage-closure corners (holes in the merged mma_debug report) ----

    # cg_umma_mask_raw: ws=0 local lane bitmap, all-zero. mask_en=1 with
    # ws=0 and mask_data=0 selects cp_mask_all_zero.all_zero.
    emit_test("umma_corner_cov_mask_all_zero_test", undef, [
        "req_num = 2",
        umma_fields(0, resolve_dmode('S4x1F', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, mask_en => 1, mask_data => 0 })),
        umma_fields(1, resolve_dmode('S4x1H', { n_size => 4, aloc => 0, acc => 0, sp => 0, bs => 0, mask_en => 1, mask_data => 0 })),
        "src_req_done_latency_cycles = 0",
    ], "directed");

    # cg_umma_b_instr_reuse_chain / cg_b_reuse_hit_chain:
    # S4x1F sub-buffer b1 keep+reuse chain long enough to reach chain_3 and
    # chain_4plus. Same reuse-key fields on every instruction.
    {
        my @f = ("req_num = 9", "instr_gap_cycle = 0", "src_req_done_latency_cycles = 0");
        my %base = (
            kind => 0, b_type => 0, m_size => 4, n_size => 8,
            ws => 1, wg_cnt => 0, sp => 0, bs => 0,
            b_trans => 0, b_ls_desc => 256,
            qppu_id => 0, group_number => 0, b_buf_sel => 1,
        );
        push @f, umma_fields(0, resolve_dmode('S4x1F', { %base, b_keep => 1, b_reuse => 0 }));
        for my $j (1 .. 8) {
            push @f, umma_fields($j, resolve_dmode('S4x1F', { %base, b_keep => 1, b_reuse => 1 }));
        }
        emit_test("umma_corner_cov_b_chain_s4x1f_b1_test", undef, \@f, "directed");
    }

    # cg_umma_a_resource_chain: SFA reuse chain length 4+. MX block-scaling
    # consumer (bs=1) with a_keep/a_reuse and a fixed reuse key.
    {
        my @f = ("req_num = 7", "instr_gap_cycle = 0", "src_req_done_latency_cycles = 0");
        for my $i (0 .. 6) {
            push @f, umma_fields($i, resolve_dmode('S4x1F', resolve_dtype('mxf8f6f4', {
                n_size => 4, aloc => 0, acc => 0, ws => 0, sp => 0, bs => 1,
                a_type => 0, b_type => 0, a_trans => 0, b_trans => 0,
                sfa_id => 0, sfb_id => 0, qppu_id => 0, group_number => 0,
                sfa_mb_addr => 128, sfb_mb_addr => 192, d_mb_addr => 256,
                a_keep => 1, a_reuse => ($i ? 1 : 0),
            })));
        }
        emit_test("umma_corner_cov_a_sfa_chain_long_test", undef, \@f, "directed");
    }

    # cg_tembar_behavior: two async instructions of one type ahead of a 1WG
    # barrier, with the completion held so the pending profile is still live
    # when the barrier releases.
    emit_test("umma_corner_cov_tembar_mbshift_pending_longhold_test", undef, [
        "req_num = 3",
        mbshift_fields(0, { wg_cnt => 0, group_number => 0, qppu_id => 0, mb_addr => 256 }),
        mbshift_fields(1, { wg_cnt => 0, group_number => 0, qppu_id => 0, mb_addr => 264 }),
        tembar_fields(2, { wg_cnt => 0, group_number => 0, qppu_id => 0, local_bwg_id => 0, mbar_addr => 64, wg_mask => 3 }),
        "instr_gap_cycle = 0",
        "src_req_done_latency_cycles = 0",
        "src_req_stall_resource = 0",
        "mbshift_rd_done_latency = 500",
    ], "directed");

    emit_test("umma_corner_cov_tembar_ldlstmb_pending_longhold_test", undef, [
        "req_num = 3",
        ldlstmb_fields(0, { wg_cnt => 0, group_number => 0, qppu_id => 0, mb_addr => 256, shape => 2, multicast => 0, decompress => 0 }),
        ldlstmb_fields(1, { wg_cnt => 0, group_number => 0, qppu_id => 0, mb_addr => 320, shape => 2, multicast => 0, decompress => 0 }),
        tembar_fields(2, { wg_cnt => 0, group_number => 0, qppu_id => 0, local_bwg_id => 0, mbar_addr => 64, wg_mask => 3 }),
        "instr_gap_cycle = 0",
        "src_req_done_latency_cycles = 0",
        "src_req_stall_resource = 0",
        "ldlstmb_rd_done_latency = 500",
    ], "directed");

    # cg_tembar_decode: mid-range wg mask value (mask_mid = 0x00FF).
    emit_test("umma_corner_cov_tembar_wgmask_mid_test", undef, [
        "req_num = 1",
        tembar_fields(0, { wg_cnt => 0, group_number => 0, qppu_id => 0, local_bwg_id => 0, mbar_addr => 64, wg_mask => 0x00FF }),
        "src_req_done_latency_cycles = 0",
    ], "directed");

    # cg_dep_umma_to_umma_instr: producer S1x4F -> consumer D4x1F with acc=1
    # and an overlapping D write range (cross-dmode D RAW).
    emit_test("umma_corner_cov_dep_s1x4f_to_d4x1f_test", undef, [
        "req_num = 2",
        umma_fields(0, resolve_dmode('S1x4F', { n_size => 8, aloc => 0, acc => 0, sp => 0, bs => 0, qppu_id => 0, group_number => 0, d_mb_addr => 256 })),
        umma_fields(1, resolve_dmode('D4x1F', { n_size => 8, aloc => 0, acc => 1, sp => 0, bs => 0, qppu_id => 0, group_number => 0, d_mb_addr => 256 })),
        "instr_gap_cycle = 0",
        "src_req_done_latency_cycles = 0",
    ], "directed");

      # LDLSTMB pending + 2WG sparse MX A-reuse
    {
        # LDLSTMB descriptor: no swizzle
        my $ld_ls_desc = (1 << 16) | (4 << 32);

        # UMMA descriptor: no swizzle, LBO=4, SBO=4
        # Satisfies the snapshot's narrow-type stride constraint.
        my $umma_ls_desc = (4 << 16) | (4 << 32);

        my %mx = (
            kind => 4,
            n_size => 8,
            aloc => 0,
            acc => 0,
            sp => 1,
            sp_sel => 0,
            bs => 1,
            bs_type => 0,

            a_type => 0,
            b_type => 0,
            d_type => 1,

            a_keep => 1,
            b_keep => 0,
            b_reuse => 0,
            a_trans => 0,
            b_trans => 0,

            a_ls_desc => $umma_ls_desc,
            b_ls_desc => ($umma_ls_desc | 128),

            sfa_id => 0,
            sfb_id => 0,
            mask_en => 0,
            mask_data => 0,
            max_shift => 0,

            meta_mb_addr => 128,
            sfa_mb_addr => 192,
            sfb_mb_addr => 256,

            group_number => 0,
            qppu_id => 0,
        );

        emit_test(
            "umma_corner_dep_ldlstmb_2wg_sparse_mx_a_reuse_stall_lat200_test",
            undef,
            [
                "req_num = 3",

                # Req 0: A keeper
                umma_fields(0, resolve_dmode('D4x1F', {
                    %mx,
                    a_reuse => 0,
                    d_mb_addr => 0,
                })),

                # Req 1: LDLSTMB targets the consumer's SFB base
                ldlstmb_fields(1, {
                    wg_cnt => 1,
                    group_number => 0,
                    qppu_id => 0,
                    ls_desc => $ld_ls_desc,
                    mb_addr => 256,
                    shape => 2,
                    multicast => 0,
                    decompress => 0,
                }),

                # Req 2: request A reuse
                umma_fields(2, resolve_dmode('D4x1F', {
                    %mx,
                    a_reuse => 1,
                    d_mb_addr => 64,
                })),

                "instr_gap_cycle = 0",
                "ldlstmb_rd_done_latency = 200",
                "src_req_stall_resource = 6",
                "src_req_done_latency_cycles = 200",
            ],
            "directed"
        );
    }
    # Coverage gap: MBSHIFT -> shape1 -> shape2 -> shape1
    # Generate one case each for 1WG and 2WG.
    for my $wg (0, 1) {
        my $wglabel = $wg ? '2wg' : '1wg';
        my $ls_desc = (1 << 16) | (4 << 32);
        my %context = (wg_cnt => $wg, group_number => 0, qppu_id => 0);
        my %load = (
            %context,
            ls_desc => $ls_desc,
            multicast => 0,
            decompress => 0,
        );

        emit_test(
            "umma_corner_dep_mbshift_ldlstmb_${wglabel}_non4x256_between_test",
            undef,
            [
                "req_num = 4",
                mbshift_fields(0, { %context, mb_addr => 256 }),
                ldlstmb_fields(1, { %load, mb_addr => 256, shape => 1 }),
                ldlstmb_fields(2, { %load, mb_addr => 384, shape => 2 }),
                ldlstmb_fields(3, { %load, mb_addr => 256, shape => 1 }),
                "instr_gap_cycle = 0",
                "src_req_stall_resource = 0",
                "src_req_done_latency_cycles = 0",
            ],
            "directed"
        );
    }
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    my $S = sub { mbshift_fields($_[0], { %ctx, wg_cnt => 0, mb_addr => $_[1] }) };
    for my $pad (0, 1, 2) {
        my @f = ("req_num = " . ($pad + 2), "instr_gap_cycle = 0");
        push @f, $U->(0, 'S4x1F', n_size => 1, d_mb_addr => 256);
        for my $j (1 .. $pad) { push @f, $U->($j, 'S4x1F', d_mb_addr => 64*$j); }
        push @f, $S->($pad+1, 256), "b_rd_done_latency = 200";
        emit_test("umma_corner_hazard_blocking_entry_overlap_exact_pad${pad}_stall_lat200_test", undef, \@f, "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    my $S = sub { mbshift_fields($_[0], { %ctx, wg_cnt => 0, mb_addr => $_[1] }) };
    for my $col (0, 256, 504, 128) {
        emit_test("umma_corner_hazard_type_overlap_address_d_col${col}_stall_lat200_test", undef, [
            "req_num = 2", "instr_gap_cycle = 0", "b_rd_done_latency = 200",
            $U->(0, 'S4x1F', n_size => 1, d_mb_addr => $col), $S->(1, $col)
        ], "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    my $S = sub { mbshift_fields($_[0], { %ctx, wg_cnt => 0, mb_addr => $_[1] }) };
    # Requires the aloc=1 MB constraint fix in SV.
    for my $a (500, 504) {
        my @f = $U->(0, 'S4x1F', aloc => 1, d_mb_addr => 64);
        # Replace the LS helper result with the packed lane-0 MB address.
        my $seen = grep { s/^req0_a_ls_desc=.*/req0_a_ls_desc=$a/ } @f;
        die "missing/duplicate A descriptor" unless $seen == 1;
        emit_test("umma_corner_hazard_type_overlap_address_a_lane0_col${a}_stall_lat200_test", undef, [
            "req_num = 2", "instr_gap_cycle = 0", "mb_a_rd_done_latency = 200",
            @f, $S->(1, 504)
        ], "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    my $S = sub { mbshift_fields($_[0], { %ctx, wg_cnt => 0, mb_addr => $_[1] }) };
    for my $pad (0) {
        my @f = ("req_num = " . ($pad + 2), "instr_gap_cycle = 0");
        push @f, $U->(0, 'S4x1F', n_size => 1, d_mb_addr => 0);
        for my $j (1 .. $pad) { push @f, $U->($j, 'S4x1F', d_mb_addr => 64*$j); }
        push @f, $S->($pad+1, 0), "b_rd_done_latency = 200";
        emit_test("umma_corner_mbshift_type_with_overlap_exact_pad${pad}_stall_lat200_test", undef, \@f, "directed");
    }
}
{
    my %ctx = (group_number => 0, qppu_id => 0);
    my $L = sub { ldlstmb_fields($_[0], { %ctx, wg_cnt => 0, shape => 0,
        multicast => 0, decompress => 0, mb_addr => 384,
        ls_desc => ((4 << 32) | (1 << 16) | ($_[1] << 61)) }) };
    emit_test("umma_corner_ldlstmb_swz_64b_test", undef, [
        "req_num = 1", "instr_gap_cycle = 0",
        $L->(0, 4),
    ], "directed");
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    my $S = sub { mbshift_fields($_[0], { %ctx, wg_cnt => 0, mb_addr => $_[1] }) };
    my $L = sub { ldlstmb_fields($_[0], { %ctx, wg_cnt => 0, shape => 0,
        multicast => 0, decompress => 0, mb_addr => 384 }) };
    my $T = sub { tembar_fields($_[0], { %ctx, wg_cnt => 0, local_bwg_id => 0,
        mbar_addr => 64, wg_mask => $_[1] }) };
    for my $seq (qw(US UUS UUUS UL UUL UUUL USL UUSL UUUSL)) {
        my @f = ("req_num = " . (length($seq)+1), "instr_gap_cycle = 0");
        my ($j, $d) = (0, 0);
        for my $op (split //, $seq) {
            if ($op eq 'U') { push @f, $U->($j, 'S4x1F', d_mb_addr => $d); $d += 64; }
            elsif ($op eq 'S') { push @f, $S->($j, 256); }
            else { push @f, $L->($j); }
            ++$j;
        }
        push @f, $T->($j, 1);
        my %delay = (U => 'b', S => 'mbshift', L => 'ldlstmb');
        push @f, $delay{substr($seq,-1)} . "_rd_done_latency = 200";
        emit_test("umma_corner_tembar_prior_umma_count_${seq}_stall_lat200_test", undef, \@f, "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    for my $sp (0, 1) {
        my @f = ("req_num = 6", "instr_gap_cycle = 0");
        for my $j (0 .. 5) {
            push @f, $U->($j, 'S4x1F', kind => 4, bs => 1, sp => $sp,
                a_keep => 1, a_reuse => ($j ? 1 : 0), d_mb_addr => 32*$j,
                n_size => 4);
        }
        emit_test("umma_corner_a_resource_chain_mx_sp${sp}_chain_test", undef, \@f, "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    for my $sp (0, 1) {
        my @f = ("req_num = 6", "instr_gap_cycle = 0");
        for my $j (0 .. 5) {
            push @f, $U->($j, 'S4x1F', kind => 4, bs => 1, sp => $sp,
                a_keep => 1, a_reuse => ($j ? 1 : 0), d_mb_addr => 32*$j,
                n_size => 2);
        }
        emit_test("umma_corner_sfa_reuse_chain_mx_sp${sp}_chain_test", undef, \@f, "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    for my $n (8, 16, 32) {
        my @f = ("req_num = 64", "instr_gap_cycle = 0");
        for my $j (0 .. 63) {
            my $sh = ($n == 32 ? 1 : 1 + ($j % 3));
            push @f, $U->($j, 'S4x1F', ws => 1, sp => 0, n_size => $n,
                max_shift => $sh, b_buf_sel => (int($j/3) % (32/$n)),
                mask_en => 1, mask_data => cmask_shift_desc(8));
        }
        emit_test("umma_func_shift_addr_traverse_n${n}_test", undef, \@f, "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    emit_test("umma_corner_dep_producer_s1x4f_consumer_d4x1f_stall_lat200_test", undef, [
        "req_num = 2", "instr_gap_cycle = 0",
        $U->(0, 'S1x4F'),
        $U->(1, 'D4x1F', acc => 1),
        "b_rd_done_latency = 200",
    ], "directed");
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    my $L = sub { ldlstmb_fields($_[0], { %ctx, wg_cnt => 0, shape => 0,
        multicast => 0, decompress => 0, mb_addr => 384 }) };
    for my $lead (0, 1) {
        my @f = ("req_num = 24", "instr_gap_cycle = 0");
        for my $j (0 .. 23) {
            if ((($j + $lead) % 2) == 0) {
                push @f, $U->($j, 'S4x1F', a_trans => 1, d_mb_addr => 64*($j%4));
            } else { push @f, $L->($j); }
        }
        emit_test("umma_corner_credit_asymmetry_lead${lead}_test", undef, \@f, "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    my $L = sub { ldlstmb_fields($_[0], { %ctx, wg_cnt => 0, shape => 0,
        multicast => 0, decompress => 0, mb_addr => 384 }) };
    for my $lead (0, 1) {
        my @f = ("req_num = 24", "instr_gap_cycle = 0");
        for my $j (0 .. 23) {
            if ((($j + $lead) % 2) == 0) {
                push @f, $U->($j, 'S4x1F', a_trans => 0, d_mb_addr => 64*($j%4));
            } else { push @f, $L->($j); }
        }
        emit_test("umma_corner_credit_block_arb_lead${lead}_test", undef, \@f, "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    my $S = sub { mbshift_fields($_[0], { %ctx, wg_cnt => 0, mb_addr => $_[1] }) };
    my $L = sub { ldlstmb_fields($_[0], { %ctx, wg_cnt => 0, shape => 0,
        multicast => 0, decompress => 0, mb_addr => 384 }) };
    my $T = sub { tembar_fields($_[0], { %ctx, wg_cnt => 0, local_bwg_id => 0,
        mbar_addr => 64, wg_mask => $_[1] }) };
    for my $seq (qw(S L SL US UL USL)) {
        my @f = ("req_num = " . (length($seq)+1), "instr_gap_cycle = 0");
        my ($j, $d) = (0, 0);
        for my $op (split //, $seq) {
            if ($op eq 'U') { push @f, $U->($j, 'S4x1F', d_mb_addr => $d); $d += 64; }
            elsif ($op eq 'S') { push @f, $S->($j, 256); }
            else { push @f, $L->($j); }
            ++$j;
        }
        push @f, $T->($j, 1);
        my %delay = (U => 'b', S => 'mbshift', L => 'ldlstmb');
        push @f, $delay{substr($seq,-1)} . "_rd_done_latency = 200";
        emit_test("umma_corner_tembar_prior_profile_${seq}_stall_lat200_test", undef, \@f, "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    my $S = sub { mbshift_fields($_[0], { %ctx, wg_cnt => 0, mb_addr => $_[1] }) };
    my $L = sub { ldlstmb_fields($_[0], { %ctx, wg_cnt => 0, shape => 0,
        multicast => 0, decompress => 0, mb_addr => 384 }) };
    my $T = sub { tembar_fields($_[0], { %ctx, wg_cnt => 0, local_bwg_id => 0,
        mbar_addr => 64, wg_mask => $_[1] }) };
    for my $seq (qw(S L SL LS US SU UL LU USL ULS SLU)) {
        my @f = ("req_num = " . (length($seq)+1), "instr_gap_cycle = 0");
        my ($j, $d) = (0, 0);
        for my $op (split //, $seq) {
            if ($op eq 'U') { push @f, $U->($j, 'S4x1F', d_mb_addr => $d); $d += 64; }
            elsif ($op eq 'S') { push @f, $S->($j, 256); }
            else { push @f, $L->($j); }
            ++$j;
        }
        push @f, $T->($j, 1);
        my %delay = (U => 'b', S => 'mbshift', L => 'ldlstmb');
        push @f, $delay{substr($seq,-1)} . "_rd_done_latency = 200";
        emit_test("umma_corner_tembar_last_completed_${seq}_stall_lat200_test", undef, \@f, "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    my $S = sub { mbshift_fields($_[0], { %ctx, wg_cnt => 0, mb_addr => $_[1] }) };
    my $L = sub { ldlstmb_fields($_[0], { %ctx, wg_cnt => 0, shape => 0,
        multicast => 0, decompress => 0, mb_addr => 384 }) };
    my $T = sub { tembar_fields($_[0], { %ctx, wg_cnt => 0, local_bwg_id => 0,
        mbar_addr => 64, wg_mask => $_[1] }) };
    for my $seq (qw(S L LS SU LU LSU)) {
        my @f = ("req_num = " . (length($seq)+1), "instr_gap_cycle = 0");
        my ($j, $d) = (0, 0);
        for my $op (split //, $seq) {
            if ($op eq 'U') { push @f, $U->($j, 'S4x1F', d_mb_addr => $d); $d += 64; }
            elsif ($op eq 'S') { push @f, $S->($j, 256); }
            else { push @f, $L->($j); }
            ++$j;
        }
        push @f, $T->($j, 1);
        my %delay = (U => 'b', S => 'mbshift', L => 'ldlstmb');
        push @f, $delay{substr($seq,-1)} . "_rd_done_latency = 200";
        emit_test("umma_corner_tembar_wgcnt_profile_${seq}_stall_lat200_test", undef, \@f, "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    # Requires the aloc=1 MB constraint fix in SV.
    for my $a (0, 128) {
        my @f = $U->(0, 'S4x1F', aloc => 1, d_mb_addr => 64);
        # Replace the LS helper result with the packed lane-0 MB address.
        my $seen = grep { s/^req0_a_ls_desc=.*/req0_a_ls_desc=$a/ } @f;
        die "missing/duplicate A descriptor" unless $seen == 1;
        emit_test("umma_corner_a_mb_lane0_col${a}_stall_lat200_test", undef, [
            "req_num = 1", "instr_gap_cycle = 0", "mb_a_rd_done_latency = 200",
            @f
        ], "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    # Requires the aloc=1 MB constraint fix in SV.
    for my $a (0, 256, 504) {
        my @f = $U->(0, 'S4x1F', aloc => 1, d_mb_addr => 64);
        # Replace the LS helper result with the packed lane-0 MB address.
        my $seen = grep { s/^req0_a_ls_desc=.*/req0_a_ls_desc=$a/ } @f;
        die "missing/duplicate A descriptor" unless $seen == 1;
        emit_test("umma_corner_a_mb_addr_lane0_col${a}_stall_lat200_test", undef, [
            "req_num = 1", "instr_gap_cycle = 0", "mb_a_rd_done_latency = 200",
            @f
        ], "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    for my $n (8, 16, 32) {
        my @f = ("req_num = 64", "instr_gap_cycle = 0");
        for my $j (0 .. 63) {
            my $sh = ($n == 32 ? 1 : 1 + ($j % 3));
            push @f, $U->($j, 'S4x1F', ws => 1, sp => 0, n_size => $n,
                max_shift => $sh, b_buf_sel => (int($j/3) % (32/$n)),
                mask_en => 1, mask_data => cmask_shift_desc(8));
        }
        emit_test("umma_corner_shift_start_addr_n${n}_test", undef, \@f, "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    emit_test("umma_corner_b_req_unit8_i8_sparse_transpose_test", undef, [
        "req_num = 1", "instr_gap_cycle = 0",
        $U->(0, 'S4x1F', kind => 2, d_type => 2, sp => 1, b_trans => 1),
    ], "directed");
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    emit_test("umma_corner_b_type_trans_unit8_f8_sparse_transpose_test", undef, [
        "req_num = 1", "instr_gap_cycle = 0",
        $U->(0, 'S4x1F', kind => 3, d_type => 1, sp => 1, b_trans => 1),
    ], "directed");
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    emit_test("umma_corner_b_swizzle32b_test", undef, [
        "req_num = 1", "instr_gap_cycle = 0",
        $U->(0, 'S4x1F', b_ls_desc => ((6 << 61) | (4 << 32) | (1 << 16))),
    ], "directed");
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    emit_test("umma_corner_cmask_result_all_one_test", undef, [
        "req_num = 1", "instr_gap_cycle = 0",
        $U->(0, 'S2x2F', mask_en => 1, mask_data => ((1 << 39) | (15 << 32) | (63 << 40))),
    ], "directed");
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    emit_test("umma_corner_a_ls_lbo_bound_test", undef, [
        "req_num = 1", "instr_gap_cycle = 0",
        $U->(0, 'S1x4F', a_ls_desc => ((170 << 16) | (1 << 32))),
    ], "directed");
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    emit_test("umma_corner_a_ls_sbo_bound_test", undef, [
        "req_num = 1", "instr_gap_cycle = 0",
        $U->(0, 'S1x4F', a_ls_desc => ((1 << 16) | (170 << 32))),
    ], "directed");
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    emit_test("umma_corner_a_ls_start_bound_test", undef, [
        "req_num = 1", "instr_gap_cycle = 0",
        $U->(0, 'S1x4F', a_ls_desc => (508 | (1 << 16) | (1 << 32))),
    ], "directed");
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    emit_test("umma_corner_mask_all_zero_ws0_test", undef, [
        "req_num = 1", "instr_gap_cycle = 0",
        $U->(0, 'S4x1F', mask_en => 1, mask_data => 0),
    ], "directed");
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    emit_test("umma_corner_operand_mb_addr_lane16_test", undef, [
        "req_num = 1", "instr_gap_cycle = 0",
        $U->(0, 'S4x1H', sp => 1, d_mb_addr => (16 << 16), meta_mb_addr => ((16 << 16) | 288)),
    ], "directed");
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    for my $dm (qw(D4x1F D4x1H)) {
        my @f = ("req_num = 8", "instr_gap_cycle = 0");
        for my $j (0 .. 7) {
            push @f, $U->($j, $dm, n_size => (8 + 2*$j),
                sp => ($dm eq 'D2x2F' ? 0 : 1));
        }
        emit_test("umma_corner_remote_b_pending_three_groups_${dm}_test", undef, \@f, "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    for my $dm (qw(D4x1F)) {
        my @f = ("req_num = 8", "instr_gap_cycle = 0");
        for my $j (0 .. 7) {
            push @f, $U->($j, $dm, n_size => 32,
                sp => ($dm eq 'D2x2F' ? 0 : ($dm eq 'D4x1H' ? 1 : $j%2)));
        }
        emit_test("umma_corner_remote_uop_id_${dm}_test", undef, \@f, "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    for my $dm (qw(D4x1H D4x1F)) {
        my @f = ("req_num = 8", "instr_gap_cycle = 0");
        for my $j (0 .. 7) {
            push @f, $U->($j, $dm, n_size => (8 + 2*$j),
                sp => ($dm eq 'D2x2F' ? 0 : ($dm eq 'D4x1H' ? 1 : $j%2)));
        }
        emit_test("umma_corner_dmode_pending_groups_${dm}_test", undef, \@f, "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    for my $dm (qw(D2x2F D4x1H D4x1F)) {
        my @f = ("req_num = 8", "instr_gap_cycle = 0");
        for my $j (0 .. 7) {
            push @f, $U->($j, $dm, n_size => 32,
                sp => ($dm eq 'D2x2F' ? 0 : ($dm eq 'D4x1H' ? 1 : $j%2)));
        }
        emit_test("umma_corner_dmode_uop_id_${dm}_test", undef, \@f, "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    for my $n (2, 10, 18, 26) {
        my @f = ("req_num = 6", "instr_gap_cycle = 0");
        for my $j (0 .. 5) {
            push @f, $U->($j, 'D2x2F', kind => 4, bs => 1, n_size => $n,
                sp => 0, d_mb_addr => 16*$j);
        }
        emit_test("umma_corner_sfb_set_columns_d2x2f_tail_n${n}_test", undef, \@f, "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    for my $n (2, 10, 18, 26) {
        my @f = ("req_num = 6", "instr_gap_cycle = 0");
        for my $j (0 .. 5) {
            push @f, $U->($j, 'D4x1F', kind => 4, bs => 1, n_size => $n,
                sp => 0, d_mb_addr => 16*$j);
        }
        emit_test("umma_corner_sfb_set_columns_d4x1f_tail_n${n}_test", undef, \@f, "directed");
    }
}
{
    my $ls = (4 << 32) | (4 << 16);
    my %ctx = (group_number => 0, qppu_id => 0);
    my $U = sub {
        my ($i, $mode, %v) = @_;
        return umma_fields($i, resolve_dmode($mode, {
            %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
            a_type => 0, b_type => 0, d_type => 1, bs => 0,
            a_trans => 0, b_trans => 0, sp_sel => 0,
            a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
            b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
            a_ls_desc => $ls, b_ls_desc => ($ls | 128),
            d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
            sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
        }));
    };
    for my $dm (qw(S1x4F S2x2F S4x1F D2x2F D4x1H D4x1F)) {
        my @f = ("req_num = 12", "instr_gap_cycle = 0");
        for my $j (0 .. 11) {
            my $ws = ($dm =~ /^S/) ? 1 : 0;
            push @f, $U->($j, $dm, ws => $ws, n_size => ($ws ? 8 : 32),
                mask_en => $ws, mask_data => ($ws ? cmask_shift_desc(0) : 0),
                b_keep => $ws, b_reuse => ($ws && $j ? 1 : 0));
        }
        emit_test("umma_corner_dmode_blocker_${dm}_test", undef, \@f, "directed");
    }
}
    # ---- ISA full-range local-mem-desc and B dmode/buffer coverage ----
    {
        my $base_desc = (0x20 << 32) | (0x20 << 16) | 0x20;
        my %ctx = (group_number => 0, qppu_id => 0);
        my $U = sub {
            my ($i, $mode, %v) = @_;
            return umma_fields($i, resolve_dmode($mode, {
                %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
                a_type => 0, b_type => 0, d_type => 1, bs => 0,
                a_trans => 0, b_trans => 0, sp_sel => 0,
                a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
                b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
                a_ls_desc => $base_desc, b_ls_desc => ($base_desc | 128),
                d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
                sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
            }));
        };

        # cg_b_dmode_buf_sel: every dmode x b_buf_sel (0..3).
        my @dmodes = qw(S1x4F S2x2F S4x1H S4x1F D2x2F D4x1H D4x1F);
        my @f = ("req_num = " . (@dmodes * 4), "instr_gap_cycle = 0");
        my $idx = 0;
        for my $dm (@dmodes) {
            for my $bsel (0 .. 3) {
                push @f, $U->($idx++, $dm, b_buf_sel => $bsel);
            }
        }
        emit_test("umma_corner_b_dmode_buf_sel_sweep_test", undef, \@f, "directed");

        # cg_b_dmode_transition: all transitions into S4x1H with b1/b2/b3
        # plus the remaining dmode transition holes.
        my @prev_dmodes = qw(S1x4F S2x2F S4x1F D2x2F D4x1H D4x1F);
        my @seq;
        for my $bsel (1 .. 3) {
            for my $pd (@prev_dmodes) {
                push @seq, [$pd, 0], ['S4x1H', $bsel];
            }
        }
        push @seq, ['S2x2F', 0], ['S1x4F', 2];
        push @seq, ['S2x2F', 0], ['S1x4F', 3];
        push @seq, ['S1x4F', 0], ['S4x1F', 2];
        push @seq, ['S1x4F', 0], ['S2x2F', 3];
        @f = ("req_num = " . scalar(@seq), "instr_gap_cycle = 0");
        $idx = 0;
        for my $it (@seq) {
            push @f, $U->($idx++, $it->[0], b_buf_sel => $it->[1]);
        }
        emit_test("umma_corner_b_dmode_transition_s4x1h_bsel_test", undef, \@f, "directed");

        # cg_umma_field_decode: A/B local-mem-desc start/LBO/SBO min, mid, max.
        # Each descriptor targets exactly one field extreme so no value can
        # hide another; reserved bits stay zero and swizzle is legal 0.
        my @boundary_vals = ([0x0000, 'min'], [0x1234, 'mid'], [0x3fff, 'max']);
        for my $side (qw(a b)) {
            my $mode = $side eq 'a' ? 'S1x4F' : 'S4x1F';
            my $desc_key = $side eq 'a' ? 'a_ls_desc' : 'b_ls_desc';
            for my $field (qw(start lbo sbo)) {
                my @bf = ("req_num = 3", "instr_gap_cycle = 0");
                my $j = 0;
                for my $bv (@boundary_vals) {
                    my %d = (start => 0x20, lbo => 0x20, sbo => 0x20);
                    $d{$field} = $bv->[0];
                    my $desc = ($d{sbo} << 32) | ($d{lbo} << 16) | $d{start};
                    push @bf, $U->($j++, $mode, $desc_key => $desc);
                }
                emit_test("umma_corner_${side}_ls_${field}_min_mid_max_test",
                    undef, \@bf, "directed");
            }
        }

        # A-LS 32B swizzle (encoding 6) with K-major LBO != 1.
        my $a_swz32 = (6 << 61) | (0x20 << 32) | (0x20 << 16) | 0x20;
        emit_test("umma_corner_a_ls_swizzle32b_test", undef, [
            "req_num = 1", "instr_gap_cycle = 0",
            $U->(0, 'S1x4F', a_ls_desc => $a_swz32, a_trans => 0),
        ], "directed");

        # cg_umma_mask_raw all-one: WS=0 S4x1F with a 128-bit all-ones mask.
        emit_test("umma_corner_mask_all_one_ws0_s4x1f_test", undef, [
            "req_num = 1", "instr_gap_cycle = 0",
            $U->(0, 'S4x1F', ws => 0, mask_en => 1,
                mask_data => '0xffffffffffffffffffffffffffffffff'),
        ], "directed");
    }
    {
        my $ls = (4 << 32) | (4 << 16);
        my %ctx = (group_number => 0, qppu_id => 0);
        my $U = sub {
            my ($i, $mode, %v) = @_;
            return umma_fields($i, resolve_dmode($mode, {
                %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
                a_type => 0, b_type => 0, d_type => 1, bs => 0,
                a_trans => 0, b_trans => 0, sp_sel => 0,
                a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
                b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
                a_ls_desc => $ls, b_ls_desc => ($ls | 128),
                d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
                sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
            }));
        };

        # Pages 47-49: remote-B pending at high uop ids. N=256 (n_size=32)
        # with D4x1H/D4x1F and sp=1 reaches the high remote uop ids; the
        # RemoteB stall resource plus a long done latency keeps the uops
        # gated on peer B data.
        for my $dm (qw(D4x1H D4x1F)) {
            for my $lat (120, 160, 200) {
                emit_test(
                    "umma_corner_remote_b_sparse_highid_" . lc($dm)
                        . "_stall_lat${lat}_test",
                    undef,
                    [
                        "req_num = 1",
                        $U->(0, $dm, n_size => 32, sp => 1),
                        "instr_gap_cycle = 0",
                        "src_req_stall_resource = 7",
                        "src_req_done_latency_cycles = $lat",
                    ],
                    "directed"
                );
            }
        }

        # Page 53: cmask_not_ready for all seven d-modes. Twelve back-to-back
        # instructions with mask_en=1 and zero source-read latency keep the
        # cmask path as the remaining blocker. S4x1H requires ws=0/sp=1 so it
        # is not decoded as S2x2F; the other modes use their legal ws/sp.
        for my $dm (qw(S1x4F S2x2F S4x1H S4x1F D2x2F D4x1H D4x1F)) {
            my $ws = ($dm eq 'S1x4F' || $dm eq 'S2x2F') ? 1 : 0;
            my $sp = ($dm eq 'S4x1H' || $dm eq 'D4x1H') ? 1 : 0;
            my $ns = $dm eq 'S4x1H' ? 1
                   : ($dm eq 'S1x4F' || $dm eq 'S2x2F') ? 8 : 2;
            my $mask_data = $ws ? cmask_shift_desc(0) : 0;
            my @f = (
                "req_num = 12",
                "instr_gap_cycle = 0",
                "mb_a_rd_done_latency = 0",
                "meta_rd_done_latency = 0",
                "sfa_rd_done_latency = 0",
                "sfb_rd_done_latency = 0",
                "b_rd_done_latency = 0",
            );
            for my $j (0 .. 11) {
                push @f, $U->($j, $dm,
                    n_size => $ns, ws => $ws, sp => $sp,
                    aloc => 1, a_ls_desc => 256,
                    mask_en => 1, mask_data => $mask_data);
            }
            emit_test("umma_corner_uop_cmask_wait_" . lc($dm) . "_test",
                undef, \@f, "directed");
        }

        # Page 53: exercise the cmask handoff when each instruction is
        # isolated by an inter-instruction gap. The gap lets the uop-split
        # stream return to stream 0 while the cmask round-robin handoff
        # alternates, exposing the cmask_not_ready window.
        for my $gap (20, 60, 200) {
            my @f = (
                "req_num = 4",
                "instr_gap_cycle = $gap",
                "mb_a_rd_done_latency = 0",
                "meta_rd_done_latency = 0",
                "sfa_rd_done_latency = 0",
                "sfb_rd_done_latency = 0",
                "b_rd_done_latency = 0",
            );
            for my $j (0 .. 3) {
                push @f, $U->($j, 'S1x4F',
                    n_size => 8, ws => 1, sp => 0,
                    aloc => 1, a_ls_desc => 256,
                    mask_en => 1, mask_data => cmask_shift_desc(0));
            }
            emit_test("umma_corner_uop_cmask_wait_gapped_s1x4f_gap${gap}_test",
                undef, \@f, "directed");
        }

        # Page 53: combine mask_en=1 with a guaranteed B keep/reuse chain so
        # the local B acknowledgement is already ready when the cmask handoff
        # is sampled.
        {
            my @f = ("req_num = 20", "instr_gap_cycle = 0",
                     "src_req_done_latency_cycles = 0");
            my $i = 0;
            for my $buf (0..3) {
                my %base = (
                    kind => 0, b_type => 0, m_size => 1, n_size => 8,
                    ws => 1, wg_cnt => 0, sp => 0, bs => 0,
                    b_trans => 0, b_ls_desc => 256,
                    qppu_id => 0, group_number => 0,
                    b_buf_sel => $buf,
                );
                push @f, umma_fields($i++, resolve_dmode('S1x4F',
                    { %base, b_keep => 1, b_reuse => 0,
                      mask_en => 1, mask_data => cmask_shift_desc(0) }));
                for my $j (1..4) {
                    push @f, umma_fields($i++, resolve_dmode('S1x4F',
                        { %base, b_keep => 1, b_reuse => 1,
                          mask_en => 1, mask_data => cmask_shift_desc(0) }));
                }
            }
            emit_test("umma_corner_uop_cmask_wait_breuse_s1x4f_test",
                undef, \@f, "directed");
        }

        # Page 53: cmask_not_ready with an isolated instruction stream. The
        # inter-instruction gap gives the B keep/reuse path its d0_valid_rise_edge
        # so the B read is ready immediately, while the cmask generator still
        # needs its fixed pipeline. A/MB read latency is zero for the same reason.
        {
            my @f = (
                "req_num = 20",
                "instr_gap_cycle = 2",
                "mb_a_rd_done_latency = 0",
                "meta_rd_done_latency = 0",
                "sfa_rd_done_latency = 0",
                "sfb_rd_done_latency = 0",
                "b_rd_done_latency = 0",
                "src_req_done_latency_cycles = 0",
            );
            my $i = 0;
            for my $buf (0..3) {
                my %base = (
                    kind => 0, b_type => 0, m_size => 1, n_size => 8,
                    ws => 1, wg_cnt => 0, sp => 0, bs => 0,
                    b_trans => 0, b_ls_desc => 256,
                    qppu_id => 0, group_number => 0,
                    b_buf_sel => $buf, aloc => 1, a_ls_desc => 256,
                    mask_en => 1, mask_data => cmask_shift_desc(0),
                );
                push @f, umma_fields($i++, resolve_dmode('S1x4F',
                    { %base, b_keep => 1, b_reuse => 0 }));
                for my $j (1..4) {
                    push @f, umma_fields($i++, resolve_dmode('S1x4F',
                        { %base, b_keep => 1, b_reuse => 1 }));
                }
            }
            emit_test("umma_corner_uop_cmask_wait_breuse_gap2_s1x4f_test",
                undef, \@f, "directed");
        }

        {
            my @f = (
                "req_num = 12",
                "instr_gap_cycle = 0",
                "mb_a_rd_done_latency = 0",
                "meta_rd_done_latency = 0",
                "sfa_rd_done_latency = 0",
                "sfb_rd_done_latency = 0",
                "b_rd_done_latency = 0",
            );
            for my $j (0 .. 11) {
                push @f, $U->($j, 'S1x4F',
                    n_size => 8, ws => 1, sp => 0,
                    aloc => 1, a_ls_desc => 256,
                    mask_en => 1, mask_data => cmask_shift_desc(0),
                    group_number => $j, qppu_id => $j % 4);
            }
            emit_test("umma_corner_uop_cmask_wait_multigroup_test",
                undef, \@f, "directed");
        }

        # Page 53: remote_b_not_ready. Delay the peer's remote-B data-taken
        # response so the remote uop reaches the issue gate before its peer
        # data is available.
        for my $profile (
            ['D2x2F', 3, 32, 0, 500],
            ['D4x1H', 2, 32, 1, 400],
            ['D4x1F', 2, 32, 1, 400],
        ) {
            my ($dm, $count, $ns, $sp, $delay) = @$profile;
            my @f = (
                "req_num = $count",
                "instr_gap_cycle = 0",
                "ppu2peer_remote_b_taken_delay = $delay",
            );
            for my $j (0 .. $count - 1) {
                push @f, $U->($j, $dm, n_size => $ns, sp => $sp);
            }
            emit_test("umma_corner_uop_remote_b_blocker_" . lc($dm) . "_test",
                undef, \@f, "directed");
        }
    }

    {
        my $ls = (4 << 32) | (4 << 16);
        my %ctx = (group_number => 0, qppu_id => 0);
        my $U = sub {
            my ($i, $mode, %v) = @_;
            return umma_fields($i, resolve_dmode($mode, {
                %ctx, kind => 0, n_size => 8, aloc => 0, acc => 0,
                a_type => 0, b_type => 0, d_type => 1, bs => 0,
                a_trans => 0, b_trans => 0, sp_sel => 0,
                a_keep => 0, a_reuse => 0, b_keep => 0, b_reuse => 0,
                b_buf_sel => 0, mask_en => 0, mask_data => 0, max_shift => 0,
                a_ls_desc => $ls, b_ls_desc => ($ls | 128),
                d_mb_addr => 0, meta_mb_addr => 288, sfa_mb_addr => 320,
                sfb_mb_addr => 352, sfa_id => 0, sfb_id => 0, %v
            }));
        };

        # TEMBAR mbar_addr: cover min/mid/max of the 18-bit payload.
        emit_test("umma_corner_tembar_mbar_addr_min_mid_max_test", undef, [
            "req_num = 3",
            "instr_gap_cycle = 0",
            tembar_fields(0, { %ctx, wg_cnt => 0, local_bwg_id => 0,
                               mbar_addr => 0x0000, wg_mask => 3 }),
            tembar_fields(1, { %ctx, wg_cnt => 0, local_bwg_id => 1,
                               mbar_addr => 0x12345, wg_mask => 3 }),
            tembar_fields(2, { %ctx, wg_cnt => 0, local_bwg_id => 2,
                               mbar_addr => 0x3FFFF, wg_mask => 3 }),
        ], "directed");

        # cg_umma_a_read cross: every (swizzle, start, LBO, SBO) bucket.
        {
            my @f = ("req_num = 135", "instr_gap_cycle = 0");
            my $i = 0;
            for my $sw (0, 1, 2, 4, 6) {
                for my $start (0x0000, 0x1234, 0x3FFF) {
                    for my $lbo (0x0000, 0x1234, 0x3FFF) {
                        for my $sbo (0x0000, 0x1234, 0x3FFF) {
                            my $desc = ($sw << 61) | ($sbo << 32)
                                     | ($lbo << 16) | $start;
                            push @f, $U->($i++, 'S1x4F', a_ls_desc => $desc);
                        }
                    }
                }
            }
            emit_test("umma_corner_a_ls_start_swz_lbo_sbo_all_test",
                undef, \@f, "directed");
        }

        # cg_dep_umma_to_mbshift: force a stalled producer (src_req_stall_resource=2)
        # so the MBSHIFT reaches the dependency check while the producer's D
        # write is still live. Sweep overlap class x address class, plus entry 1.
        for my $col (0, 128, 256, 504) {
            my $partial_col = $col == 0 ? 4
                            : $col == 128 ? 124
                            : $col == 256 ? 260 : 500;
            my $contained_col = $col == 0 ? 0
                              : $col == 128 ? 120
                              : $col == 256 ? 248 : 496;
            my @common = (
                "req_num = 2",
                "instr_gap_cycle = 0",
                "src_req_stall_resource = 2",
                "src_req_done_latency_cycles = 20",
            );
            emit_test("umma_corner_dep_umma_to_mbshift_exact_col${col}_stall_b_test",
                undef, [
                    @common,
                    $U->(0, 'S4x1F', n_size => 1, d_mb_addr => $col),
                    mbshift_fields(1, { %ctx, wg_cnt => 0, mb_addr => $col }),
                ], "directed");
            emit_test("umma_corner_dep_umma_to_mbshift_partial_col${col}_stall_b_test",
                undef, [
                    @common,
                    $U->(0, 'S4x1F', n_size => 1, d_mb_addr => $partial_col),
                    mbshift_fields(1, { %ctx, wg_cnt => 0, mb_addr => $col }),
                ], "directed");
            emit_test("umma_corner_dep_umma_to_mbshift_contained_col${col}_stall_b_test",
                undef, [
                    @common,
                    $U->(0, 'S4x1F', n_size => 2, d_mb_addr => $contained_col),
                    mbshift_fields(1, { %ctx, wg_cnt => 0, mb_addr => $col }),
                ], "directed");
        }
        emit_test("umma_corner_dep_umma_to_mbshift_entry1_exact_col256_stall_b_test",
            undef, [
                "req_num = 3",
                "instr_gap_cycle = 0",
                "src_req_stall_resource = 2",
                "src_req_done_latency_cycles = 20",
                $U->(0, 'S4x1F', n_size => 1, d_mb_addr => 256),
                $U->(1, 'S4x1F', n_size => 8, d_mb_addr => 64),
                mbshift_fields(2, { %ctx, wg_cnt => 0, mb_addr => 256 }),
            ], "directed");

        # cg_dep_umma_to_umma_instr: remaining cross-dmode pairs.
        for my $pair (
            ['D4x1F', 'S1x4F', 'd4x1f_to_s1x4f'],
            ['S1x4F', 'D2x2F', 's1x4f_to_d2x2f'],
            ['S1x4F', 'S2x2F', 's1x4f_to_s2x2f'],
        ) {
            my ($prod, $cons, $tag) = @$pair;
            emit_test("umma_corner_cov_dep_${tag}_test", undef, [
                "req_num = 2",
                "instr_gap_cycle = 0",
                $U->(0, $prod, n_size => 8, aloc => 0, acc => 0, d_mb_addr => 256),
                $U->(1, $cons, n_size => 8, aloc => 0, acc => 1, d_mb_addr => 256),
            ], "directed");
        }

        # cg_b_clear_conditions_by_seen_buf: rise-edge-gapped variant so every
        # instruction sees d0_valid_rise_edge and the seen-buffer state is
        # captured for b0 as well as b1..b3.
        {
            my @f = ("req_num = 20",
                     "instr_gap_cycle = 2",
                     "src_req_done_latency_cycles = 0");
            my $i = 0;
            for my $buf (0..3) {
                push @f, $b_req->($i++, $buf, 1, 0);
                push @f, $b_req->($i++, $buf, 1, 1);
                push @f, $b_req->($i++, $buf, 0, 0, { m_size => 4 });
                push @f, $b_req->($i++, $buf, 0, 0, { n_size => 16 });
                push @f, $b_req->($i++, $buf, 0, 0, { sp => 1 });
            }
            emit_test("umma_corner_b_reuse_clear_reason_gap_test",
                undef, \@f, "directed");
        }

        # cg_umma_b_instr_reuse_chain: same chains with a real d0->d1 bubble.
        for my $dmode_w (['S1x4F', 1], ['S2x2F', 2], ['S4x1F', 4]) {
            my ($dm, $ms) = @$dmode_w;
            my $tag = lc($dm);
            my @f = ("req_num = 20",
                     "instr_gap_cycle = 2",
                     "src_req_done_latency_cycles = 0");
            my $i = 0;
            for my $buf (0..3) {
                my %base = (
                    kind => 0, b_type => 0, m_size => $ms, n_size => 8,
                    ws => 1, wg_cnt => 0, sp => 0, bs => 0,
                    b_trans => 0, b_ls_desc => 256,
                    qppu_id => 0, group_number => 0,
                    b_buf_sel => $buf,
                );
                push @f, umma_fields($i++, resolve_dmode($dm,
                    { %base, b_keep => 1, b_reuse => 0 }));
                for my $j (1..4) {
                    push @f, umma_fields($i++, resolve_dmode($dm,
                        { %base, b_keep => 1, b_reuse => 1 }));
                }
            }
            emit_test("umma_corner_b_reuse_chain_dmode_${tag}_gap_test",
                undef, \@f, "directed");
        }

        # cg_umma_uop_arbitration: remote_first with only a 2WG (remote) uop
        # present. Local FIFOs stay empty, remote FIFOs hold the D-mode uops.
        {
            my @f = (
                "req_num = 8",
                "instr_gap_cycle = 0",
                "umma_arbiter_mode = 1",
            );
            for my $j (0 .. 7) {
                push @f, $U->($j, 'D2x2F', n_size => 32, d_mb_addr => 0);
            }
            emit_test("umma_corner_uop_arb_remote_first_remote_only_test",
                undef, \@f, "directed");
        }

        # cg_dep_mbshift_to_ldlstmb: MBSHIFT -> LDLSTMB(shape1) x3 in the same
        # WG domain. The middle L4 makes the multiple_pair_batch pattern; the
        # shape1 loads are the 4x256b pair batch, not the 256/384 interleave.
        for my $wg (0, 1) {
            my $wglabel = $wg ? '2wg' : '1wg';
            my $ls_desc = (1 << 16) | (4 << 32);
            my %context = (wg_cnt => $wg, group_number => 0, qppu_id => 0);
            my %load = (
                %context,
                ls_desc => $ls_desc,
                multicast => 0,
                decompress => 0,
            );
            emit_test(
                "umma_corner_dep_mbshift_ldlstmb_${wglabel}_multiple_pair_batch_test",
                undef,
                [
                    "req_num = 4",
                    mbshift_fields(0, { %context, mb_addr => 256 }),
                    ldlstmb_fields(1, { %load, mb_addr => 256, shape => 1 }),
                    ldlstmb_fields(2, { %load, mb_addr => 320, shape => 1 }),
                    ldlstmb_fields(3, { %load, mb_addr => 384, shape => 1 }),
                    "instr_gap_cycle = 0",
                    "src_req_stall_resource = 0",
                    "src_req_done_latency_cycles = 0",
                ],
                "directed"
            );
        }
    }
    # ---- End handwritten corner tests -------------------------------
}

# ============================================================
# Main
# ============================================================

gen_header_and_base();
gen_smoke();
gen_sanity();
gen_directed();
gen_performance();
gen_random();
gen_groups();

print "\n// end of umma_ctrl.tdef\n";
