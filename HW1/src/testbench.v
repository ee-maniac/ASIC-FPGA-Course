`timescale 1ns/1ns
`default_nettype none

//`define STRUCTURAL //Uncomment to test the structural design

module tb_register_file;
    reg clk;
    reg rst_n;
    reg rw;
    reg [1:0] addr;

    //Tri-state driver for the bidirectional data bus
    reg        tb_data_en;
    reg  [3:0] tb_data_out;
    wire [3:0] data_bus;

    assign data_bus = tb_data_en ? tb_data_out : 4'bzzzz;

    
//Instantiate the unit under test
`ifdef STRUCTURAL
    register_file_struct uut (
        .clk(clk),
        .rst_n(rst_n),
        .rw(rw),
        .addr(addr),
        .data(data_bus)
    );
`else
    register_file_rtl uut (
        .clk(clk),
        .rst_n(rst_n),
        .rw(rw),
        .addr(addr),
        .data(data_bus)
    );
`endif

    always #5 clk = ~clk; //Clock generation

    reg [3:0] stimulus [0:3][0:1]; //Test stimulus array: [read data, write data]
    reg [3:0] read_data; //Captures the data bus value for read verification

    integer i; //Loop variable

    initial begin

        //VCD dump
        $dumpfile("register_file_tb.vcd");
        $dumpvars(0, tb_register_file);

        //Monitoring
        $monitor("Time=%0t | addr=%b rw=%b data_bus=%b", $time, addr, rw, data_bus);

        //Initialize
        clk = 0;
        rst_n = 0;
        rw = 0;
        addr = 0;
        tb_data_en = 0;
        tb_data_out = 4'b0;

        //Reset uut
        #10 rst_n = 1;
        #10;

        //Fill stimulus
        stimulus[0][0] = 4'h0; //0, expected read data
        stimulus[0][1] = 4'h0; //0, write data
        stimulus[1][0] = 4'h5; //5
        stimulus[1][1] = 4'h5; //5
        stimulus[2][0] = 4'hA; //10
        stimulus[2][1] = 4'hA; //10
        stimulus[3][0] = 4'hF; //15
        stimulus[3][1] = 4'hF; //15

        //Write to all registers
        for (i = 0; i < 4; i = i + 1) begin
            addr = i[1:0]; //Set addr to the 2-bit LSB of i(0,1,2,3)
            rw = 1; //Enable write
            tb_data_out = stimulus[i][1]; //Send write stimulus to data bus
            tb_data_en = 1; //Drive the bus
            #10; //One clock cycle wait for write
            tb_data_en = 0; //Release the data bus
        end

        //Read verification
        rw = 0; //Disable write(read mode)

        for (i = 0; i < 4; i = i + 1) begin
            addr = i[1:0]; //Set addr to the 2-bit LSB of i(0,1,2,3)
            #8; //Wait for data propagation
            read_data = data_bus; //Capture data bus output
            if (read_data === stimulus[i][0])
                $display("PASS: addr %0d read %h", addr, read_data);
            else
                $display("FAIL: addr %0d expected %h, got %h", addr, stimulus[i][0], read_data);
            #2;
        end

        //X propagation verification
        addr = 2'bxx; //Bad addr
        #8; //Wait for data propagation

        if (data_bus === 4'bxxxx)
            $display("PASS: X propagation verification, data_bus = %h", data_bus);
        else
            $display("FAIL: X propagation verification, expected 4'bxxxx, got %h", data_bus);
        #2;

        //High Z behavior during write:
        addr = 2'b11;
        rw = 1; //Enable write
        tb_data_out = 4'hB; //Write data
        tb_data_en = 1; //Drive the bus
        #10; //One clock cycle wait
        $display("Write mode: testbench drives %h, data_bus = %h (should be %h)",
                 tb_data_out, data_bus, tb_data_out);
        tb_data_en = 0; //Release the data bus
 
        //High Z behavior during read:
        rw = 0; ////Disable write(read mode)
        #8;   //Wait for data propagation
        $display("Read mode: testbench released, DUT drives bus. addr=11 -> data_bus = %h (expected b)", data_bus);

        #20 $finish;
    end

endmodule