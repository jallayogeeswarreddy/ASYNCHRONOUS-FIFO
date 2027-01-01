module asyn_fifo_tb;
  reg w_clk;
  reg r_clk;
  reg rst;
  reg w_enb;
  reg r_enb;
  reg [7:0] d_in;
  wire [7:0] d_out;
  wire full;
  wire empty;
  
  //scoreboard
  reg [7:0] exp_mem[7:0];
  reg [7:0]exp_d_out;
  reg [3:0]exp_w_ptr;
  reg [3:0]exp_r_ptr;
  //integer exp_count;
  integer errors,checks,i;
  
  ASYNC_FIFO_8_8_TOP T1(.w_clk(w_clk),.r_clk(r_clk),
                        .rst(rst),.w_enb(w_enb),.r_enb(r_enb),
                        .d_in(d_in),.d_out(d_out),.full(full),.empty(empty));
  initial begin
    $dumpfile("ASYNC_FIFO_8_8_TOP.vcd");
    $dumpvars(0, asyn_fifo_tb);
  end
  initial begin
    w_clk = 0;
    r_clk = 0;
    w_enb = 0;
    rst = 1;
    r_enb = 0;
    d_in = 0;

    exp_w_ptr = 0;
    exp_r_ptr = 0;
    exp_d_out = 0;

    errors = 0;
    checks = 0;
   // exp_count = 0;
  end
  
  // clock generations
  always #5 w_clk = ~w_clk;
  always #7 r_clk = ~r_clk;
  // checking task
  task check;
    begin
      checks = checks + 1;
      if(exp_d_out !== d_out||
        exp_w_ptr !== T1.w_ptr ||
        exp_r_ptr !== T1.r_ptr ) begin
        $display("FAIL t=%0t", $time);
        $display("  data_out : exp %h got %h", exp_d_out,  d_out);
        $display("  w_ptr    : exp %h got %h", exp_w_ptr,  T1.w_ptr);
        $display("  r_ptr    : exp %h got %h", exp_r_ptr,  T1.r_ptr);
       errors = errors +1;
      end
      else begin
        errors = errors;
        $display(" passed at %0t", $time);
      end
    end
  endtask
  //write task
  task write( input [7:0]val); begin
    @(negedge w_clk);
    w_enb = 1;
    d_in = val;
    @(posedge w_clk);
    if(!full) begin
      exp_mem[exp_w_ptr[2:0]] = val;
      exp_w_ptr = exp_w_ptr + 1'b1;
    end
    #1 ;
    check;
    @(negedge w_clk);
    w_enb = 0;
    end
  endtask
  // read task
  task read;
    begin
      @(negedge r_clk);
      r_enb = 1;
      @(posedge r_clk);
      if(!empty) begin
        exp_d_out = exp_mem[exp_r_ptr[2:0]];
        exp_r_ptr = exp_r_ptr +1;
      end
      #2;
      check;
      @(negedge r_clk);
      r_enb = 0;
    end
  endtask

  // rst task
  task reset;
    begin
    rst = 1;
    w_enb = 0;
    r_enb = 0;
    d_in = 0;
    repeat(3) @(posedge w_clk); // given time for both synchronizers of the desgin
    repeat(3) @(posedge r_clk);
    exp_w_ptr = 0;
    exp_r_ptr = 0;
    exp_d_out = 0;
    
    @(negedge w_clk); // releaseing the rst at falling edge. Here we can also use                          r_clk  
    #1;
    rst = 0;
    repeat(3) @(posedge w_clk); // given time for both synchronizers of the desgin 
    repeat(3) @(posedge r_clk); // to respond
    
    #1;
    check;
    // we can aslo check for full and empty 
      if( full !== 1'b0 || empty !== 1'b1) begin
      $display( " reset FAILED ");
        errors = errors +1;
    end
    else 
      $display(" reset PASSED ");
    end
  endtask
  task wait_for_data; // wait for data task and wait for space tast are used to solve the synchronization latency
  integer timeout;
  begin
    timeout = 0;

    while (empty !== 1'b0 && timeout < 10) begin
      @(posedge r_clk);
      #1;
      timeout = timeout + 1;
    end

    if (empty !== 1'b0) begin
      $display("FAIL: Data did not become available");
      errors = errors + 1;
    end
   end
  endtask
  task wait_for_space;
  integer timeout;
   begin
    timeout = 0;

    while (full !== 1'b0 && timeout < 10) begin
      @(posedge w_clk);
      #1;
      timeout = timeout + 1;
    end

    if (full !== 1'b0) begin
      $display("FAIL: FIFO did not become available for writing");
      errors = errors + 1;
    end
   end
  endtask
  
  // main test sequence
  initial begin
    //resetting initially
    reset;
    // mutliple writes and reads 
    for(i = 0;i<5 ; i=i+1) begin
      write(8'hA0 + i);
    end
    if( full !== 0) begin
        $display(" failed");// here we have only 5 writes so full should be 0
        errors = errors +1;
      end
    wait_for_data;
    repeat(5) read;
    repeat(1) @(posedge w_clk);
    repeat(1) @(posedge r_clk);
    // 8 write
    for(i=0;i<8;i=i+1) begin
      write(8'hB0 + i);
    end
    //overflow checking
    wait_for_data;
    //now full and empty should be 1,0 respectively
    if( full !== 1'b1 || empty !== 1'b0) begin
      $display( "failed at overflow test ");
      errors = errors +1;
    end
    write(8'hA9);// it should be ignored
    // underflow checking
    repeat(8) read;
    wait_for_space;
    if(empty !== 1'b1) begin
      $display("FAILED at underflow test");
      errors = errors +1;
    end
    read;
    repeat(1) @(posedge w_clk);
    repeat(1) @(posedge r_clk);
    // reset while running
    for( i=0;i<5;i=i+1) begin
      write(8'hC0 + i);
    end
    reset;
    if( full !== 1'b0 || empty !==1'b1) begin
      $display(" FAILED at reset while running");
      errors = errors + 1;
    end
    // wrap around test 
    reset;
    // First fill and drain
    for(i=0; i<8; i=i+1)
    write(8'hA0+i);
    wait_for_data;
    repeat(8)
    read;
    wait_for_space;
    // Wait for pointer synchronization
    repeat(3) @(posedge w_clk);
    repeat(3) @(posedge r_clk);
    if(T1.w_ptr !== 4'b1000 || T1.r_ptr !== 4'b1000) begin
     $display("FAILED: First pointer wrap check");
     errors = errors + 1;
    end
    // Second fill and drain
    for(i=0; i<8; i=i+1)
    write(8'hB0+i);
    wait_for_data;
    repeat(8)
    read;
    wait_for_space;
    #1;
    if(T1.w_ptr !== 4'b0000 || T1.r_ptr !== 4'b0000) begin
       $display("FAILED: Second pointer wrap check");
       errors = errors + 1;
    end
    // simultaneous read and write
    #1;
    for(i = 0; i<5;i=i+1) begin     // preloading the fifo 
      write(8'hA0 + i);
    end
    fork
      begin
        repeat(4) write($random);
      end
      begin
        repeat(4) read;
      end
    join
    wait_for_data;
    //conclusion
    if (errors == 0)
      $display("ALL TESTS PASSED");
    else
      $display("TEST FAILED: %0d errors", errors);

    $display("Total checks = %0d", checks);
    #200;
    $finish;
  end
endmodule
