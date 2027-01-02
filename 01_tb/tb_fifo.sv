`timescale 1ns/1ps
//  tb_fifo : doc/ghi ngau nhien (ke ca cung luc khi day/rong), so voi queue tham chieu
module tb_fifo #(parameter bit STANDALONE = 1);   // tb_all dat = 0
  bit tb_done = 0;   // tb_all doc co nay
  logic clk = 0, rst = 1, wr = 0, rd = 0;
  logic [66:0] wd = '0;
  wire  [66:0] q;
  wire full, empty;
  always #5 clk = ~clk;
  fifo #(.WIDTH(67)) dut (.i_clk(clk), .i_rst(rst), .i_wr(wr), .i_w_data(wd), .i_rd(rd),
                          .o_r_data(q), .o_full(full), .o_empty(empty));
  logic [66:0] m [$];
  int errors = 0, seed, both_full = 0, both_empty = 0, pw, pr;
  initial begin
    if (!$value$plusargs("seed=%d", seed)) seed = 1;
    void'($urandom(seed));
    repeat (3) @(posedge clk); #1 rst = 0;
    pw = 50; pr = 50;
    for (int i = 0; i < 100000; i++) begin
      bit do_w, do_r;
      if (i % 200 == 0) begin pw = $urandom_range(5, 95); pr = $urandom_range(5, 95); end
      if ($urandom_range(0, 999) == 0) begin
        rst = 1; #3; m.delete();
        if (!empty || full) errors++;
        @(posedge clk); #1 rst = 0;
      end
      if (empty !== (m.size() == 0) || full !== (m.size() == 4)) errors++;
      if (m.size() && q !== m[0]) errors++;
      wr = ($urandom_range(0, 99) < pw); rd = ($urandom_range(0, 99) < pr);
      wd = {$urandom, $urandom, $urandom};
      if (wr && rd && m.size() == 4) both_full++;
      if (wr && rd && m.size() == 0) both_empty++;
      do_w = wr && (m.size() < 4); do_r = rd && (m.size() > 0);
      @(posedge clk); #1;
      if (do_r) void'(m.pop_front());
      if (do_w) m.push_back(wd);
    end
    $display("=== %s: tb_fifo (%0d loi; rd+wr khi day %0d lan, khi rong %0d lan) ===",
             errors ? "FAIL" : "PASS", errors, both_full, both_empty);
    tb_done = 1;
    if (STANDALONE) $finish;
  end
endmodule
