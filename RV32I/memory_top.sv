module memory_top
(

	input logic clk,
	input logic reset,	

	input logic [31:0] pc,
	output logic [31:0] instruction,

	input logic [31:0] alu_result,
	input logic [31:0] read_value_2,
	output logic [31:0] dm_read_value,
	input logic dm_write_enable,
	output logic dm_valid_read,
	input logic [2:0] load_store_type,
	input logic reading_from_dm

);


	ram ram_inst
	(
		
		.address(pc),

		.instruction(instruction)

	);

	data_mem data_mem_inst
	(

		.clk(clk),
		.reading(reading_from_dm),
		.write_enable(dm_write_enable),
		.address(alu_result),
		.write_value(read_value_2),
		.load_store_type(load_store_type),
	
		.read_value(dm_read_value),
		.valid_read(dm_valid_read)

	);

endmodule 
