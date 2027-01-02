`timescale 1ns/1ps
//============================================================================//
// tb_slave_async : kiem tra spi_slave_top voi master gia lap "bit-bang"
//   - sclk/mosi/ss_n doi tai thoi diem KHONG dong bo voi i_clk (chu ky le)
//   - 4 mode x MSB/LSB x nhieu nbits
//   - underrun (gui default), frame_err (ss_n len giua word), overrun RX,
//     nhieu word lien tiep trong 1 lan ss_n thap (cont)
//   - quet nua chu ky sclk de tim ti le f_clk / f_sclk toi thieu
//   Chay: ./Vtb_slave_async +seed=N
//============================================================================//
module tb_slave_async #(parameter bit STANDALONE = 1);   // tb_all dat = 0
  bit tb_done = 0;   // tb_all doc co nay
  logic clk = 0, rst = 1;
  always #5 clk = ~clk;          // 100 MHz

  logic        cpol = 0, cpha = 0, lsb = 0;
  logic [5:0]  nbits = 6'd7;
  logic [63:0] def = 64'h0123_4567_89AB_CDEF;
  logic        wr = 0;  logic [63:0] wd = '0;
  wire         txf;
  logic        rd = 0;  wire [63:0] rdd;
  wire         rxe, busy, ovr, und, ferr;
  logic        clr = 0;
  logic        sclk = 0, mosi = 0, ss_n = 1;
  wire         miso, oe;

  spi_slave_top dut (
    .i_clk(clk), .i_rst(rst), .i_cpol(cpol), .i_cpha(cpha), .i_lsb_first(lsb), .i_nbits(nbits),
    .i_default_tx(def), .i_wr(wr), .i_wr_data(wd), .o_tx_full(txf),
    .i_rd(rd), .o_rd_data(rdd), .o_rx_empty(rxe),
    .o_busy(busy), .o_rx_overrun(ovr), .o_tx_underrun(und), .o_frame_err(ferr), .i_clr_flags(clr),
    .i_sclk(sclk), .i_mosi(mosi), .i_ss_n(ss_n), .o_miso(miso), .o_miso_oe(oe)
  );

  real H = 70.0;                 // nua chu ky sclk (ns)
  int  errors = 0, quiet = 0;

  function automatic void err(input string m);
    if (!quiet) begin errors++; if (errors <= 30) $display("[%0t] ERROR: %s", $time, m); end
    else errors++;
  endfunction

  function automatic logic [63:0] mask_n(input int n);
    mask_n = (n >= 64) ? 64'hFFFF_FFFF_FFFF_FFFF : ((64'd1 << n) - 64'd1);
  endfunction
  function automatic logic [63:0] rnd64();
    rnd64 = {$urandom, $urandom};
  endfunction

  task automatic ck(input int n = 1);
    repeat (n) @(posedge clk);
    #1;
  endtask

  task automatic push(input logic [63:0] d);
    wd = d; wr = 1; ck(); wr = 0;
  endtask

  task automatic pop(output logic [63:0] d);
    d = rdd; rd = 1; ck(); rd = 0; ck();
  endtask

  task automatic clrf();
    clr = 1; ck(); clr = 0; ck(2);
  endtask

  // gui/nhan 1 word; abort_after >= 0: dung sau chung ay bit (khong gui het)
  task automatic bb_word(input logic [63:0] tx, input int n, input int abort_after, output logic [63:0] rx);
    logic bt, br;
    rx = '0;
    for (int k = 0; k < n; k++) begin
      if (abort_after >= 0 && k == abort_after) return;
      bt = lsb ? tx[k] : tx[n - 1 - k];
      if (!cpha) begin
        mosi = bt; #(H); br = miso; sclk = ~cpol; #(H); sclk = cpol;
      end else begin
        #(H); sclk = ~cpol; mosi = bt; #(H); br = miso; sclk = cpol;
      end
      if (lsb) rx[k] = br; else rx = {rx[62:0], br};
    end
  endtask

  task automatic frame_begin();
    sclk = cpol; #($urandom_range(0, 9) * 1.0 + 0.37);
    ss_n = 0; #(60.0);
  endtask
  task automatic frame_end();
    #(H); ss_n = 1; #(80.0);
  endtask

  // 1 giao dich day du: slave preload sdata, master gui mdata. Kiem tra hai chieu
  task automatic txn(input int n, input logic [63:0] mdata, input logic [63:0] sdata, input bit preload);
    logic [63:0] rx, got;
    nbits = n - 1;
    ck(3);
    if (preload) push(sdata);
    ck(2);
    frame_begin();
    bb_word(mdata, n, -1, rx);
    frame_end();
    ck(20);
    if (rx !== ((preload ? sdata : def) & mask_n(n)))
      err($sformatf("miso sai (cpol=%b cpha=%b lsb=%b n=%0d H=%0.0f): got %h exp %h",
                    cpol, cpha, lsb, n, H, rx, (preload ? sdata : def) & mask_n(n)));
    if (rxe) err($sformatf("RX FIFO rong (cpol=%b cpha=%b lsb=%b n=%0d)", cpol, cpha, lsb, n));
    else begin
      pop(got);
      if (got !== (mdata & mask_n(n)))
        err($sformatf("mosi sai (cpol=%b cpha=%b lsb=%b n=%0d H=%0.0f): got %h exp %h",
                      cpol, cpha, lsb, n, H, got, mdata & mask_n(n)));
    end
  endtask

  int nfail;
  task automatic basic_all(input bit quick);
    int ns [4] = '{1, 8, 13, 64};
    for (int mode = 0; mode < 4; mode++)
      for (int l = 0; l < 2; l++)
        for (int i = 0; i < (quick ? 2 : 4); i++) begin
          cpol = mode[1]; cpha = mode[0]; lsb = l;
          clrf();
          txn(ns[i], rnd64(), rnd64(), 1);
        end
  endtask

  initial begin
    logic [63:0] a, b, c, rx, got;
    int seed;
    if (!$value$plusargs("seed=%d", seed)) seed = 1;
    void'($urandom(seed));
    $display("tb_slave_async: seed=%0d", seed);
    rst = 1; ck(5); rst = 0; ck(5);

    // ---- 1. Co ban: 4 mode x MSB/LSB x nbits ----
    H = 70.0;
    basic_all(0);
    $display("[1] co ban 4 mode x 2 thu tu x 4 do rong: errors=%0d", errors);

    // ---- 2. Underrun: khong preload -> gui default ----
    for (int mode = 0; mode < 4; mode++) begin
      cpol = mode[1]; cpha = mode[0]; lsb = mode[0] ^ mode[1];
      clrf();
      txn(16, rnd64(), 64'h0, 0);
      if (!und) err("underrun: o_tx_underrun khong len");
      clrf();
      if (und)  err("underrun: clear khong xoa co");
    end
    $display("[2] underrun: errors=%0d", errors);

    // ---- 3. Frame error: ss_n len giua word ----
    for (int mode = 0; mode < 4; mode++) begin
      for (int k = 1; k < 8; k += 3) begin
        cpol = mode[1]; cpha = mode[0]; lsb = 0; nbits = 7;
        clrf();
        a = rnd64(); b = rnd64();
        push(a);
        ck(2);
        frame_begin();
        bb_word(b, 8, k, rx);
        frame_end();
        ck(20);
        if (!ferr) err($sformatf("frame_err khong len (mode %0d, dung sau %0d bit)", mode, k));
        if (!rxe)  err($sformatf("word dang do van vao RX FIFO (mode %0d, %0d bit)", mode, k));
        clrf();
        if (ferr)  err("frame_err: clear khong xoa");
        // sau loi, giao dich binh thuong phai chay lai duoc
        // (word preload dau chua bi pop vi chua lay mau bit dau? kiem tra bang cach doc lai)
        // xa FIFO TX: gui 1 word hop le va so sanh theo thu tu thuc te
        frame_begin();
        bb_word(rnd64(), 8, -1, rx);
        frame_end();
        ck(20);
        if (rxe) err("sau frame_err: giao dich moi khong vao RX FIFO");
        else pop(got);
        // rut het TX FIFO con lai
        ck(2);
        clrf();
      end
    end
    $display("[3] frame_err: errors=%0d", errors);

    // ---- 4. Nhieu word trong 1 lan ss_n thap ----
    for (int mode = 0; mode < 4; mode++) begin
      logic [63:0] m[3], s[3];
      cpol = mode[1]; cpha = mode[0]; lsb = mode[0]; nbits = 11;
      clrf();
      for (int w = 0; w < 3; w++) begin m[w] = rnd64(); s[w] = rnd64(); push(s[w]); end
      ck(2);
      frame_begin();
      for (int w = 0; w < 3; w++) begin
        bb_word(m[w], 12, -1, rx);
        if (rx !== (s[w] & mask_n(12))) err($sformatf("cont word %0d miso sai (mode %0d): got %h exp %h", w, mode, rx, s[w] & mask_n(12)));
        #(H);
      end
      frame_end();
      ck(20);
      for (int w = 0; w < 3; w++) begin
        if (rxe) err($sformatf("cont: thieu word RX %0d (mode %0d)", w, mode));
        else begin
          pop(got);
          if (got !== (m[w] & mask_n(12))) err($sformatf("cont word %0d mosi sai (mode %0d): got %h exp %h", w, mode, got, m[w] & mask_n(12)));
        end
      end
      if (ferr) err("cont: frame_err sai");
    end
    $display("[4] nhieu word/1 lan ss_n: errors=%0d", errors);

    // ---- 5. RX overrun: 5 giao dich khong doc ----
    cpol = 0; cpha = 0; lsb = 0; nbits = 7;
    clrf();
    begin
      logic [63:0] md[5];
      for (int w = 0; w < 5; w++) begin
        md[w] = rnd64();
        push(rnd64()); ck(2);
        frame_begin(); bb_word(md[w], 8, -1, rx); frame_end(); ck(20);
      end
      if (!ovr) err("RX overrun: khong len");
      for (int w = 0; w < 4; w++) begin
        if (rxe) err("RX overrun: FIFO thieu word");
        else begin pop(got); if (got !== (md[w] & 64'hFF)) err($sformatf("RX overrun: word %0d got %h exp %h", w, got, md[w] & 64'hFF)); end
      end
      if (!rxe) err("RX overrun: con du word thu 5");
      clrf();
      if (ovr) err("RX overrun: clear khong xoa");
    end
    $display("[5] rx overrun: errors=%0d", errors);

    // ---- 6. Quet nua chu ky: ti le f_clk / f_sclk toi thieu ----
    begin
      real hs[$];
      int  bad[$];
      int  errs_keep;
      errs_keep = errors;
      quiet = 1;
      for (real h = 15.0; h <= 60.0; h += 5.0) begin
        int e0;
        H = h; e0 = errors;
        basic_all(1);
        hs.push_back(h); bad.push_back(errors - e0);
      end
      quiet = 0;
      errors = errs_keep;
      $display("---- Quet nua chu ky sclk (clk = 10 ns): ti le f_clk/f_sclk = 2H/10 ----");
      for (int i = 0; i < hs.size(); i++)
        $display("   H = %0.0f ns (f_clk/f_sclk = %0.0f): %0d loi%s", hs[i], 2.0 * hs[i] / 10.0, bad[i], (bad[i] == 0) ? "  (on)" : "");
    end
    H = 70.0;

    ck(20);
    if (errors == 0) $display("=== PASS: tb_slave_async (seed %0d) ===", seed);
    else             $display("=== FAIL: tb_slave_async co %0d loi (seed %0d) ===", errors, seed);
    tb_done = 1;
    if (STANDALONE) $finish;
  end

  initial begin #500_000_000; $display("=== FAIL: watchdog ==="); $finish; end
endmodule
