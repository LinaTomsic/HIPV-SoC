
module uart_system(
    input logic clock,
    input logic reset,
    input logic [31:0] limit, 
    input logic tx_start,
    input logic rx_start,
    input logic [7:0] data_in,
    output logic tx,
    output logic tx_done,
    input logic rx,
    output logic [7:0] data_out,
    output logic rx_done
);

    // transmitter: bit rate set by limit (clock cycles per bit)
    uarttx uart_tx_inst (
        .clk(clock),
        .reset(reset),
        .Start(tx_start),
        .Data(data_in),
        .Limit(limit),
        .Tx(tx),
        .Busy(),
        .Done(tx_done)
    );

    // receiver: samples at the same bit rate, set by limit
    logic local_rx_done;

    uartrx uart_rx_inst (
        .clk(clock),
        .reset(reset),
        .Rx(rx),
        .Limit(limit),
        .Data(data_out),
        .Done(local_rx_done)
    );

    // if rx_start == 0
    // block the reading from uart
    assign rx_done = local_rx_done & rx_start;

endmodule

module interface_circuit #(
    parameter DATA_WIDTH = 8
) (
    input logic clock, 
    input logic reset,
    input logic [DATA_WIDTH-1:0] r_input, 
    input logic write_req, // receiving done  
    input logic read_req, // read uart request 
    output logic rx_empty,
    output logic [DATA_WIDTH-1:0] r_out
);
    
    // one word buffer 

    flopenr #(DATA_WIDTH) one_word_buffer (
        .clk(clock),
        .reset(reset),
        .en(write_req),
        .D(r_input),
        .Q(r_out)
    );


    // rx_empty signal generation 
    logic counter;

    always_ff @( posedge clock ) begin : blockName
        if(reset) begin
            counter <= 0;
        end else begin
            if (write_req) begin
                counter <= 1; // data is written to the buffer, not empty anymore
            end else if (read_req) begin
                counter <= 0; // data is read from the buffer, empty again
            end
        end
    end

    assign rx_empty = counter == 0;

endmodule
