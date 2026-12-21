// ============================================================
// ISA-correct UMMA matrix-shape constraints
// Assumptions:
//   wg_cnt: 0=1WG, 1=2WG
//   m_size: M/32 (normalized transaction field)
//   n_size: N/8
// ============================================================

// ---- Valid kind and WS selection ----
constraint c_umma_kind_ws {
  (wg_cnt == 0) ->
    cb2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3, 3'h4, 3'h5};

  (wg_cnt == 1) ->
    dppu2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3, 3'h4, 3'h5};

  // WS is a 1WG-only mode.
  (wg_cnt == 0) -> cb2ppumma.ws inside {1'b0, 1'b1};
  (wg_cnt == 1) -> dppu2ppumma.ws == 1'b0;

  // MX kinds do not support WS, even for 1WG.
  (wg_cnt == 0 && cb2ppumma.kind inside {3'h4, 3'h5}) ->
    cb2ppumma.ws == 1'b0;
}

// ---- Kind-dependent a_type / b_type / d_type legality ----
// Raw interface encodings from the latest G_UMMA constraint table:
//   kind 0 / f16:      A/B={0:fp16,1:bf16}; D={0:fp16,1:fp32}
//   kind 1 / tf32:     A/B={2:tf32};          D={1:fp32}
//   kind 2 / i8:       A/B={0:U8,1:S8};       D={2:S32}
//   kind 3 / f8f6f4:   A/B={0:E4M3,1:E5M2,3:E2M3,4:E3M2,5:E2M1}; D={1:fp32}
//   kind 4 / mxf8f6f4: A/B={0:E4M3,1:E5M2,3:E2M3,4:E3M2,5:E2M1}; D={1:fp32}
//   kind 5 / mxf4:     A/B={1:E2M1};          D={1:fp32}
constraint c_umma_kind_type {
  // 1WG / cb2ppumma
  (wg_cnt == 0 && cb2ppumma.kind == 3'h0) -> {
    cb2ppumma.a_type inside {3'd0, 3'd1};
    cb2ppumma.b_type inside {3'd0, 3'd1};
    cb2ppumma.d_type inside {2'd0, 2'd1};
  }
  (wg_cnt == 0 && cb2ppumma.kind == 3'h1) -> {
    cb2ppumma.a_type == 3'd2;
    cb2ppumma.b_type == 3'd2;
    cb2ppumma.d_type == 2'd1;
  }
  (wg_cnt == 0 && cb2ppumma.kind == 3'h2) -> {
    cb2ppumma.a_type inside {3'd0, 3'd1};
    cb2ppumma.b_type inside {3'd0, 3'd1};
    cb2ppumma.d_type == 2'd2;
  }
  (wg_cnt == 0 && cb2ppumma.kind inside {3'h3, 3'h4}) -> {
    cb2ppumma.a_type inside {3'd0, 3'd1, 3'd3, 3'd4, 3'd5};
    cb2ppumma.b_type inside {3'd0, 3'd1, 3'd3, 3'd4, 3'd5};
    cb2ppumma.d_type == 2'd1;
  }
  (wg_cnt == 0 && cb2ppumma.kind == 3'h5) -> {
    cb2ppumma.a_type == 3'd1;
    cb2ppumma.b_type == 3'd1;
    cb2ppumma.d_type == 2'd1;
  }

  // 2WG / dppu2ppumma
  (wg_cnt == 1 && dppu2ppumma.kind == 3'h0) -> {
    dppu2ppumma.a_type inside {3'd0, 3'd1};
    dppu2ppumma.b_type inside {3'd0, 3'd1};
    dppu2ppumma.d_type inside {2'd0, 2'd1};
  }
  (wg_cnt == 1 && dppu2ppumma.kind == 3'h1) -> {
    dppu2ppumma.a_type == 3'd2;
    dppu2ppumma.b_type == 3'd2;
    dppu2ppumma.d_type == 2'd1;
  }
  (wg_cnt == 1 && dppu2ppumma.kind == 3'h2) -> {
    dppu2ppumma.a_type inside {3'd0, 3'd1};
    dppu2ppumma.b_type inside {3'd0, 3'd1};
    dppu2ppumma.d_type == 2'd2;
  }
  (wg_cnt == 1 && dppu2ppumma.kind inside {3'h3, 3'h4}) -> {
    dppu2ppumma.a_type inside {3'd0, 3'd1, 3'd3, 3'd4, 3'd5};
    dppu2ppumma.b_type inside {3'd0, 3'd1, 3'd3, 3'd4, 3'd5};
    dppu2ppumma.d_type == 2'd1;
  }
  (wg_cnt == 1 && dppu2ppumma.kind == 3'h5) -> {
    dppu2ppumma.a_type == 3'd1;
    dppu2ppumma.b_type == 3'd1;
    dppu2ppumma.d_type == 2'd1;
  }
}

// ---- f16 / tf32 / f8f6f4 ----
constraint c_umma_common_float_shape {
  // 1WG, activation stationary, dense or sparse.
  (wg_cnt == 0 &&
   cb2ppumma.kind inside {3'h0, 3'h1, 3'h3} &&
   cb2ppumma.ws == 1'b0) -> {
    // M=32 is only legal in WS mode.
    cb2ppumma.m_size inside {2, 4};
    cb2ppumma.n_size inside {[1:32]};
  }

  // 1WG, weight stationary, dense.
  (wg_cnt == 0 &&
   cb2ppumma.kind inside {3'h0, 3'h1, 3'h3} &&
   cb2ppumma.ws == 1'b1 &&
   cb2ppumma.sp == 1'b0) -> {
    cb2ppumma.m_size inside {1, 2, 4};
    cb2ppumma.n_size inside {8, 16, 32};
  }

  // 1WG, weight stationary, sparse: N=256 is not supported.
  (wg_cnt == 0 &&
   cb2ppumma.kind inside {3'h0, 3'h1, 3'h3} &&
   cb2ppumma.ws == 1'b1 &&
   cb2ppumma.sp == 1'b1) -> {
    cb2ppumma.m_size inside {1, 2, 4};
    cb2ppumma.n_size inside {8, 16};
  }

  // 2WG, activation stationary, dense or sparse.
  (wg_cnt == 1 &&
   dppu2ppumma.kind inside {3'h0, 3'h1, 3'h3}) -> {
    dppu2ppumma.ws == 1'b0;
    dppu2ppumma.m_size inside {4, 8};
    dppu2ppumma.n_size inside {[2:32]};
    (dppu2ppumma.n_size % 2) == 0;
  }
}

// ---- i8 ----
constraint c_umma_i8_shape {
  // 1WG, activation stationary.
  // N={8,16,24,32,48,64,...,256}; step 16 when N>32.
  (wg_cnt == 0 &&
   cb2ppumma.kind == 3'h2 &&
   cb2ppumma.ws == 1'b0) -> {
    cb2ppumma.m_size inside {2, 4};
    ((cb2ppumma.n_size inside {1, 2, 3, 4}) ||
     ((cb2ppumma.n_size inside {[6:32]}) &&
      ((cb2ppumma.n_size % 2) == 0)));
  }

  // 1WG, weight stationary, dense.
  (wg_cnt == 0 &&
   cb2ppumma.kind == 3'h2 &&
   cb2ppumma.ws == 1'b1 &&
   cb2ppumma.sp == 1'b0) -> {
    cb2ppumma.m_size inside {1, 2, 4};
    cb2ppumma.n_size inside {8, 16, 32};
  }

  // 1WG, weight stationary, sparse.
  (wg_cnt == 0 &&
   cb2ppumma.kind == 3'h2 &&
   cb2ppumma.ws == 1'b1 &&
   cb2ppumma.sp == 1'b1) -> {
    cb2ppumma.m_size inside {1, 2, 4};
    cb2ppumma.n_size inside {8, 16};
  }

  // 2WG: N=32..256, step 32.
  (wg_cnt == 1 && dppu2ppumma.kind == 3'h2) -> {
    dppu2ppumma.ws == 1'b0;
    dppu2ppumma.m_size inside {4, 8};
    dppu2ppumma.n_size inside {[4:32]};
    (dppu2ppumma.n_size % 4) == 0;
  }
}

// ---- mxf8f6f4 / mxf4 ----
constraint c_umma_mx_shape {
  // 1WG: M=128 only.
  (wg_cnt == 0 &&
   cb2ppumma.kind inside {3'h4, 3'h5}) -> {
    cb2ppumma.ws == 1'b0;
    cb2ppumma.m_size == 1;
    cb2ppumma.n_size inside {[1:32]};
  }

  // 2WG dense: M=128 or M=256.
  (wg_cnt == 1 &&
   dppu2ppumma.kind inside {3'h4, 3'h5} &&
   dppu2ppumma.sp == 1'b0) -> {
    dppu2ppumma.ws == 1'b0;
    dppu2ppumma.m_size inside {1, 2};
    dppu2ppumma.n_size inside {[2:32]};
    (dppu2ppumma.n_size % 2) == 0;
  }

  // 2WG sparse: only M=256 is supported.
  (wg_cnt == 1 &&
   dppu2ppumma.kind inside {3'h4, 3'h5} &&
   dppu2ppumma.sp == 1'b1) -> {
    dppu2ppumma.ws == 1'b0;
    dppu2ppumma.m_size == 2;
    dppu2ppumma.n_size inside {[2:32]};
    (dppu2ppumma.n_size % 2) == 0;
  }
}

// ---- Transpose restrictions that modify shape legality ----
constraint c_umma_transpose_shape {
  // i8 transposeB, 1WG: N=16..256, step 16.
  (wg_cnt == 0 &&
   cb2ppumma.kind == 3'h2 &&
   cb2ppumma.b_trans == 1'b1) -> {
    cb2ppumma.n_size inside {[2:32]};
    (cb2ppumma.n_size % 2) == 0;
  }

  // i8 transposeB, 2WG: N=32..256, step 32.
  (wg_cnt == 1 &&
   dppu2ppumma.kind == 3'h2 &&
   dppu2ppumma.b_trans == 1'b1) -> {
    dppu2ppumma.n_size inside {[4:32]};
    (dppu2ppumma.n_size % 4) == 0;
  }

  // mxf4 does not support transpose.
  (wg_cnt == 0 && cb2ppumma.kind == 3'h5) -> {
    cb2ppumma.a_trans == 1'b0;
    cb2ppumma.b_trans == 1'b0;
  }

  (wg_cnt == 1 && dppu2ppumma.kind == 3'h5) -> {
    dppu2ppumma.a_trans == 1'b0;
    dppu2ppumma.b_trans == 1'b0;
  }
}

// ---- Block scaling compatibility ----
constraint c_umma_block_scale_kind {
  // Non-MX kinds do not use block scaling.
  (wg_cnt == 0 && cb2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3}) ->
    cb2ppumma.bs == 0;
  (wg_cnt == 1 && dppu2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3}) ->
    dppu2ppumma.bs == 0;

  // mxf8f6f4 supports 1xbs only.
  (wg_cnt == 0 && cb2ppumma.kind == 3'h4) -> cb2ppumma.bs == 1;
  (wg_cnt == 1 && dppu2ppumma.kind == 3'h4) -> dppu2ppumma.bs == 1;

  // mxf4 supports 2xbs or 4xbs.
  (wg_cnt == 0 && cb2ppumma.kind == 3'h5) ->
    cb2ppumma.bs inside {2, 3};
  (wg_cnt == 1 && dppu2ppumma.kind == 3'h5) ->
    dppu2ppumma.bs inside {2, 3};
}

// ---- D-mode MB lane alignment ----
constraint c_umma_dmode_mb_lane {
  // A laneID of 16 is legal only in the half-utilization d-modes:
  // S-4x1-H (1WG, M=64, ws=0) and D-4x1-H (2WG, M=128, ws=0, sp=1).
  // MX kinds (4/5) never reach a half d-mode (their M is m_size*128).
  (wg_cnt == 0 &&
   cb2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3} &&
   cb2ppumma.ws == 1'b0 &&
   cb2ppumma.m_size == 2) ->
    cb2ppumma.d_mb_addr[31:16] inside {16'd0, 16'd16};

  // Every full-utilization 1WG d-mode requires laneID=0.
  (wg_cnt == 0 &&
   !(cb2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3} &&
     cb2ppumma.ws == 1'b0 &&
     cb2ppumma.m_size == 2)) ->
    cb2ppumma.d_mb_addr[31:16] == 16'd0;

  // D-4x1-H: 2WG, M=128, ws=0, sp=1; laneID can be 0 or 16. Dense M=128
  // (D-2x2-F, sp=0) and M=256 (D-4x1-F) are full and require laneID=0.
  (wg_cnt == 1 &&
   dppu2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3} &&
   dppu2ppumma.m_size == 4 &&
   dppu2ppumma.ws == 1'b0 &&
   dppu2ppumma.sp == 1'b1) ->
    dppu2ppumma.d_mb_addr[31:16] inside {16'd0, 16'd16};

  // Every full-utilization 2WG d-mode requires laneID=0.
  (wg_cnt == 1 &&
   !(dppu2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3} &&
     dppu2ppumma.m_size == 4 &&
     dppu2ppumma.ws == 1'b0 &&
     dppu2ppumma.sp == 1'b1)) ->
    dppu2ppumma.d_mb_addr[31:16] == 16'd0;

  
// All active MB resources use the same laneID as matrix D.
  // Matrix D occupies N 32-bit MB columns.
  (wg_cnt == 0) ->
    cb2ppumma.d_mb_addr[15:0] + cb2ppumma.n_size * 8 <= 512;
  (wg_cnt == 1) ->
    dppu2ppumma.d_mb_addr[15:0] + dppu2ppumma.n_size * 8 <= 512;

  // Sparse metadata is active only when sp=1.
  (wg_cnt == 0 && cb2ppumma.sp == 1'b1) ->
    cb2ppumma.meta_mb_addr[31:16] == cb2ppumma.d_mb_addr[31:16];
  (wg_cnt == 1 && dppu2ppumma.sp == 1'b1) ->
    dppu2ppumma.meta_mb_addr[31:16] == dppu2ppumma.d_mb_addr[31:16];

  // Matrix A has an MB laneID only when aloc=1 (A from MB).
//   (wg_cnt == 0 && cb2ppumma.aloc == 1'b1) ->
//     cb2ppumma.mb_addr[31:16] == cb2ppumma.d_mb_addr[31:16];
//   (wg_cnt == 1 && dppu2ppumma.aloc == 1'b1) ->
//     dppu2ppumma.mb_addr[31:16] == dppu2ppumma.d_mb_addr[31:16];

  // SFA and SFB are active only when block scaling is enabled.
//   (wg_cnt == 0 && cb2ppumma.bs != 2'd0) -> {
//     cb2ppumma.sfa_mb_addr[31:16] == cb2ppumma.d_mb_addr[31:16];
//     cb2ppumma.sfb_mb_addr[31:16] == cb2ppumma.d_mb_addr[31:16];
//   }
//   (wg_cnt == 1 && dppu2ppumma.bs != 2'd0) -> {
//     dppu2ppumma.sfa_mb_addr[31:16] == dppu2ppumma.d_mb_addr[31:16];
//     dppu2ppumma.sfb_mb_addr[31:16] == dppu2ppumma.d_mb_addr[31:16];
//   }
}

// ---- 2WG M=128 sparsity ----
// D-4x1-H (2WG, M=128, ws=0) is a legal sparse d-mode; sparse M=128 is
// supported, so no dense-only restriction is applied. Sparse 2WG uses
// m_size==4 with sp==1, dense 2WG uses m_size==4 with sp==0 (D-2x2-F).

constraint c_kind {
    (wg_cnt == 0) -> cb2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3, 3'h4, 3'h5};
    (wg_cnt == 1) -> dppu2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3, 3'h4, 3'h5};
}

// ---- ws: weight stationary only for 1WG ----
constraint c_ws_wg {
    (wg_cnt == 0) -> cb2ppumma.ws inside {1'b0, 1'b1};
    (wg_cnt == 1) -> dppu2ppumma.ws == 1'b0;
    (wg_cnt == 0 && cb2ppumma.kind inside {3'h4, 3'h5}) ->
        cb2ppumma.ws == 1'b0;
}

// ---- f16 (kind=0) shape constraints ----
constraint c_f16 {
    // 1WG via cb2ppumma
    (wg_cnt == 0 && cb2ppumma.kind == 3'h0) -> {
        cb2ppumma.ws == 0 ->
            cb2ppumma.m_size inside {2, 4} &&
            cb2ppumma.n_size inside {[1:32]};
        cb2ppumma.ws == 1 ->
            cb2ppumma.m_size inside {1, 2, 4} &&
            cb2ppumma.n_size inside {8, 16, 32};
    }
    // 2WG via dppu2ppumma
    (wg_cnt == 1 && dppu2ppumma.kind == 3'h0) -> {
        dppu2ppumma.ws == 0 ->
            dppu2ppumma.m_size inside {4, 8} &&
            dppu2ppumma.n_size inside {[2:32]} &&
            (dppu2ppumma.n_size % 2 == 0);
    }
}

// ---- tf32 (kind=1) shape constraints ----
constraint c_tf32 {
    (wg_cnt == 0 && cb2ppumma.kind == 3'h1) -> {
        cb2ppumma.ws == 0 ->
            cb2ppumma.m_size inside {2, 4} &&
            cb2ppumma.n_size inside {[1:32]};
        cb2ppumma.ws == 1 ->
            cb2ppumma.m_size inside {1, 2, 4} &&
            cb2ppumma.n_size inside {8, 16, 32};
    }
    (wg_cnt == 1 && dppu2ppumma.kind == 3'h1) -> {
        dppu2ppumma.ws == 0 ->
            dppu2ppumma.m_size inside {4, 8} &&
            dppu2ppumma.n_size inside {[2:32]} &&
            (dppu2ppumma.n_size % 2 == 0);
    }
}

// ---- i8 (kind=2) shape constraints ----
constraint c_i8 {
    // 1WG, activation stationary: N={8,16,24,32,48..256 step 16}.
    (wg_cnt == 0 && cb2ppumma.kind == 3'h2 && cb2ppumma.ws == 1'b0) -> {
        cb2ppumma.m_size inside {2, 4};
        ((cb2ppumma.n_size inside {1, 2, 3, 4}) ||
         ((cb2ppumma.n_size inside {[6:32]}) &&
          ((cb2ppumma.n_size % 2) == 0)));
    }
    // 1WG WS dense: N={64,128,256}.
    (wg_cnt == 0 && cb2ppumma.kind == 3'h2 &&
     cb2ppumma.ws == 1'b1 && cb2ppumma.sp == 1'b0) -> {
        cb2ppumma.m_size inside {1, 2, 4};
        cb2ppumma.n_size inside {8, 16, 32};
    }
    // 1WG WS sparse: N={64,128}.
    (wg_cnt == 0 && cb2ppumma.kind == 3'h2 &&
     cb2ppumma.ws == 1'b1 && cb2ppumma.sp == 1'b1) -> {
        cb2ppumma.m_size inside {1, 2, 4};
        cb2ppumma.n_size inside {8, 16};
    }
    // 2WG: N=32..256 step 32.
    (wg_cnt == 1 && dppu2ppumma.kind == 3'h2) -> {
        dppu2ppumma.ws == 1'b0;
        dppu2ppumma.m_size inside {4, 8};
        dppu2ppumma.n_size inside {[4:32]};
        (dppu2ppumma.n_size % 4) == 0;
    }
}

// ---- f8f6f4 (kind=3) shape constraints ----
constraint c_f8f6f4 {
    (wg_cnt == 0 && cb2ppumma.kind == 3'h3) -> {
        cb2ppumma.ws == 0 ->
            cb2ppumma.m_size inside {2, 4} &&
            cb2ppumma.n_size inside {[1:32]};
        cb2ppumma.ws == 1 ->
            cb2ppumma.m_size inside {1, 2, 4} &&
            cb2ppumma.n_size inside {8, 16, 32};
    }
    (wg_cnt == 1 && dppu2ppumma.kind == 3'h3) -> {
        dppu2ppumma.ws == 0 ->
            dppu2ppumma.m_size inside {4, 8} &&
            dppu2ppumma.n_size inside {[2:32]} &&
            (dppu2ppumma.n_size % 2 == 0);
    }
}

// ---- mxf8f6f4 (kind=4) shape constraints ----
constraint c_mxf8f6f4 {
    (wg_cnt == 0 && cb2ppumma.kind == 3'h4) -> {
        cb2ppumma.ws == 0 ->
            cb2ppumma.m_size == 1 &&
            cb2ppumma.n_size inside {[1:32]};
    }
    (wg_cnt == 1 && dppu2ppumma.kind == 3'h4) -> {
        dppu2ppumma.ws == 0 -> dppu2ppumma.m_size inside {1, 2} &&
            dppu2ppumma.n_size inside {[2:32]} &&
            (dppu2ppumma.n_size % 2 == 0);
    }
}

// ---- mxf4 (kind=5) shape constraints ----
constraint c_mxf4 {
    (wg_cnt == 0 && cb2ppumma.kind == 3'h5) -> {
        cb2ppumma.ws == 0 ->
            cb2ppumma.m_size == 1 &&
            cb2ppumma.n_size inside {[1:32]};
    }
    (wg_cnt == 1 && dppu2ppumma.kind == 3'h5) -> {
        dppu2ppumma.ws == 0 -> dppu2ppumma.m_size inside {1, 2} &&
            dppu2ppumma.n_size inside {[2:32]} &&
            (dppu2ppumma.n_size % 2 == 0);
    }
}

// ---- a_type / b_type / d_type: compatible with kind ----
// Legacy constraint name retained; values match c_umma_kind_type.
constraint c_type_compat {
    // 1WG via cb2ppumma
    (wg_cnt == 0 && cb2ppumma.kind == 3'h0) -> {
        cb2ppumma.a_type inside {3'd0, 3'd1};
        cb2ppumma.b_type inside {3'd0, 3'd1};
        cb2ppumma.d_type inside {2'd0, 2'd1};
    }
    (wg_cnt == 0 && cb2ppumma.kind == 3'h1) -> {
        cb2ppumma.a_type == 3'd2;
        cb2ppumma.b_type == 3'd2;
        cb2ppumma.d_type == 2'd1;
    }
    (wg_cnt == 0 && cb2ppumma.kind == 3'h2) -> {
        cb2ppumma.a_type inside {3'd0, 3'd1};
        cb2ppumma.b_type inside {3'd0, 3'd1};
        cb2ppumma.d_type == 2'd2;
    }
    (wg_cnt == 0 && cb2ppumma.kind inside {3'h3, 3'h4}) -> {
        cb2ppumma.a_type inside {3'd0, 3'd1, 3'd3, 3'd4, 3'd5};
        cb2ppumma.b_type inside {3'd0, 3'd1, 3'd3, 3'd4, 3'd5};
        cb2ppumma.d_type == 2'd1;
    }
    (wg_cnt == 0 && cb2ppumma.kind == 3'h5) -> {
        cb2ppumma.a_type == 3'd1;
        cb2ppumma.b_type == 3'd1;
        cb2ppumma.d_type == 2'd1;
    }
    // 2WG via dppu2ppumma
    (wg_cnt == 1 && dppu2ppumma.kind == 3'h0) -> {
        dppu2ppumma.a_type inside {3'd0, 3'd1};
        dppu2ppumma.b_type inside {3'd0, 3'd1};
        dppu2ppumma.d_type inside {2'd0, 2'd1};
    }
    (wg_cnt == 1 && dppu2ppumma.kind == 3'h1) -> {
        dppu2ppumma.a_type == 3'd2;
        dppu2ppumma.b_type == 3'd2;
        dppu2ppumma.d_type == 2'd1;
    }
    (wg_cnt == 1 && dppu2ppumma.kind == 3'h2) -> {
        dppu2ppumma.a_type inside {3'd0, 3'd1};
        dppu2ppumma.b_type inside {3'd0, 3'd1};
        dppu2ppumma.d_type == 2'd2;
    }
    (wg_cnt == 1 && dppu2ppumma.kind inside {3'h3, 3'h4}) -> {
        dppu2ppumma.a_type inside {3'd0, 3'd1, 3'd3, 3'd4, 3'd5};
        dppu2ppumma.b_type inside {3'd0, 3'd1, 3'd3, 3'd4, 3'd5};
        dppu2ppumma.d_type == 2'd1;
    }
    (wg_cnt == 1 && dppu2ppumma.kind == 3'h5) -> {
        dppu2ppumma.a_type == 3'd1;
        dppu2ppumma.b_type == 3'd1;
        dppu2ppumma.d_type == 2'd1;
    }
}

// ---- b_keep / b_reuse: only when ws=1 ----
constraint c_b_keep_reuse {
    // 1WG
    (wg_cnt == 0 && cb2ppumma.ws == 1'b0) -> {
        cb2ppumma.b_keep == 1'b0;
        cb2ppumma.b_reuse == 1'b0;
    }
    (wg_cnt == 0 && cb2ppumma.b_reuse == 1'b1) -> {
        cb2ppumma.b_keep == 1'b1;
        cb2ppumma.bs == 0;
    }
    // 2WG (ws is always 0)
    (wg_cnt == 1) -> {
        dppu2ppumma.b_keep == 1'b0;
        dppu2ppumma.b_reuse == 1'b0;
    }
}

// ---- b_buf_sel: only meaningful in 1WG WS mode ----
constraint c_b_buf_sel {
    (wg_cnt == 0 && cb2ppumma.ws == 1'b0) -> cb2ppumma.b_buf_sel == 0;
    (wg_cnt == 1) -> dppu2ppumma.b_buf_sel == 0;
}

// ---- a_reuse requires a_keep ----
constraint c_a_keep_reuse {
    (wg_cnt == 0 && cb2ppumma.a_reuse == 1'b1) -> cb2ppumma.a_keep == 1'b1;
    (wg_cnt == 1 && dppu2ppumma.a_reuse == 1'b1) -> dppu2ppumma.a_keep == 1'b1;
}

// ---- bs: b_reuse and block scaling mutually exclusive ----
constraint c_bs {
    (wg_cnt == 0 && cb2ppumma.bs != 0) -> cb2ppumma.b_reuse == 0;
    (wg_cnt == 1 && dppu2ppumma.bs != 0) -> dppu2ppumma.b_reuse == 0;
}

// ---- dscale: only for tf32 and f16 ----
constraint c_dscale {
    (wg_cnt == 0 && !(cb2ppumma.kind inside {3'h0, 3'h1})) -> cb2ppumma.dscale == 0;
    (wg_cnt == 1 && !(dppu2ppumma.kind inside {3'h0, 3'h1})) -> dppu2ppumma.dscale == 0;
}

// ---- int_clamp: only for i8 ----
constraint c_int_clamp {
    (wg_cnt == 0 && cb2ppumma.kind != 3'h2) -> cb2ppumma.int_clamp == 0;
    (wg_cnt == 1 && dppu2ppumma.kind != 3'h2) -> dppu2ppumma.int_clamp == 0;
}

// max_shift is the raw 2-bit descriptor field:
//   0 -> 0 columns, 1 -> 8, 2 -> 16, 3 -> 32.
constraint c_max_shift {
  solve wg_cnt before cb2ppumma.max_shift, dppu2ppumma.max_shift;
  solve cb2ppumma.kind, cb2ppumma.b_type, cb2ppumma.b_trans,
        cb2ppumma.ws, cb2ppumma.m_size before cb2ppumma.max_shift;

  // maxShift is disabled outside 1WG WS mode.
  (wg_cnt == 0 && cb2ppumma.ws == 1'b0) ->
    cb2ppumma.max_shift == 2'd0;
  (wg_cnt == 1) ->
    dppu2ppumma.max_shift == 2'd0;

  // M=32 supports semantic maxShift {0,8,16}.
  (wg_cnt == 0 && cb2ppumma.ws == 1'b1 &&
   cb2ppumma.m_size == 1) ->
    cb2ppumma.max_shift inside {2'd0, 2'd1, 2'd2};

  // M=64/128 supports semantic maxShift {0,8,16,32}.
  (wg_cnt == 0 && cb2ppumma.ws == 1'b1 &&
   cb2ppumma.m_size inside {2, 4}) ->
    cb2ppumma.max_shift inside {2'd0, 2'd1, 2'd2, 2'd3};

  // Defensive default; legal shape constraints normally exclude this case.
  (wg_cnt == 0 && cb2ppumma.ws == 1'b1 &&
   !(cb2ppumma.m_size inside {1, 2, 4})) ->
    cb2ppumma.max_shift == 2'd0;

  // 8-bit data types do not support semantic maxShift=8 (max_shift==1).
  // 8-bit B: i8 (kind 2, any b_type), f8f6f4/mxf8f6f4 (kind 3/4) with an
  // 8-bit b_type (E4M3/E5M2 = 3'd0/3'd1). This restriction is independent of
  // b_trans (applies also when B is not transposed).
  (wg_cnt == 0 &&
   (cb2ppumma.kind inside {3'h2 ,3'h3, 3'h4,3'h5}) &&
   (cb2ppumma.b_trans inside {3'd0, 3'd1})
    ) ->
    cb2ppumma.max_shift != 2'd1;
}


// ---- 8bit transpose: N constraints when b_trans=1 ----
constraint c_i8_transpose {
    (wg_cnt == 0 && cb2ppumma.kind inside{3'h2, 3'h3, 3'h4, 3'h5} && cb2ppumma.b_trans == 1'b1) -> {
        cb2ppumma.n_size inside {[2:32]};
        (cb2ppumma.n_size % 2) == 0;
    }
    (wg_cnt == 1 && dppu2ppumma.kind inside{3'h2, 3'h3, 3'h4, 3'h5}  && dppu2ppumma.b_trans == 1'b1) -> {
        dppu2ppumma.n_size inside {[4:32]};
        (dppu2ppumma.n_size % 4) == 0;
    }
}

// ---- sp_sel: only meaningful when sp=1 ----
constraint c_sp_sel {
    (wg_cnt == 0 && cb2ppumma.sp == 0) -> cb2ppumma.sp_sel == 0;
    (wg_cnt == 1 && dppu2ppumma.sp == 0) -> dppu2ppumma.sp_sel == 0;
}

// ---- d_mb_addr: column and lane must stay within normalized range ----
// d_mb_addr = {lane_id[15:0], column_id[15:0]}
// column_id + n_size*8 must be <= 512 (max UOP columns)
// lane_id is constrained by d-mode; half-utilization modes allow 0 or 16.
// ---- d_mb_addr: column range + laneId (ISA: laneID can only be 0 or 16) ----
constraint c_d_mb_addr {
    // 1WG
    (wg_cnt == 0) -> {
        cb2ppumma.d_mb_addr[15:0]  + (cb2ppumma.n_size * 8) <= 512;
        cb2ppumma.d_mb_addr[31:16] inside {16'd0, 16'd16};
        // laneID=16 only in the S-4x1-H half d-mode; see c_umma_dmode_mb_lane.
        (!(cb2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3} &&
          cb2ppumma.ws == 1'b0 &&
          cb2ppumma.m_size == 2)) ->
            cb2ppumma.d_mb_addr[31:16] == 16'd0;
    }
    // 2WG
    (wg_cnt == 1) -> {
        dppu2ppumma.d_mb_addr[15:0]  + (dppu2ppumma.n_size * 8) <= 512;
        dppu2ppumma.d_mb_addr[31:16] inside {16'd0, 16'd16};
        // laneID=16 only in the D-4x1-H half d-mode; see c_umma_dmode_mb_lane.
        (!(dppu2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3} &&
          dppu2ppumma.m_size == 4 &&
          dppu2ppumma.ws == 1'b0 &&
          dppu2ppumma.sp == 1'b1)) ->
            dppu2ppumma.d_mb_addr[31:16] == 16'd0;
    }
}

// ---- a/b ls_desc: LBO/SBO/swizzle/matrix-start-addr (ISA Table 66 + RTL encoding) ----
// ls_desc layout (64-bit, ISA Table 66):
//   [13:0]   matrix start addr   (14b, value=(byte_addr & 0x3FFFF)>>4)
//   [15:14]  reserved
//   [29:16]  LBO                 (14b, value=(byte_offset & 0x3FFFF)>>4)
//   [31:30]  reserved
//   [45:32]  SBO                 (14b, value=(byte_offset & 0x3FFFF)>>4)
//   [60:46]  reserved
//   [63:61]  swizzle mode        (3b)
// RTL swizzle encoding (gc_ppu_mma_a_read_ctrl): 0=none, 1=128B+32B, 2=128B, 3=64B, 4=32B
// RTL computes: base = ls_addr + k_dim*LBO + m_dim*SBO, must stay < 512
constraint c_a_ls_desc {
    (wg_cnt == 0) -> {
        cb2ppumma.a_ls_desc[15:14]   == 2'b00;
        cb2ppumma.a_ls_desc[31:30]   == 2'b00;
        cb2ppumma.a_ls_desc[60:46]   == 15'b0;
        cb2ppumma.a_ls_desc[63:61]   inside {3'b000, 3'b001, 3'b010, 3'b011, 3'b100};
        // With A from MB this field is the packed MB lane, not an LS stride.
        (opcode != OPCODE_G_UMMA || cb2ppumma.aloc == 1'b0) ->
            cb2ppumma.a_ls_desc[29:16] > 0;
        (opcode != OPCODE_G_UMMA || cb2ppumma.aloc == 1'b0) ->
            cb2ppumma.a_ls_desc[45:32] > 0;
        cb2ppumma.a_ls_desc[13:0]    + 3 * cb2ppumma.a_ls_desc[29:16] < 512;
        cb2ppumma.a_ls_desc[13:0]    + 3 * cb2ppumma.a_ls_desc[45:32] < 512;
        cb2ppumma.b_ls_desc[15:14]   == 2'b00;
        cb2ppumma.b_ls_desc[31:30]   == 2'b00;
        cb2ppumma.b_ls_desc[60:46]   == 15'b0;
        cb2ppumma.b_ls_desc[63:61]   inside {3'b000, 3'b001, 3'b010, 3'b011, 3'b100};
        cb2ppumma.b_ls_desc[29:16]   > 0;
        cb2ppumma.b_ls_desc[45:32]   > 0;
        cb2ppumma.b_ls_desc[13:0]    + 3 * cb2ppumma.b_ls_desc[29:16] < 512;
        cb2ppumma.b_ls_desc[13:0]    + 3 * cb2ppumma.b_ls_desc[45:32] < 512;
        // RTL: swizzle-enabled K-major (trans=0, sw!=0) -> LBO fixed to 16B (>>4 = 1)
        (cb2ppumma.a_ls_desc[63:61] != 3'b000 && cb2ppumma.a_trans == 0) ->
            cb2ppumma.a_ls_desc[29:16] == 14'd1;
        (cb2ppumma.b_ls_desc[63:61] != 3'b000 && cb2ppumma.b_trans == 0) ->
            cb2ppumma.b_ls_desc[29:16] == 14'd1;
    }
    (wg_cnt == 1) -> {
        dppu2ppumma.a_ls_desc[15:14]   == 2'b00;
        dppu2ppumma.a_ls_desc[31:30]   == 2'b00;
        dppu2ppumma.a_ls_desc[60:46]   == 15'b0;
        dppu2ppumma.a_ls_desc[63:61]   inside {3'b000, 3'b001, 3'b010, 3'b011, 3'b100};
        dppu2ppumma.a_ls_desc[29:16]   > 0;
        dppu2ppumma.a_ls_desc[45:32]   > 0;
        dppu2ppumma.a_ls_desc[13:0]    + 3 * dppu2ppumma.a_ls_desc[29:16] < 512;
        dppu2ppumma.a_ls_desc[13:0]    + 3 * dppu2ppumma.a_ls_desc[45:32] < 512;
        dppu2ppumma.b_ls_desc[15:14]   == 2'b00;
        dppu2ppumma.b_ls_desc[31:30]   == 2'b00;
        dppu2ppumma.b_ls_desc[60:46]   == 15'b0;
        dppu2ppumma.b_ls_desc[63:61]   inside {3'b000, 3'b001, 3'b010, 3'b011, 3'b100};
        dppu2ppumma.b_ls_desc[29:16]   > 0;
        dppu2ppumma.b_ls_desc[45:32]   > 0;
        dppu2ppumma.b_ls_desc[13:0]    + 3 * dppu2ppumma.b_ls_desc[29:16] < 512;
        dppu2ppumma.b_ls_desc[13:0]    + 3 * dppu2ppumma.b_ls_desc[45:32] < 512;
        (dppu2ppumma.a_ls_desc[63:61] != 3'b000 && dppu2ppumma.a_trans == 0) ->
            dppu2ppumma.a_ls_desc[29:16] == 14'd1;
        (dppu2ppumma.b_ls_desc[63:61] != 3'b000 && dppu2ppumma.b_trans == 0) ->
            dppu2ppumma.b_ls_desc[29:16] == 14'd1;
    }
}

// ---- Narrow data types (4bit / 6bit) use the 8bit stride ----
// 4bit/6bit sources are packed into 8bit containers (decompress 6b->8b / 4b->8b,
// MXF4 always 4bit), so one normalized matrix still occupies the 8bit layout
// (8x8 of 8bit = 64B = 4 ls_desc units of 16B). LBO/SBO therefore follow the
// 8bit stride: multiples of 4, at least one full matrix (4).
constraint c_narrow_type_stride {
    // 1WG: f8f6f4 (kind 3) with a_type/b_type in {3,4,5} = 6bit/4bit sources.
    (wg_cnt == 0 &&
     cb2ppumma.kind == 3'h3 &&
     cb2ppumma.a_type inside {3'd3, 3'd4, 3'd5}) -> {
        cb2ppumma.a_ls_desc[29:16] % 4 == 0;
        cb2ppumma.a_ls_desc[45:32] % 4 == 0;
        cb2ppumma.a_ls_desc[29:16] >= 4;
        cb2ppumma.a_ls_desc[45:32] >= 4;
    }
    (wg_cnt == 0 &&
     cb2ppumma.kind == 3'h3 &&
     cb2ppumma.b_type inside {3'd3, 3'd4, 3'd5}) -> {
        cb2ppumma.b_ls_desc[29:16] % 4 == 0;
        cb2ppumma.b_ls_desc[45:32] % 4 == 0;
        cb2ppumma.b_ls_desc[29:16] >= 4;
        cb2ppumma.b_ls_desc[45:32] >= 4;
    }

    // 1WG: mxf8f6f4 (kind 4) and mxf4 (kind 5) are always 6bit/4bit inputs.
    (wg_cnt == 0 && cb2ppumma.kind inside {3'h4, 3'h5}) -> {
        cb2ppumma.a_ls_desc[29:16] % 4 == 0;
        cb2ppumma.a_ls_desc[45:32] % 4 == 0;
        cb2ppumma.a_ls_desc[29:16] >= 4;
        cb2ppumma.a_ls_desc[45:32] >= 4;
        cb2ppumma.b_ls_desc[29:16] % 4 == 0;
        cb2ppumma.b_ls_desc[45:32] % 4 == 0;
        cb2ppumma.b_ls_desc[29:16] >= 4;
        cb2ppumma.b_ls_desc[45:32] >= 4;
    }

    // 2WG: f8f6f4 (kind 3) with 6bit/4bit a_type/b_type.
    (wg_cnt == 1 &&
     dppu2ppumma.kind == 3'h3 &&
     dppu2ppumma.a_type inside {3'd3, 3'd4, 3'd5}) -> {
        dppu2ppumma.a_ls_desc[29:16] % 4 == 0;
        dppu2ppumma.a_ls_desc[45:32] % 4 == 0;
        dppu2ppumma.a_ls_desc[29:16] >= 4;
        dppu2ppumma.a_ls_desc[45:32] >= 4;
    }
    (wg_cnt == 1 &&
     dppu2ppumma.kind == 3'h3 &&
     dppu2ppumma.b_type inside {3'd3, 3'd4, 3'd5}) -> {
        dppu2ppumma.b_ls_desc[29:16] % 4 == 0;
        dppu2ppumma.b_ls_desc[45:32] % 4 == 0;
        dppu2ppumma.b_ls_desc[29:16] >= 4;
        dppu2ppumma.b_ls_desc[45:32] >= 4;
    }

    // 2WG: mxf8f6f4 (kind 4) and mxf4 (kind 5).
    (wg_cnt == 1 && dppu2ppumma.kind inside {3'h4, 3'h5}) -> {
        dppu2ppumma.a_ls_desc[29:16] % 4 == 0;
        dppu2ppumma.a_ls_desc[45:32] % 4 == 0;
        dppu2ppumma.a_ls_desc[29:16] >= 4;
        dppu2ppumma.a_ls_desc[45:32] >= 4;
        dppu2ppumma.b_ls_desc[29:16] % 4 == 0;
        dppu2ppumma.b_ls_desc[45:32] % 4 == 0;
        dppu2ppumma.b_ls_desc[29:16] >= 4;
        dppu2ppumma.b_ls_desc[45:32] >= 4;
    }
}
constraint c_mb_addrs {
    // 1WG
    (wg_cnt == 0) -> {
        opcode == OPCODE_G_MBSHIFT -> {
            // G_MBSHIFT is not partition-local: it shifts eight columns across
            // the lanes of whichever 32-lane QPPU partition the laneID selects,
            // so all four partition starts (0/32/64/96) are legal. The laneID
            // reaches the QPPU verbatim through
            // ppu2qppu_umma_mbshift_info.mb_address, and neither depchk
            // (mbshift WAR/RAW compare only mb_addr[15:0]) nor the checker
            // validates it, so all four values are reachable. G_LDLSTMB keeps
            // {0,16}: it is partition-local (ISA-B0063 uses laneID[4:0]) with a
            // 0/16 half-lane select.
            cb2ppumma.mb_addr[15:0]  < 512;
            cb2ppumma.mb_addr[31:16] inside {16'd0, 16'd32, 16'd64, 16'd96};
        }
        opcode == OPCODE_G_LDLSTMB -> {
            // g_ldlstmb: mb_addr does not require 8-byte alignment (mb_addr % 8 == 0 not needed)
            cb2ppumma.mb_addr[15:0]  < 512;
            cb2ppumma.mb_addr[31:16] inside {16'd0, 16'd16};
        }
        opcode == OPCODE_G_UMMA -> {
            cb2ppumma.meta_mb_addr[31:16] inside {16'd0, 16'd16};
            cb2ppumma.sfa_mb_addr[31:16]  inside {16'd0, 16'd16};
            cb2ppumma.sfb_mb_addr[31:16]  inside {16'd0, 16'd16};
            cb2ppumma.d_mb_addr[31:16]    inside {16'd0, 16'd16};

            // Half utilization (S-4x1-H) is the only 1WG d-mode that admits
            // laneID=16. Every full d-mode keeps all active MB resources on
            // lane 0, following the D lane set in c_umma_dmode_mb_lane.
            (!(cb2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3} &&
              cb2ppumma.ws == 1'b0 &&
              cb2ppumma.m_size == 2)) -> {
                cb2ppumma.meta_mb_addr[31:16] == 16'd0;
                cb2ppumma.sfa_mb_addr[31:16]  == 16'd0;
                cb2ppumma.sfb_mb_addr[31:16]  == 16'd0;
            }

            cb2ppumma.meta_mb_addr[15:0] < 512;
            cb2ppumma.sfa_mb_addr[15:0]  < 512;
            cb2ppumma.sfb_mb_addr[15:0]  < 512;
            
            // ISA: meta laneID must match A and D laneID
            cb2ppumma.meta_mb_addr[31:16] == cb2ppumma.d_mb_addr[31:16];
        }

    }
    // 2WG
    (wg_cnt == 1) -> {
        opcode == OPCODE_G_MBSHIFT -> {
            // Same reasoning as the 1WG arm: MBSHIFT may target any 32-lane
            // QPPU partition, so laneID 0/32/64/96 are all legal.
            dppu2ppumma.mb_addr[15:0]  < 512;
            dppu2ppumma.mb_addr[31:16] inside {16'd0, 16'd32, 16'd64, 16'd96};
        }
        opcode == OPCODE_G_LDLSTMB -> {
            dppu2ppumma.mb_addr[15:0]  < 512;
            dppu2ppumma.mb_addr[31:16] inside {16'd0, 16'd16};
        }
        opcode == OPCODE_G_UMMA -> {
            dppu2ppumma.meta_mb_addr[31:16] inside {16'd0, 16'd16};
            dppu2ppumma.sfa_mb_addr[31:16]  inside {16'd0, 16'd16};
            dppu2ppumma.sfb_mb_addr[31:16]  inside {16'd0, 16'd16};
            dppu2ppumma.d_mb_addr[31:16]    inside {16'd0, 16'd16};

            // Half utilization (D-4x1-H) is the only 2WG d-mode that admits
            // laneID=16; dense M=128 (D-2x2-F) and M=256 keep lane 0.
            (!(dppu2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3} &&
              dppu2ppumma.m_size == 4 &&
              dppu2ppumma.ws == 1'b0 &&
              dppu2ppumma.sp == 1'b1)) -> {
                dppu2ppumma.meta_mb_addr[31:16] == 16'd0;
                dppu2ppumma.sfa_mb_addr[31:16]  == 16'd0;
                dppu2ppumma.sfb_mb_addr[31:16]  == 16'd0;
            }

            dppu2ppumma.meta_mb_addr[15:0] < 512;
            dppu2ppumma.sfa_mb_addr[15:0]  < 512;
            dppu2ppumma.sfb_mb_addr[15:0]  < 512;
            dppu2ppumma.meta_mb_addr[31:16] == dppu2ppumma.d_mb_addr[31:16];
        }

    }
}


constraint c_column_mask {
  // columnShift is a column count (cmask-desc[61:56], ISA-B0568: HW uses
  // column(columnShift)..column(N-1+columnShift)), while max_shift is the raw
  // 2-bit encoding {0,1,2,3} -> {0,8,16,32} columns (ISA-B0571/ISA-B0624).
  // columnShift may equal the decoded maxShift (RTL column_shift_check_* use
  // <=); max_shift==0 (bshift disabled) keeps columnShift at 0.
  (dppu2ppumma.max_shift == 2'd0) -> dppu2ppumma.mask_data[61:56] <= 6'd0;
  (dppu2ppumma.max_shift == 2'd1) -> dppu2ppumma.mask_data[61:56] <= 6'd8;
  (dppu2ppumma.max_shift == 2'd2) -> dppu2ppumma.mask_data[61:56] <= 6'd16;
  (dppu2ppumma.max_shift == 2'd3) -> dppu2ppumma.mask_data[61:56] <= 6'd32;
  (cb2ppumma.max_shift == 2'd0) -> cb2ppumma.mask_data[61:56] <= 6'd0;
  (cb2ppumma.max_shift == 2'd1) -> cb2ppumma.mask_data[61:56] <= 6'd8;
  (cb2ppumma.max_shift == 2'd2) -> cb2ppumma.mask_data[61:56] <= 6'd16;
  (cb2ppumma.max_shift == 2'd3) -> cb2ppumma.mask_data[61:56] <= 6'd32;
}



constraint c_umma_data_type {

    // 1WG: cb2ppumma
    (wg_cnt == 0 && cb2ppumma.kind == 3'h0) ->
        data_type == UMMA_BIT16;

    (wg_cnt == 0 && cb2ppumma.kind == 3'h1) ->
        data_type == UMMA_BIT32;

    (wg_cnt == 0 &&
     cb2ppumma.kind inside {3'h2, 3'h3, 3'h4}) ->
        data_type == UMMA_BIT8;

    (wg_cnt == 0 && cb2ppumma.kind == 3'h5) ->
        data_type == UMMA_BIT4;

    // 2WG: dppu2ppumma
    (wg_cnt == 1 && dppu2ppumma.kind == 3'h0) ->
    data_type == UMMA_BIT16;
    (wg_cnt == 1 && dppu2ppumma.kind == 3'h1) ->
    data_type == UMMA_BIT32;
    (wg_cnt == 1 &&
    dppu2ppumma.kind inside {3'h2, 3'h3, 3'h4}) ->
    data_type == UMMA_BIT8;
    (wg_cnt == 1 && dppu2ppumma.kind == 3'h5) ->
    data_type == UMMA_BIT4;
}

constraint c_ldlstmb_shape_multicast {

    // ------------------------------------------------------------
    // 1WG: cb2ppumma
    // ------------------------------------------------------------
    if (wg_cnt == 1'b0 &&
        opcode == OPCODE_G_LDLSTMB) {

        cb2ppumma.shape inside {
            UMMA_SHAPE_128x256,
            UMMA_SHAPE_4x256,
            UMMA_SHAPE_128x128,
            UMMA_SHAPE_64x128,
            UMMA_SHAPE_32x128
        };

        cb2ppumma.multicast inside {
            noneMulticast,
            psce2x2_02_13,
            psce2x2_01_23,
            psce1x4
        };

        cb2ppumma.shape inside {
            UMMA_SHAPE_128x256,
            UMMA_SHAPE_4x256,
            UMMA_SHAPE_128x128
        } -> cb2ppumma.multicast == noneMulticast;

        cb2ppumma.shape == UMMA_SHAPE_64x128 ->
            cb2ppumma.multicast inside {
                psce2x2_02_13,
                psce2x2_01_23
     
            };

        cb2ppumma.shape == UMMA_SHAPE_32x128 ->
            cb2ppumma.multicast inside {
              psce1x4

            };
    }

    // ------------------------------------------------------------
    // 2WG: dppu2ppumma
    // ------------------------------------------------------------
    if (wg_cnt == 1'b1 &&
        opcode == OPCODE_G_LDLSTMB) {

        dppu2ppumma.shape inside {
            UMMA_SHAPE_128x256,
            UMMA_SHAPE_4x256,
            UMMA_SHAPE_128x128,
            UMMA_SHAPE_64x128,
            UMMA_SHAPE_32x128
        };

        dppu2ppumma.multicast inside {
            noneMulticast,
            psce2x2_02_13,
            psce2x2_01_23,
            psce1x4
        };

        dppu2ppumma.shape inside {
            UMMA_SHAPE_128x256,
            UMMA_SHAPE_4x256,
            UMMA_SHAPE_128x128
        } -> dppu2ppumma.multicast == noneMulticast;

        dppu2ppumma.shape == UMMA_SHAPE_64x128 ->
            dppu2ppumma.multicast inside {
                psce2x2_02_13,
                psce2x2_01_23

            };

        dppu2ppumma.shape == UMMA_SHAPE_32x128 ->
            dppu2ppumma.multicast inside {
              psce1x4

            };
    }
}


constraint c_umma_swizzle {
  cb2ppumma.ls_desc[63:61] inside {0,1,2,4,6};
  cb2ppumma.b_ls_desc[63:61] inside {0,1,2,4,6};
  dppu2ppumma.ls_desc[63:61] inside {0,1,2,4,6};
  dppu2ppumma.b_ls_desc[63:61] inside {0,1,2,4,6};
}


constraint c_umma_b_decompress {
    solve wg_cnt before cb2ppumma.decompress;
    solve wg_cnt before dppu2ppumma.decompress;

    solve cb2ppumma.kind before cb2ppumma.decompress;
    solve cb2ppumma.b_type before cb2ppumma.decompress;

    solve dppu2ppumma.kind before dppu2ppumma.decompress;
    solve dppu2ppumma.b_type before dppu2ppumma.decompress;

    if (wg_cnt == 1'b0) {
        if (opcode == OPCODE_G_LDLSTMB) {
            // g_ldlstmb: kind/b_type are not in the instruction encoding;
            // decompress is a standalone operand, keep it unconstrained.
        }
        else if (cb2ppumma.kind inside {
            pscvf16,
            pscvtf32,
            pscvI8
        }) {
            cb2ppumma.decompress == 2'd0;
        }
        else if (cb2ppumma.kind inside {
            pscvf8f6f4,
            pscvmxf8f6f4
        }) {
            cb2ppumma.b_type inside {
                3'd0,
                3'd1,
                3'd3,
                3'd4,
                3'd5
            };

            if (cb2ppumma.b_type inside {
                3'd0,
                3'd1
            }) {
                cb2ppumma.decompress == 2'd0;
            }
            else if (cb2ppumma.b_type inside {
                3'd3,
                3'd4
            }) {
                cb2ppumma.decompress == 2'd1;
            }
            else {
                cb2ppumma.decompress == 2'd2;
            }
        }
        else if (cb2ppumma.kind == pscvmxf4) {
            cb2ppumma.decompress == 0;
            cb2ppumma.b_type == 3'd1;
        }
    }

    if (wg_cnt == 1'b1) {
        if (opcode == OPCODE_G_LDLSTMB) {
            // g_ldlstmb: kind/b_type are not in the instruction encoding;
            // decompress is a standalone operand, keep it unconstrained.
        }
        else if (dppu2ppumma.kind inside {
            pscvf16,
            pscvtf32,
            pscvI8
        }) {
            dppu2ppumma.decompress == 2'd0;
        }
        else if (dppu2ppumma.kind inside {
            pscvf8f6f4,
            pscvmxf8f6f4
        }) {
            dppu2ppumma.b_type inside {
                3'd0,
                3'd1,
                3'd3,
                3'd4,
                3'd5
            };

            if (dppu2ppumma.b_type inside {
                3'd0,
                3'd1
            }) {
                dppu2ppumma.decompress == 2'd0;
            }
            else if (dppu2ppumma.b_type inside {
                3'd3,
                3'd4
            }) {
                dppu2ppumma.decompress == 2'd1;
            }
            else {
                dppu2ppumma.decompress == 2'd2;
            }
        }
        else if (dppu2ppumma.kind == pscvmxf4) {
            dppu2ppumma.b_type == 3'd1;
            dppu2ppumma.decompress == 0;
        }
    }
}

// ---- CB-to-DPPU: mirror existing DPPU-to-PPU constraints for 2WG ----
// Field layout is assumed identical to dppu2ppumma, as confirmed.
// Only legality is mirrored; corresponding field values are not equated.
// 1WG branches retained in the mirrored source are inactive in this block.

constraint c_umma_kind_ws_cb2dppumma_2wg {
  if (wg_cnt == 1) {
  (wg_cnt == 0) ->
    cb2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3, 3'h4, 3'h5};

  (wg_cnt == 1) ->
    cb2dppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3, 3'h4, 3'h5};

  // WS is a 1WG-only mode.
  (wg_cnt == 0) -> cb2ppumma.ws inside {1'b0, 1'b1};
  (wg_cnt == 1) -> cb2dppumma.ws == 1'b0;

  // MX kinds do not support WS, even for 1WG.
  (wg_cnt == 0 && cb2ppumma.kind inside {3'h4, 3'h5}) ->
    cb2ppumma.ws == 1'b0;

  }
}

constraint c_umma_kind_type_cb2dppumma_2wg {
  if (wg_cnt == 1) {
  // 1WG / cb2ppumma
  (wg_cnt == 0 && cb2ppumma.kind == 3'h0) -> {
    cb2ppumma.a_type inside {3'd0, 3'd1};
    cb2ppumma.b_type inside {3'd0, 3'd1};
    cb2ppumma.d_type inside {2'd0, 2'd1};
  }
  (wg_cnt == 0 && cb2ppumma.kind == 3'h1) -> {
    cb2ppumma.a_type == 3'd2;
    cb2ppumma.b_type == 3'd2;
    cb2ppumma.d_type == 2'd1;
  }
  (wg_cnt == 0 && cb2ppumma.kind == 3'h2) -> {
    cb2ppumma.a_type inside {3'd0, 3'd1};
    cb2ppumma.b_type inside {3'd0, 3'd1};
    cb2ppumma.d_type == 2'd2;
  }
  (wg_cnt == 0 && cb2ppumma.kind inside {3'h3, 3'h4}) -> {
    cb2ppumma.a_type inside {3'd0, 3'd1, 3'd3, 3'd4, 3'd5};
    cb2ppumma.b_type inside {3'd0, 3'd1, 3'd3, 3'd4, 3'd5};
    cb2ppumma.d_type == 2'd1;
  }
  (wg_cnt == 0 && cb2ppumma.kind == 3'h5) -> {
    cb2ppumma.a_type == 3'd1;
    cb2ppumma.b_type == 3'd1;
    cb2ppumma.d_type == 2'd1;
  }

  // 2WG / dppu2ppumma
  (wg_cnt == 1 && cb2dppumma.kind == 3'h0) -> {
    cb2dppumma.a_type inside {3'd0, 3'd1};
    cb2dppumma.b_type inside {3'd0, 3'd1};
    cb2dppumma.d_type inside {2'd0, 2'd1};
  }
  (wg_cnt == 1 && cb2dppumma.kind == 3'h1) -> {
    cb2dppumma.a_type == 3'd2;
    cb2dppumma.b_type == 3'd2;
    cb2dppumma.d_type == 2'd1;
  }
  (wg_cnt == 1 && cb2dppumma.kind == 3'h2) -> {
    cb2dppumma.a_type inside {3'd0, 3'd1};
    cb2dppumma.b_type inside {3'd0, 3'd1};
    cb2dppumma.d_type == 2'd2;
  }
  (wg_cnt == 1 && cb2dppumma.kind inside {3'h3, 3'h4}) -> {
    cb2dppumma.a_type inside {3'd0, 3'd1, 3'd3, 3'd4, 3'd5};
    cb2dppumma.b_type inside {3'd0, 3'd1, 3'd3, 3'd4, 3'd5};
    cb2dppumma.d_type == 2'd1;
  }
  (wg_cnt == 1 && cb2dppumma.kind == 3'h5) -> {
    cb2dppumma.a_type == 3'd1;
    cb2dppumma.b_type == 3'd1;
    cb2dppumma.d_type == 2'd1;
  }

  }
}

constraint c_umma_common_float_shape_cb2dppumma_2wg {
  if (wg_cnt == 1) {
  // 1WG, activation stationary, dense or sparse.
  (wg_cnt == 0 &&
   cb2ppumma.kind inside {3'h0, 3'h1, 3'h3} &&
   cb2ppumma.ws == 1'b0) -> {
    // M=32 is only legal in WS mode.
    cb2ppumma.m_size inside {2, 4};
    cb2ppumma.n_size inside {[1:32]};
  }

  // 1WG, weight stationary, dense.
  (wg_cnt == 0 &&
   cb2ppumma.kind inside {3'h0, 3'h1, 3'h3} &&
   cb2ppumma.ws == 1'b1 &&
   cb2ppumma.sp == 1'b0) -> {
    cb2ppumma.m_size inside {1, 2, 4};
    cb2ppumma.n_size inside {8, 16, 32};
  }

  // 1WG, weight stationary, sparse: N=256 is not supported.
  (wg_cnt == 0 &&
   cb2ppumma.kind inside {3'h0, 3'h1, 3'h3} &&
   cb2ppumma.ws == 1'b1 &&
   cb2ppumma.sp == 1'b1) -> {
    cb2ppumma.m_size inside {1, 2, 4};
    cb2ppumma.n_size inside {8, 16};
  }

  // 2WG, activation stationary, dense or sparse.
  (wg_cnt == 1 &&
   cb2dppumma.kind inside {3'h0, 3'h1, 3'h3}) -> {
    cb2dppumma.ws == 1'b0;
    cb2dppumma.m_size inside {4, 8};
    cb2dppumma.n_size inside {[2:32]};
    (cb2dppumma.n_size % 2) == 0;
  }

  }
}

constraint c_umma_i8_shape_cb2dppumma_2wg {
  if (wg_cnt == 1) {
  // 1WG, activation stationary.
  // N={8,16,24,32,48,64,...,256}; step 16 when N>32.
  (wg_cnt == 0 &&
   cb2ppumma.kind == 3'h2 &&
   cb2ppumma.ws == 1'b0) -> {
    cb2ppumma.m_size inside {2, 4};
    ((cb2ppumma.n_size inside {1, 2, 3, 4}) ||
     ((cb2ppumma.n_size inside {[6:32]}) &&
      ((cb2ppumma.n_size % 2) == 0)));
  }

  // 1WG, weight stationary, dense.
  (wg_cnt == 0 &&
   cb2ppumma.kind == 3'h2 &&
   cb2ppumma.ws == 1'b1 &&
   cb2ppumma.sp == 1'b0) -> {
    cb2ppumma.m_size inside {1, 2, 4};
    cb2ppumma.n_size inside {8, 16, 32};
  }

  // 1WG, weight stationary, sparse.
  (wg_cnt == 0 &&
   cb2ppumma.kind == 3'h2 &&
   cb2ppumma.ws == 1'b1 &&
   cb2ppumma.sp == 1'b1) -> {
    cb2ppumma.m_size inside {1, 2, 4};
    cb2ppumma.n_size inside {8, 16};
  }

  // 2WG: N=32..256, step 32.
  (wg_cnt == 1 && cb2dppumma.kind == 3'h2) -> {
    cb2dppumma.ws == 1'b0;
    cb2dppumma.m_size inside {4, 8};
    cb2dppumma.n_size inside {[4:32]};
    (cb2dppumma.n_size % 4) == 0;
  }

  }
}

constraint c_umma_mx_shape_cb2dppumma_2wg {
  if (wg_cnt == 1) {
  // 1WG: M=128 only.
  (wg_cnt == 0 &&
   cb2ppumma.kind inside {3'h4, 3'h5}) -> {
    cb2ppumma.ws == 1'b0;
    cb2ppumma.m_size == 1;
    cb2ppumma.n_size inside {[1:32]};
  }

  // 2WG dense: M=128 or M=256.
  (wg_cnt == 1 &&
   cb2dppumma.kind inside {3'h4, 3'h5} &&
   cb2dppumma.sp == 1'b0) -> {
    cb2dppumma.ws == 1'b0;
    cb2dppumma.m_size inside {1, 2};
    cb2dppumma.n_size inside {[2:32]};
    (cb2dppumma.n_size % 2) == 0;
  }

  // 2WG sparse: only M=256 is supported.
  (wg_cnt == 1 &&
   cb2dppumma.kind inside {3'h4, 3'h5} &&
   cb2dppumma.sp == 1'b1) -> {
    cb2dppumma.ws == 1'b0;
    cb2dppumma.m_size == 2;
    cb2dppumma.n_size inside {[2:32]};
    (cb2dppumma.n_size % 2) == 0;
  }

  }
}

constraint c_umma_transpose_shape_cb2dppumma_2wg {
  if (wg_cnt == 1) {
  // i8 transposeB, 1WG: N=16..256, step 16.
  (wg_cnt == 0 &&
   cb2ppumma.kind == 3'h2 &&
   cb2ppumma.b_trans == 1'b1) -> {
    cb2ppumma.n_size inside {[2:32]};
    (cb2ppumma.n_size % 2) == 0;
  }

  // i8 transposeB, 2WG: N=32..256, step 32.
  (wg_cnt == 1 &&
   cb2dppumma.kind == 3'h2 &&
   cb2dppumma.b_trans == 1'b1) -> {
    cb2dppumma.n_size inside {[4:32]};
    (cb2dppumma.n_size % 4) == 0;
  }

  // mxf4 does not support transpose.
  (wg_cnt == 0 && cb2ppumma.kind == 3'h5) -> {
    cb2ppumma.a_trans == 1'b0;
    cb2ppumma.b_trans == 1'b0;
  }

  (wg_cnt == 1 && cb2dppumma.kind == 3'h5) -> {
    cb2dppumma.a_trans == 1'b0;
    cb2dppumma.b_trans == 1'b0;
  }

  }
}

constraint c_umma_block_scale_kind_cb2dppumma_2wg {
  if (wg_cnt == 1) {
  // Non-MX kinds do not use block scaling.
  (wg_cnt == 0 && cb2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3}) ->
    cb2ppumma.bs == 0;
  (wg_cnt == 1 && cb2dppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3}) ->
    cb2dppumma.bs == 0;

  // mxf8f6f4 supports 1xbs only.
  (wg_cnt == 0 && cb2ppumma.kind == 3'h4) -> cb2ppumma.bs == 1;
  (wg_cnt == 1 && cb2dppumma.kind == 3'h4) -> cb2dppumma.bs == 1;

  // mxf4 supports 2xbs or 4xbs.
  (wg_cnt == 0 && cb2ppumma.kind == 3'h5) ->
    cb2ppumma.bs inside {2, 3};
  (wg_cnt == 1 && cb2dppumma.kind == 3'h5) ->
    cb2dppumma.bs inside {2, 3};

  }
}

constraint c_umma_dmode_mb_lane_cb2dppumma_2wg {
  if (wg_cnt == 1) {
  // S-4x1-H: 1WG, M=64, ws=0; laneID can be 0 or 16.
  (wg_cnt == 0 &&
   cb2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3} &&
   cb2ppumma.ws == 1'b0 &&
   cb2ppumma.m_size == 2) ->
    cb2ppumma.d_mb_addr[31:16] inside {16'd0, 16'd16};

  // Every full-utilization 1WG d-mode requires laneID=0.
  (wg_cnt == 0 &&
   !(cb2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3} &&
     cb2ppumma.ws == 1'b0 &&
     cb2ppumma.m_size == 2)) ->
    cb2ppumma.d_mb_addr[31:16] == 16'd0;

  // D-4x1-H: 2WG, M=128, ws=0, sp=1; laneID can be 0 or 16.
  (wg_cnt == 1 &&
   cb2dppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3} &&
   cb2dppumma.m_size == 4 &&
   cb2dppumma.ws == 1'b0 &&
   cb2dppumma.sp == 1'b1) ->
    cb2dppumma.d_mb_addr[31:16] inside {16'd0, 16'd16};

  // Every full-utilization 2WG d-mode requires laneID=0.
  (wg_cnt == 1 &&
   !(cb2dppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3} &&
     cb2dppumma.m_size == 4 &&
     cb2dppumma.ws == 1'b0 &&
     cb2dppumma.sp == 1'b1)) ->
    cb2dppumma.d_mb_addr[31:16] == 16'd0;

  
// All active MB resources use the same laneID as matrix D.
  // Matrix D occupies N 32-bit MB columns.
  (wg_cnt == 0) ->
    cb2ppumma.d_mb_addr[15:0] + cb2ppumma.n_size * 8 <= 512;
  (wg_cnt == 1) ->
    cb2dppumma.d_mb_addr[15:0] + cb2dppumma.n_size * 8 <= 512;

  // Sparse metadata is active only when sp=1.
  (wg_cnt == 0 && cb2ppumma.sp == 1'b1) ->
    cb2ppumma.meta_mb_addr[31:16] == cb2ppumma.d_mb_addr[31:16];
  (wg_cnt == 1 && cb2dppumma.sp == 1'b1) ->
    cb2dppumma.meta_mb_addr[31:16] == cb2dppumma.d_mb_addr[31:16];

  // Matrix A has an MB laneID only when aloc=1 (A from MB).
//   (wg_cnt == 0 && cb2ppumma.aloc == 1'b1) ->
//     cb2ppumma.mb_addr[31:16] == cb2ppumma.d_mb_addr[31:16];
//   (wg_cnt == 1 && cb2dppumma.aloc == 1'b1) ->
//     cb2dppumma.mb_addr[31:16] == cb2dppumma.d_mb_addr[31:16];

  // SFA and SFB are active only when block scaling is enabled.
//   (wg_cnt == 0 && cb2ppumma.bs != 2'd0) -> {
//     cb2ppumma.sfa_mb_addr[31:16] == cb2ppumma.d_mb_addr[31:16];
//     cb2ppumma.sfb_mb_addr[31:16] == cb2ppumma.d_mb_addr[31:16];
//   }
//   (wg_cnt == 1 && cb2dppumma.bs != 2'd0) -> {
//     cb2dppumma.sfa_mb_addr[31:16] == cb2dppumma.d_mb_addr[31:16];
//     cb2dppumma.sfb_mb_addr[31:16] == cb2dppumma.d_mb_addr[31:16];
//   }

  }
}

constraint c_kind_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    (wg_cnt == 0) -> cb2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3, 3'h4, 3'h5};
    (wg_cnt == 1) -> cb2dppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3, 3'h4, 3'h5};

  }
}

constraint c_ws_wg_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    (wg_cnt == 0) -> cb2ppumma.ws inside {1'b0, 1'b1};
    (wg_cnt == 1) -> cb2dppumma.ws == 1'b0;
    (wg_cnt == 0 && cb2ppumma.kind inside {3'h4, 3'h5}) ->
        cb2ppumma.ws == 1'b0;

  }
}

constraint c_f16_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    // 1WG via cb2ppumma
    (wg_cnt == 0 && cb2ppumma.kind == 3'h0) -> {
        cb2ppumma.ws == 0 ->
            cb2ppumma.m_size inside {2, 4} &&
            cb2ppumma.n_size inside {[1:32]};
        cb2ppumma.ws == 1 ->
            cb2ppumma.m_size inside {1, 2, 4} &&
            cb2ppumma.n_size inside {8, 16, 32};
    }
    // 2WG via dppu2ppumma
    (wg_cnt == 1 && cb2dppumma.kind == 3'h0) -> {
        cb2dppumma.ws == 0 ->
            cb2dppumma.m_size inside {4, 8} &&
            cb2dppumma.n_size inside {[2:32]} &&
            (cb2dppumma.n_size % 2 == 0);
    }

  }
}

constraint c_tf32_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    (wg_cnt == 0 && cb2ppumma.kind == 3'h1) -> {
        cb2ppumma.ws == 0 ->
            cb2ppumma.m_size inside {2, 4} &&
            cb2ppumma.n_size inside {[1:32]};
        cb2ppumma.ws == 1 ->
            cb2ppumma.m_size inside {1, 2, 4} &&
            cb2ppumma.n_size inside {8, 16, 32};
    }
    (wg_cnt == 1 && cb2dppumma.kind == 3'h1) -> {
        cb2dppumma.ws == 0 ->
            cb2dppumma.m_size inside {4, 8} &&
            cb2dppumma.n_size inside {[2:32]} &&
            (cb2dppumma.n_size % 2 == 0);
    }

  }
}

constraint c_i8_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    // 1WG, activation stationary: N={8,16,24,32,48..256 step 16}.
    (wg_cnt == 0 && cb2ppumma.kind == 3'h2 && cb2ppumma.ws == 1'b0) -> {
        cb2ppumma.m_size inside {2, 4};
        ((cb2ppumma.n_size inside {1, 2, 3, 4}) ||
         ((cb2ppumma.n_size inside {[6:32]}) &&
          ((cb2ppumma.n_size % 2) == 0)));
    }
    // 1WG WS dense: N={64,128,256}.
    (wg_cnt == 0 && cb2ppumma.kind == 3'h2 &&
     cb2ppumma.ws == 1'b1 && cb2ppumma.sp == 1'b0) -> {
        cb2ppumma.m_size inside {1, 2, 4};
        cb2ppumma.n_size inside {8, 16, 32};
    }
    // 1WG WS sparse: N={64,128}.
    (wg_cnt == 0 && cb2ppumma.kind == 3'h2 &&
     cb2ppumma.ws == 1'b1 && cb2ppumma.sp == 1'b1) -> {
        cb2ppumma.m_size inside {1, 2, 4};
        cb2ppumma.n_size inside {8, 16};
    }
    // 2WG: N=32..256 step 32.
    (wg_cnt == 1 && cb2dppumma.kind == 3'h2) -> {
        cb2dppumma.ws == 1'b0;
        cb2dppumma.m_size inside {4, 8};
        cb2dppumma.n_size inside {[4:32]};
        (cb2dppumma.n_size % 4) == 0;
    }

  }
}

constraint c_f8f6f4_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    (wg_cnt == 0 && cb2ppumma.kind == 3'h3) -> {
        cb2ppumma.ws == 0 ->
            cb2ppumma.m_size inside {2, 4} &&
            cb2ppumma.n_size inside {[1:32]};
        cb2ppumma.ws == 1 ->
            cb2ppumma.m_size inside {1, 2, 4} &&
            cb2ppumma.n_size inside {8, 16, 32};
    }
    (wg_cnt == 1 && cb2dppumma.kind == 3'h3) -> {
        cb2dppumma.ws == 0 ->
            cb2dppumma.m_size inside {4, 8} &&
            cb2dppumma.n_size inside {[2:32]} &&
            (cb2dppumma.n_size % 2 == 0);
    }

  }
}

constraint c_mxf8f6f4_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    (wg_cnt == 0 && cb2ppumma.kind == 3'h4) -> {
        cb2ppumma.ws == 0 ->
            cb2ppumma.m_size == 1 &&
            cb2ppumma.n_size inside {[1:32]};
    }
    (wg_cnt == 1 && cb2dppumma.kind == 3'h4) -> {
        cb2dppumma.ws == 0 -> cb2dppumma.m_size inside {1, 2} &&
            cb2dppumma.n_size inside {[2:32]} &&
            (cb2dppumma.n_size % 2 == 0);
    }

  }
}

constraint c_mxf4_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    (wg_cnt == 0 && cb2ppumma.kind == 3'h5) -> {
        cb2ppumma.ws == 0 ->
            cb2ppumma.m_size == 1 &&
            cb2ppumma.n_size inside {[1:32]};
    }
    (wg_cnt == 1 && cb2dppumma.kind == 3'h5) -> {
        cb2dppumma.ws == 0 -> cb2dppumma.m_size inside {1, 2} &&
            cb2dppumma.n_size inside {[2:32]} &&
            (cb2dppumma.n_size % 2 == 0);
    }

  }
}

constraint c_type_compat_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    // 1WG via cb2ppumma
    (wg_cnt == 0 && cb2ppumma.kind == 3'h0) -> {
        cb2ppumma.a_type inside {3'd0, 3'd1};
        cb2ppumma.b_type inside {3'd0, 3'd1};
        cb2ppumma.d_type inside {2'd0, 2'd1};
    }
    (wg_cnt == 0 && cb2ppumma.kind == 3'h1) -> {
        cb2ppumma.a_type == 3'd2;
        cb2ppumma.b_type == 3'd2;
        cb2ppumma.d_type == 2'd1;
    }
    (wg_cnt == 0 && cb2ppumma.kind == 3'h2) -> {
        cb2ppumma.a_type inside {3'd0, 3'd1};
        cb2ppumma.b_type inside {3'd0, 3'd1};
        cb2ppumma.d_type == 2'd2;
    }
    (wg_cnt == 0 && cb2ppumma.kind inside {3'h3, 3'h4}) -> {
        cb2ppumma.a_type inside {3'd0, 3'd1, 3'd3, 3'd4, 3'd5};
        cb2ppumma.b_type inside {3'd0, 3'd1, 3'd3, 3'd4, 3'd5};
        cb2ppumma.d_type == 2'd1;
    }
    (wg_cnt == 0 && cb2ppumma.kind == 3'h5) -> {
        cb2ppumma.a_type == 3'd1;
        cb2ppumma.b_type == 3'd1;
        cb2ppumma.d_type == 2'd1;
    }
    // 2WG via dppu2ppumma
    (wg_cnt == 1 && cb2dppumma.kind == 3'h0) -> {
        cb2dppumma.a_type inside {3'd0, 3'd1};
        cb2dppumma.b_type inside {3'd0, 3'd1};
        cb2dppumma.d_type inside {2'd0, 2'd1};
    }
    (wg_cnt == 1 && cb2dppumma.kind == 3'h1) -> {
        cb2dppumma.a_type == 3'd2;
        cb2dppumma.b_type == 3'd2;
        cb2dppumma.d_type == 2'd1;
    }
    (wg_cnt == 1 && cb2dppumma.kind == 3'h2) -> {
        cb2dppumma.a_type inside {3'd0, 3'd1};
        cb2dppumma.b_type inside {3'd0, 3'd1};
        cb2dppumma.d_type == 2'd2;
    }
    (wg_cnt == 1 && cb2dppumma.kind inside {3'h3, 3'h4}) -> {
        cb2dppumma.a_type inside {3'd0, 3'd1, 3'd3, 3'd4, 3'd5};
        cb2dppumma.b_type inside {3'd0, 3'd1, 3'd3, 3'd4, 3'd5};
        cb2dppumma.d_type == 2'd1;
    }
    (wg_cnt == 1 && cb2dppumma.kind == 3'h5) -> {
        cb2dppumma.a_type == 3'd1;
        cb2dppumma.b_type == 3'd1;
        cb2dppumma.d_type == 2'd1;
    }

  }
}

constraint c_b_keep_reuse_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    // 1WG
    (wg_cnt == 0 && cb2ppumma.ws == 1'b0) -> {
        cb2ppumma.b_keep == 1'b0;
        cb2ppumma.b_reuse == 1'b0;
    }
    (wg_cnt == 0 && cb2ppumma.b_reuse == 1'b1) -> {
        cb2ppumma.b_keep == 1'b1;
        cb2ppumma.bs == 0;
    }
    // 2WG (ws is always 0)
    (wg_cnt == 1) -> {
        cb2dppumma.b_keep == 1'b0;
        cb2dppumma.b_reuse == 1'b0;
    }

  }
}

constraint c_b_buf_sel_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    (wg_cnt == 0 && cb2ppumma.ws == 1'b0) -> cb2ppumma.b_buf_sel == 0;
    (wg_cnt == 1) -> cb2dppumma.b_buf_sel == 0;

  }
}

constraint c_a_keep_reuse_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    (wg_cnt == 0 && cb2ppumma.a_reuse == 1'b1) -> cb2ppumma.a_keep == 1'b1;
    (wg_cnt == 1 && cb2dppumma.a_reuse == 1'b1) -> cb2dppumma.a_keep == 1'b1;

  }
}

constraint c_bs_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    (wg_cnt == 0 && cb2ppumma.bs != 0) -> cb2ppumma.b_reuse == 0;
    (wg_cnt == 1 && cb2dppumma.bs != 0) -> cb2dppumma.b_reuse == 0;

  }
}

constraint c_dscale_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    (wg_cnt == 0 && !(cb2ppumma.kind inside {3'h0, 3'h1})) -> cb2ppumma.dscale == 0;
    (wg_cnt == 1 && !(cb2dppumma.kind inside {3'h0, 3'h1})) -> cb2dppumma.dscale == 0;

  }
}

constraint c_int_clamp_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    (wg_cnt == 0 && cb2ppumma.kind != 3'h2) -> cb2ppumma.int_clamp == 0;
    (wg_cnt == 1 && cb2dppumma.kind != 3'h2) -> cb2dppumma.int_clamp == 0;

  }
}

constraint c_max_shift_cb2dppumma_2wg {
  solve wg_cnt before cb2ppumma.max_shift, cb2dppumma.max_shift;
  if (wg_cnt == 1) {



  // maxShift is disabled outside 1WG WS mode.
  (wg_cnt == 0 && cb2ppumma.ws == 1'b0) ->
    cb2ppumma.max_shift == 2'd0;
  (wg_cnt == 1) ->
    cb2dppumma.max_shift == 2'd0;

  // M=32 supports semantic maxShift {0,8,16}.
  (wg_cnt == 0 && cb2ppumma.ws == 1'b1 &&
   cb2ppumma.m_size == 1) ->
    cb2ppumma.max_shift inside {2'd0, 2'd1, 2'd2};

  // M=64/128 supports semantic maxShift {0,8,16,32}.
  (wg_cnt == 0 && cb2ppumma.ws == 1'b1 &&
   cb2ppumma.m_size inside {2, 4}) ->
    cb2ppumma.max_shift inside {2'd0, 2'd1, 2'd2, 2'd3};

  // Defensive default; legal shape constraints normally exclude this case.
  (wg_cnt == 0 && cb2ppumma.ws == 1'b1 &&
   !(cb2ppumma.m_size inside {1, 2, 4})) ->
    cb2ppumma.max_shift == 2'd0;

  // 8-bit data types do not support semantic maxShift=8 (max_shift==1).
  // 8-bit B: i8 (kind 2, any b_type), f8f6f4/mxf8f6f4 (kind 3/4) with an
  // 8-bit b_type (E4M3/E5M2 = 3'd0/3'd1). This restriction is independent of
  // b_trans (applies also when B is not transposed).
  (wg_cnt == 0 &&
   (cb2ppumma.kind inside {3'h2 ,3'h3, 3'h4,3'h5}) &&
   (cb2ppumma.b_trans inside {3'd0, 3'd1})
    ) ->
    cb2ppumma.max_shift != 2'd1;

  }
}

constraint c_i8_transpose_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    (wg_cnt == 0 && cb2ppumma.kind inside{3'h2, 3'h3, 3'h4, 3'h5} && cb2ppumma.b_trans == 1'b1) -> {
        cb2ppumma.n_size inside {[2:32]};
        (cb2ppumma.n_size % 2) == 0;
    }
    (wg_cnt == 1 && cb2dppumma.kind inside{3'h2, 3'h3, 3'h4, 3'h5}  && cb2dppumma.b_trans == 1'b1) -> {
        cb2dppumma.n_size inside {[4:32]};
        (cb2dppumma.n_size % 4) == 0;
    }

  }
}

constraint c_sp_sel_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    (wg_cnt == 0 && cb2ppumma.sp == 0) -> cb2ppumma.sp_sel == 0;
    (wg_cnt == 1 && cb2dppumma.sp == 0) -> cb2dppumma.sp_sel == 0;

  }
}

constraint c_d_mb_addr_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    // 1WG
    (wg_cnt == 0) -> {
        cb2ppumma.d_mb_addr[15:0]  + (cb2ppumma.n_size * 8) <= 512;
        cb2ppumma.d_mb_addr[31:16] inside {16'd0, 16'd16};
        (!(cb2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3} &&
          cb2ppumma.ws == 1'b0 &&
          cb2ppumma.m_size == 2)) ->
            cb2ppumma.d_mb_addr[31:16] == 16'd0;
    }
    // 2WG
    (wg_cnt == 1) -> {
        cb2dppumma.d_mb_addr[15:0]  + (cb2dppumma.n_size * 8) <= 512;
        cb2dppumma.d_mb_addr[31:16] inside {16'd0, 16'd16};
        (!(cb2dppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3} &&
          cb2dppumma.m_size == 4 &&
          cb2dppumma.ws == 1'b0 &&
          cb2dppumma.sp == 1'b1)) ->
            cb2dppumma.d_mb_addr[31:16] == 16'd0;
    }

  }
}

constraint c_a_ls_desc_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    (wg_cnt == 0) -> {
        cb2ppumma.a_ls_desc[15:14]   == 2'b00;
        cb2ppumma.a_ls_desc[31:30]   == 2'b00;
        cb2ppumma.a_ls_desc[60:46]   == 15'b0;
        cb2ppumma.a_ls_desc[63:61]   inside {3'b000, 3'b001, 3'b010, 3'b011, 3'b100};
        cb2ppumma.a_ls_desc[29:16]   > 0;
        cb2ppumma.a_ls_desc[45:32]   > 0;
        cb2ppumma.a_ls_desc[13:0]    + 3 * cb2ppumma.a_ls_desc[29:16] < 512;
        cb2ppumma.a_ls_desc[13:0]    + 3 * cb2ppumma.a_ls_desc[45:32] < 512;
        cb2ppumma.b_ls_desc[15:14]   == 2'b00;
        cb2ppumma.b_ls_desc[31:30]   == 2'b00;
        cb2ppumma.b_ls_desc[60:46]   == 15'b0;
        cb2ppumma.b_ls_desc[63:61]   inside {3'b000, 3'b001, 3'b010, 3'b011, 3'b100};
        cb2ppumma.b_ls_desc[29:16]   > 0;
        cb2ppumma.b_ls_desc[45:32]   > 0;
        cb2ppumma.b_ls_desc[13:0]    + 3 * cb2ppumma.b_ls_desc[29:16] < 512;
        cb2ppumma.b_ls_desc[13:0]    + 3 * cb2ppumma.b_ls_desc[45:32] < 512;
        // RTL: swizzle-enabled K-major (trans=0, sw!=0) -> LBO fixed to 16B (>>4 = 1)
        (cb2ppumma.a_ls_desc[63:61] != 3'b000 && cb2ppumma.a_trans == 0) ->
            cb2ppumma.a_ls_desc[29:16] == 14'd1;
        (cb2ppumma.b_ls_desc[63:61] != 3'b000 && cb2ppumma.b_trans == 0) ->
            cb2ppumma.b_ls_desc[29:16] == 14'd1;
    }
    (wg_cnt == 1) -> {
        cb2dppumma.a_ls_desc[15:14]   == 2'b00;
        cb2dppumma.a_ls_desc[31:30]   == 2'b00;
        cb2dppumma.a_ls_desc[60:46]   == 15'b0;
        cb2dppumma.a_ls_desc[63:61]   inside {3'b000, 3'b001, 3'b010, 3'b011, 3'b100};
        cb2dppumma.a_ls_desc[29:16]   > 0;
        cb2dppumma.a_ls_desc[45:32]   > 0;
        cb2dppumma.a_ls_desc[13:0]    + 3 * cb2dppumma.a_ls_desc[29:16] < 512;
        cb2dppumma.a_ls_desc[13:0]    + 3 * cb2dppumma.a_ls_desc[45:32] < 512;
        cb2dppumma.b_ls_desc[15:14]   == 2'b00;
        cb2dppumma.b_ls_desc[31:30]   == 2'b00;
        cb2dppumma.b_ls_desc[60:46]   == 15'b0;
        cb2dppumma.b_ls_desc[63:61]   inside {3'b000, 3'b001, 3'b010, 3'b011, 3'b100};
        cb2dppumma.b_ls_desc[29:16]   > 0;
        cb2dppumma.b_ls_desc[45:32]   > 0;
        cb2dppumma.b_ls_desc[13:0]    + 3 * cb2dppumma.b_ls_desc[29:16] < 512;
        cb2dppumma.b_ls_desc[13:0]    + 3 * cb2dppumma.b_ls_desc[45:32] < 512;
        (cb2dppumma.a_ls_desc[63:61] != 3'b000 && cb2dppumma.a_trans == 0) ->
            cb2dppumma.a_ls_desc[29:16] == 14'd1;
        (cb2dppumma.b_ls_desc[63:61] != 3'b000 && cb2dppumma.b_trans == 0) ->
            cb2dppumma.b_ls_desc[29:16] == 14'd1;
    }

  }
}

constraint c_narrow_type_stride_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    // 1WG: f8f6f4 (kind 3) with a_type/b_type in {3,4,5} = 6bit/4bit sources.
    (wg_cnt == 0 &&
     cb2ppumma.kind == 3'h3 &&
     cb2ppumma.a_type inside {3'd3, 3'd4, 3'd5}) -> {
        cb2ppumma.a_ls_desc[29:16] % 4 == 0;
        cb2ppumma.a_ls_desc[45:32] % 4 == 0;
        cb2ppumma.a_ls_desc[29:16] >= 4;
        cb2ppumma.a_ls_desc[45:32] >= 4;
    }
    (wg_cnt == 0 &&
     cb2ppumma.kind == 3'h3 &&
     cb2ppumma.b_type inside {3'd3, 3'd4, 3'd5}) -> {
        cb2ppumma.b_ls_desc[29:16] % 4 == 0;
        cb2ppumma.b_ls_desc[45:32] % 4 == 0;
        cb2ppumma.b_ls_desc[29:16] >= 4;
        cb2ppumma.b_ls_desc[45:32] >= 4;
    }

    // 1WG: mxf8f6f4 (kind 4) and mxf4 (kind 5) are always 6bit/4bit inputs.
    (wg_cnt == 0 && cb2ppumma.kind inside {3'h4, 3'h5}) -> {
        cb2ppumma.a_ls_desc[29:16] % 4 == 0;
        cb2ppumma.a_ls_desc[45:32] % 4 == 0;
        cb2ppumma.a_ls_desc[29:16] >= 4;
        cb2ppumma.a_ls_desc[45:32] >= 4;
        cb2ppumma.b_ls_desc[29:16] % 4 == 0;
        cb2ppumma.b_ls_desc[45:32] % 4 == 0;
        cb2ppumma.b_ls_desc[29:16] >= 4;
        cb2ppumma.b_ls_desc[45:32] >= 4;
    }

    // 2WG: f8f6f4 (kind 3) with 6bit/4bit a_type/b_type.
    (wg_cnt == 1 &&
     cb2dppumma.kind == 3'h3 &&
     cb2dppumma.a_type inside {3'd3, 3'd4, 3'd5}) -> {
        cb2dppumma.a_ls_desc[29:16] % 4 == 0;
        cb2dppumma.a_ls_desc[45:32] % 4 == 0;
        cb2dppumma.a_ls_desc[29:16] >= 4;
        cb2dppumma.a_ls_desc[45:32] >= 4;
    }
    (wg_cnt == 1 &&
     cb2dppumma.kind == 3'h3 &&
     cb2dppumma.b_type inside {3'd3, 3'd4, 3'd5}) -> {
        cb2dppumma.b_ls_desc[29:16] % 4 == 0;
        cb2dppumma.b_ls_desc[45:32] % 4 == 0;
        cb2dppumma.b_ls_desc[29:16] >= 4;
        cb2dppumma.b_ls_desc[45:32] >= 4;
    }

    // 2WG: mxf8f6f4 (kind 4) and mxf4 (kind 5).
    (wg_cnt == 1 && cb2dppumma.kind inside {3'h4, 3'h5}) -> {
        cb2dppumma.a_ls_desc[29:16] % 4 == 0;
        cb2dppumma.a_ls_desc[45:32] % 4 == 0;
        cb2dppumma.a_ls_desc[29:16] >= 4;
        cb2dppumma.a_ls_desc[45:32] >= 4;
        cb2dppumma.b_ls_desc[29:16] % 4 == 0;
        cb2dppumma.b_ls_desc[45:32] % 4 == 0;
        cb2dppumma.b_ls_desc[29:16] >= 4;
        cb2dppumma.b_ls_desc[45:32] >= 4;
    }

  }
}

constraint c_mb_addrs_cb2dppumma_2wg {
  if (wg_cnt == 1) {
    // 1WG
    (wg_cnt == 0) -> {
        opcode inside {OPCODE_G_LDLSTMB, OPCODE_G_MBSHIFT} -> {
            // g_ldlstmb: mb_addr does not require 8-byte alignment (mb_addr % 8 == 0 not needed)
            cb2ppumma.mb_addr[15:0]  < 512;
            cb2ppumma.mb_addr[31:16] inside {16'd0, 16'd16};
        }
        opcode == OPCODE_G_UMMA -> {
            cb2ppumma.meta_mb_addr[31:16] inside {16'd0, 16'd16};
            cb2ppumma.sfa_mb_addr[31:16]  inside {16'd0, 16'd16};
            cb2ppumma.sfb_mb_addr[31:16]  inside {16'd0, 16'd16};
            cb2ppumma.d_mb_addr[31:16]    inside {16'd0, 16'd16};

            // Half utilization (S-4x1-H) is the only 1WG d-mode that admits
            // laneID=16; every full d-mode keeps all active MB resources on
            // lane 0.
            (!(cb2ppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3} &&
              cb2ppumma.ws == 1'b0 &&
              cb2ppumma.m_size == 2)) -> {
                cb2ppumma.meta_mb_addr[31:16] == 16'd0;
                cb2ppumma.sfa_mb_addr[31:16]  == 16'd0;
                cb2ppumma.sfb_mb_addr[31:16]  == 16'd0;
            }

            cb2ppumma.meta_mb_addr[15:0] < 512;
            cb2ppumma.sfa_mb_addr[15:0]  < 512;
            cb2ppumma.sfb_mb_addr[15:0]  < 512;
            
            // ISA: meta laneID must match A and D laneID
            cb2ppumma.meta_mb_addr[31:16] == cb2ppumma.d_mb_addr[31:16];
        }

    }
    // 2WG
    (wg_cnt == 1) -> {
        opcode == OPCODE_G_MBSHIFT -> {
            // G_MBSHIFT is not partition-local: it shifts eight columns across
            // the lanes of whichever 32-lane QPPU partition the laneID selects,
            // so all four partition starts (0/32/64/96) are legal. The laneID
            // reaches the QPPU verbatim through
            // ppu2qppu_umma_mbshift_info.mb_address, and neither depchk
            // (mbshift WAR/RAW compare only mb_addr[15:0]) nor the checker
            // validates it, so all four values are reachable. G_LDLSTMB keeps
            // {0,16}: it is partition-local (ISA-B0063 uses laneID[4:0]) with a
            // 0/16 half-lane select.
            cb2dppumma.mb_addr[15:0]  < 512;
            cb2dppumma.mb_addr[31:16] inside {16'd0, 16'd32, 16'd64, 16'd96};
        }
        opcode == OPCODE_G_LDLSTMB -> {
            cb2dppumma.mb_addr[15:0]  < 512;
            cb2dppumma.mb_addr[31:16] inside {16'd0, 16'd16};
        }
        opcode == OPCODE_G_UMMA -> {
            cb2dppumma.meta_mb_addr[31:16] inside {16'd0, 16'd16};
            cb2dppumma.sfa_mb_addr[31:16]  inside {16'd0, 16'd16};
            cb2dppumma.sfb_mb_addr[31:16]  inside {16'd0, 16'd16};
            cb2dppumma.d_mb_addr[31:16]    inside {16'd0, 16'd16};

            // Half utilization (D-4x1-H) is the only 2WG d-mode that admits
            // laneID=16; dense M=128 (D-2x2-F) and M=256 keep lane 0.
            (!(cb2dppumma.kind inside {3'h0, 3'h1, 3'h2, 3'h3} &&
              cb2dppumma.m_size == 4 &&
              cb2dppumma.ws == 1'b0 &&
              cb2dppumma.sp == 1'b1)) -> {
                cb2dppumma.meta_mb_addr[31:16] == 16'd0;
                cb2dppumma.sfa_mb_addr[31:16]  == 16'd0;
                cb2dppumma.sfb_mb_addr[31:16]  == 16'd0;
            }

            cb2dppumma.meta_mb_addr[15:0] < 512;
            cb2dppumma.sfa_mb_addr[15:0]  < 512;
            cb2dppumma.sfb_mb_addr[15:0]  < 512;
            cb2dppumma.meta_mb_addr[31:16] == cb2dppumma.d_mb_addr[31:16];
        }

    }

  }
}

constraint c_column_mask_cb2dppumma_2wg {
  if (wg_cnt == 1) {
  // Same unit rule as c_column_mask: max_shift decodes to {0,8,16,32}
  // columns and columnShift may equal it (RTL column_shift_check_* use <=).
  (cb2dppumma.max_shift == 2'd0) -> cb2dppumma.mask_data[61:56] <= 6'd0;
  (cb2dppumma.max_shift == 2'd1) -> cb2dppumma.mask_data[61:56] <= 6'd8;
  (cb2dppumma.max_shift == 2'd2) -> cb2dppumma.mask_data[61:56] <= 6'd16;
  (cb2dppumma.max_shift == 2'd3) -> cb2dppumma.mask_data[61:56] <= 6'd32;
  (cb2ppumma.max_shift == 2'd0) -> cb2ppumma.mask_data[61:56] <= 6'd0;
  (cb2ppumma.max_shift == 2'd1) -> cb2ppumma.mask_data[61:56] <= 6'd8;
  (cb2ppumma.max_shift == 2'd2) -> cb2ppumma.mask_data[61:56] <= 6'd16;
  (cb2ppumma.max_shift == 2'd3) -> cb2ppumma.mask_data[61:56] <= 6'd32;

  }
}

constraint c_umma_data_type_cb2dppumma_2wg {
  if (wg_cnt == 1) {

    // 1WG: cb2ppumma
    (wg_cnt == 0 && cb2ppumma.kind == 3'h0) ->
        data_type == UMMA_BIT16;

    (wg_cnt == 0 && cb2ppumma.kind == 3'h1) ->
        data_type == UMMA_BIT32;

    (wg_cnt == 0 &&
     cb2ppumma.kind inside {3'h2, 3'h3, 3'h4}) ->
        data_type == UMMA_BIT8;

    (wg_cnt == 0 && cb2ppumma.kind == 3'h5) ->
        data_type == UMMA_BIT4;

    // 2WG: dppu2ppumma
    (wg_cnt == 1 && cb2dppumma.kind == 3'h0) ->
    data_type == UMMA_BIT16;
    (wg_cnt == 1 && cb2dppumma.kind == 3'h1) ->
    data_type == UMMA_BIT32;
    (wg_cnt == 1 &&
    cb2dppumma.kind inside {3'h2, 3'h3, 3'h4}) ->
    data_type == UMMA_BIT8;
    (wg_cnt == 1 && cb2dppumma.kind == 3'h5) ->
    data_type == UMMA_BIT4;

  }
}

constraint c_ldlstmb_shape_multicast_cb2dppumma_2wg {
  if (wg_cnt == 1) {

    // ------------------------------------------------------------
    // 1WG: cb2ppumma
    // ------------------------------------------------------------
    if (wg_cnt == 1'b0 &&
        opcode == OPCODE_G_LDLSTMB) {

        cb2ppumma.shape inside {
            UMMA_SHAPE_128x256,
            UMMA_SHAPE_4x256,
            UMMA_SHAPE_128x128,
            UMMA_SHAPE_64x128,
            UMMA_SHAPE_32x128
        };

        cb2ppumma.multicast inside {
            noneMulticast,
            psce2x2_02_13,
            psce2x2_01_23,
            psce1x4
        };

        cb2ppumma.shape inside {
            UMMA_SHAPE_128x256,
            UMMA_SHAPE_4x256,
            UMMA_SHAPE_128x128
        } -> cb2ppumma.multicast == noneMulticast;

        cb2ppumma.shape == UMMA_SHAPE_64x128 ->
            cb2ppumma.multicast inside {
                psce2x2_02_13,
                psce2x2_01_23
     
            };

        cb2ppumma.shape == UMMA_SHAPE_32x128 ->
            cb2ppumma.multicast inside {
              psce1x4

            };
    }

    // ------------------------------------------------------------
    // 2WG: dppu2ppumma
    // ------------------------------------------------------------
    if (wg_cnt == 1'b1 &&
        opcode == OPCODE_G_LDLSTMB) {

        cb2dppumma.shape inside {
            UMMA_SHAPE_128x256,
            UMMA_SHAPE_4x256,
            UMMA_SHAPE_128x128,
            UMMA_SHAPE_64x128,
            UMMA_SHAPE_32x128
        };

        cb2dppumma.multicast inside {
            noneMulticast,
            psce2x2_02_13,
            psce2x2_01_23,
            psce1x4
        };

        cb2dppumma.shape inside {
            UMMA_SHAPE_128x256,
            UMMA_SHAPE_4x256,
            UMMA_SHAPE_128x128
        } -> cb2dppumma.multicast == noneMulticast;

        cb2dppumma.shape == UMMA_SHAPE_64x128 ->
            cb2dppumma.multicast inside {
                psce2x2_02_13,
                psce2x2_01_23

            };

        cb2dppumma.shape == UMMA_SHAPE_32x128 ->
            cb2dppumma.multicast inside {
              psce1x4

            };
    }

  }
}

constraint c_umma_swizzle_cb2dppumma_2wg {
  if (wg_cnt == 1) {
  cb2ppumma.ls_desc[63:61] inside {0,1,2,4,6};
  cb2ppumma.b_ls_desc[63:61] inside {0,1,2,4,6};
  cb2dppumma.ls_desc[63:61] inside {0,1,2,4,6};
  cb2dppumma.b_ls_desc[63:61] inside {0,1,2,4,6};

  }
}

constraint c_umma_b_decompress_cb2dppumma_2wg {
  solve wg_cnt before cb2dppumma.decompress;
  solve cb2dppumma.kind before cb2dppumma.decompress;
  solve cb2dppumma.b_type before cb2dppumma.decompress;
  if (wg_cnt == 1) {









    if (wg_cnt == 1'b0) {
        if (opcode == OPCODE_G_LDLSTMB) {
            // g_ldlstmb: kind/b_type are not in the instruction encoding;
            // decompress is a standalone operand, keep it unconstrained.
        }
        else if (cb2ppumma.kind inside {
            pscvf16,
            pscvtf32,
            pscvI8
        }) {
            cb2ppumma.decompress == 2'd0;
        }
        else if (cb2ppumma.kind inside {
            pscvf8f6f4,
            pscvmxf8f6f4
        }) {
            cb2ppumma.b_type inside {
                3'd0,
                3'd1,
                3'd3,
                3'd4,
                3'd5
            };

            if (cb2ppumma.b_type inside {
                3'd0,
                3'd1
            }) {
                cb2ppumma.decompress == 2'd0;
            }
            else if (cb2ppumma.b_type inside {
                3'd3,
                3'd4
            }) {
                cb2ppumma.decompress == 2'd1;
            }
            else {
                cb2ppumma.decompress == 2'd2;
            }
        }
        else if (cb2ppumma.kind == pscvmxf4) {
            cb2ppumma.decompress == 0;
            cb2ppumma.b_type == 3'd1;
        }
    }

    if (wg_cnt == 1'b1) {
        if (opcode == OPCODE_G_LDLSTMB) {
            // g_ldlstmb: kind/b_type are not in the instruction encoding;
            // decompress is a standalone operand, keep it unconstrained.
        }
        else if (cb2dppumma.kind inside {
            pscvf16,
            pscvtf32,
            pscvI8
        }) {
            cb2dppumma.decompress == 2'd0;
        }
        else if (cb2dppumma.kind inside {
            pscvf8f6f4,
            pscvmxf8f6f4
        }) {
            cb2dppumma.b_type inside {
                3'd0,
                3'd1,
                3'd3,
                3'd4,
                3'd5
            };

            if (cb2dppumma.b_type inside {
                3'd0,
                3'd1
            }) {
                cb2dppumma.decompress == 2'd0;
            }
            else if (cb2dppumma.b_type inside {
                3'd3,
                3'd4
            }) {
                cb2dppumma.decompress == 2'd1;
            }
            else {
                cb2dppumma.decompress == 2'd2;
            }
        }
        else if (cb2dppumma.kind == pscvmxf4) {
            cb2dppumma.b_type == 3'd1;
            cb2dppumma.decompress == 0;
        }
    }

  }
}
