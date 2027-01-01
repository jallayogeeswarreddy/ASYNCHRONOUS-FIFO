// Code your design here
module ASYNC_FIFO_8_8_TOP(
    input w_clk,
    input r_clk,
    input rst,
    input w_enb,
    input r_enb,
    input [7:0] d_in,
    output [7:0] d_out,
    output full,
    output empty
);
    wire [3:0] w_ptr;
    wire [3:0] r_ptr;
    wire [3:0] w_gray_ptr;
    wire [3:0] r_gray_ptr;
    wire [3:0] w_gray_sync_ptr;
    wire [3:0] r_gray_sync_ptr;
    wire [3:0] w_next_gray_ptr;
    wire w_rst;
    wire r_rst;
    //write control
    w_control WC (
        .w_enb(w_enb),
        .w_clk(w_clk),
        .w_rst(w_rst),
        .r_gray_sync_ptr(r_gray_sync_ptr),

        .full(full),
        .w_gray_ptr(w_gray_ptr),
        .w_next_gray_ptr(w_next_gray_ptr),
        .w_ptr(w_ptr)
    );
    //read control  
    r_control RC (
        .r_enb(r_enb),
        .r_clk(r_clk),
        .r_rst(r_rst),
        .w_gray_sync_ptr(w_gray_sync_ptr),

        .empty(empty),
        .r_gray_ptr(r_gray_ptr),
        .r_ptr(r_ptr)
    );
    //write rst synchronizer
    rst_sync wS (
        .arst(rst),
        .dest_clk(w_clk),
        .syn_rst(w_rst)
    ); 
    //read rst synchronizer
    rst_sync RS (
        .arst(rst),
        .dest_clk(r_clk),
        .syn_rst(r_rst)
    );
    // WRITE POINTER SYNCHRONIZER
    two_stage_synchronizer SYNC_W2R (
        .async_ptr(w_gray_ptr),
        .clk(r_clk),
        .rst_n(~r_rst),
        .sync_ptr(w_gray_sync_ptr)
    );
    // READ POINTER SYNCHRONIZER
    two_stage_synchronizer SYNC_R2W (
        .async_ptr(r_gray_ptr),
        .clk(w_clk),
        .rst_n(~w_rst),
        .sync_ptr(r_gray_sync_ptr)
    );
    // FIFO MEMORY
    FIFO_8_8 MEM (
        .d_in(d_in),
        .full(full),
        .empty(empty),
        .w_rst(w_rst),
        .r_rst(r_rst),
        .w_enb(w_enb),
        .r_enb(r_enb),
        .w_clk(w_clk),
        .r_clk(r_clk),
        .w_ptr(w_ptr),
        .r_ptr(r_ptr),
        .d_out(d_out)
    );
endmodule

// write control module 
module w_control(
  input w_enb,w_clk,w_rst,
  input [3:0]r_gray_sync_ptr,
  output reg full,
  output reg[3:0]w_gray_ptr,
  output wire[3:0]w_next_gray_ptr,
  output reg [3:0]w_ptr);
  wire [3:0]next_w_ptr;
  wire full_next;
  wire w_accept;
  assign next_w_ptr = w_ptr + w_accept;
  assign w_accept = w_enb && !full;
  assign full_next =
    (w_next_gray_ptr ==
      {~r_gray_sync_ptr[3:2],
       r_gray_sync_ptr[1:0]});
  assign w_next_gray_ptr = (next_w_ptr)^(next_w_ptr>>1); //binary to grey of w_next_ptr
  always @(posedge w_clk) begin
   if (w_rst) begin
    full       <= 0;
    w_ptr      <= 0;
    w_gray_ptr <= 0;
   end
   else begin
    full       <= full_next;
    w_ptr      <= next_w_ptr;
    w_gray_ptr <= w_next_gray_ptr;   // registered Gray pointer
   end
  end
endmodule

// read control module 
module r_control(
  input r_enb,r_clk,r_rst,
  input [3:0]w_gray_sync_ptr,
  output reg empty,
  output reg[3:0]r_gray_ptr,
  output reg [3:0]r_ptr);
  
  wire [3:0] r_next_gray_ptr;
  wire r_accept;
  wire empty_next;
  wire [3:0]next_r_ptr;
  
  assign r_accept = r_enb && !empty;
  assign empty_next = (w_gray_sync_ptr == r_next_gray_ptr);
  assign next_r_ptr = r_ptr + r_accept;
  assign r_next_gray_ptr = (next_r_ptr)^(next_r_ptr>>1); //binary to grey of r_next_ptr
  always @(posedge r_clk) begin
   if (r_rst) begin
    empty      <= 1;
    r_ptr      <= 0;
    r_gray_ptr <= 0;
   end
   else begin
    empty      <= empty_next;
    r_ptr      <= next_r_ptr;
    r_gray_ptr <= r_next_gray_ptr;
   end
  end
endmodule
    
//two flop synchorinizers

module two_stage_synchronizer (
  input wire [3:0]async_ptr,   // Signal from source clock domain
    input wire clk,      
    input wire rst_n,         
  output reg [3:0]sync_ptr     // Synchronized output signal
);
  reg [3:0]sync_ff1;
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        sync_ff1 <= 4'b0000;
        sync_ptr <= 4'b0000;
    end else begin
        sync_ff1 <= async_ptr;     // First stage: capture async input
        sync_ptr <= sync_ff1;      // Second stage: stabilize output
    end
end
endmodule

// rst synchronizers 
module rst_sync(input arst,dest_clk,output reg syn_rst);
  reg rst_ff1;
  always@(posedge dest_clk or posedge arst) begin
    if(arst) begin
      rst_ff1 <= 1'b1;
      syn_rst <= 1'b1;
    end
    else begin
      rst_ff1 <= 1'b0;
      syn_rst <= rst_ff1;
    end
  end
endmodule

//FIFO MEMORY

module FIFO_8_8(
  input [7:0] d_in,
  input  full,empty,w_rst,r_rst,w_enb,r_enb,w_clk,r_clk,
  input [3:0] w_ptr,
  input [3:0] r_ptr,
  output reg [7:0] d_out);
  reg [7:0]mem[7:0];
  //write block
  always@(posedge w_clk)
    begin
      if(!w_rst && !full && w_enb) begin
          mem[w_ptr[2:0]] <= d_in;
        //  w_ptr <= w_ptr+ 1'b1;
        end
    end
 //read block
  always@(posedge r_clk) begin
    if(r_rst) d_out <= 8'b00000000;
    else if( r_enb && empty == 0) begin
      d_out <= mem[r_ptr[2:0]];
    end
  end
endmodule
