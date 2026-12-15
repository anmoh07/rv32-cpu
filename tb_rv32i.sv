`timescale 1ns/1ps

module tb_rv32i;

logic clk = 0;
logic reset;
logic [31:0] instruction;

logic [31:0] pc;
logic [31:0] alu_result;
logic [31:0] read_value_2;
logic [31:0] dm_read_value;
logic dm_write_enable;
logic dm_valid_read;
logic [2:0] load_store_type;
logic reading_from_dm;

cpu_top dut
(
    .clk(clk),
    .reset(reset),
    .instruction(instruction),
    .pc(pc),
    .alu_result(alu_result),
    .read_value_2(read_value_2),
    .dm_read_value(dm_read_value),
    .dm_write_enable(dm_write_enable),
    .dm_valid_read(dm_valid_read),
    .load_store_type(load_store_type),
    .reading_from_dm(reading_from_dm)
);

data_mem mem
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




task automatic test_load
(
	input logic [2:0] op,
	input logic [11:0] immediate,
	input logic [4:0] rs1,
	input logic [12:0] a, //capping 'a' to match my 14 bit address space in testing
	input logic [4:0] rd,
	
	input logic [31:0] stored_value

);

logic [31:0] address;
logic [31:0] expected;
logic [2:0] funct3;
string op_string;

	@(negedge clk);
	
	//initialize registers
	if (rd != 0) //gives rd a known value so on NOPs it doesnt accidentally compare 0s to each other and mark it correct
    		dut.regfile_inst.registers[rd] = 32'hDEADBEEF;

	if (rs1 != 0)
    		dut.regfile_inst.registers[rs1] = a;
	else
    		a = 0;

	address = a + {{20{immediate[11]}}, immediate};

	if (address > 32'd16383)
		$fatal(1, "Load address out of 14 bit bounds");


	mem.memory[address[13:2]] = stored_value;

	//Generate instruction and calculate expected result
	case (op)

		3'h0: begin op_string = "LB"; funct3 = 3'h0; 

			
			expected = $signed(8'(stored_value >> address[1:0]*8));

		end 
        	3'h1: begin op_string = "LH"; funct3 = 3'h1; 

			if (address[0] == 1'b0)
				expected = $signed(16'(stored_value >> address[1]*16));
			else
				expected = dut.regfile_inst.registers[rd];

		end
        	3'h2: begin op_string = "LW"; funct3 = 3'h2; 

			if (address[1:0] == 2'b00)
				expected = stored_value;
			else
				expected = dut.regfile_inst.registers[rd];

		end
        	3'h3: begin op_string = "LBU"; funct3 = 3'h4;

			expected = (8'(stored_value >> address[1:0]*8));

		end
        	3'h4: begin op_string = "LHU"; funct3 = 3'h5; 

			if (address[0] == 1'b0)
				expected = (16'(stored_value >> address[1]*16));
			else
				expected = dut.regfile_inst.registers[rd];
		end

		default: $fatal(1, "Invalid load operation");

	endcase

	instruction = {immediate, rs1, funct3, rd, 7'b0000011};

	if (rd == 5'b0)
		expected = 32'h00000000;

	
	//Test instruction
	@(posedge clk);
	#1;

	//Compare results
	if (dut.regfile_inst.registers[rd] === expected)
    		$display("PASS: %s", op_string);
	else
   		$fatal(1, "FAIL: %s, Expected = %h, Actual = %h", op_string, expected, dut.regfile_inst.registers[rd]);

	
	
endtask

task automatic rand_alu
(
	input logic [3:0] op,
	input int count,
	input logic immediate
);

logic [31:0] b;

	repeat (count) 
	begin

	if (immediate)
		b = $urandom_range(12'hFFF, 0);
	else
		b = $urandom;

	$write("RANDOM: ");

        test_alu
	(

            	op,
            	$urandom_range(31, 0), // rs1
            	$urandom_range(31, 0), // rs2
            	$urandom_range(31, 0), // rd
            	$urandom, // a
            	b, // b
		immediate

        );

	end

endtask

task automatic test_alu
(
	input logic [3:0]  op,
	input logic [4:0]  rs1,
	input logic [4:0]  rs2,
	input logic [4:0]  rd,
	input logic [31:0] a,
    	input logic [31:0] b,
	input logic immediate
);

logic [31:0] expected;
logic [2:0] alu_op;
logic [6:0] alu_funct7;
string op_string;

	@(negedge clk);

	//Fill registers
	if (rs1 != 0)
        	dut.regfile_inst.registers[rs1] = a;
	if (rs1 == 0)
    		a = 32'b0;

	if (immediate)
	begin
		if (op == 4'h1)
			$fatal(1, "SUBI doesn't exist");
		else if (!( (12'h000 <= b) && (b <= 12'hFFF) ))
			$fatal(1, "Out of bounds immediate for I type instructions");
		else if ( (op == 4'h2) || (op == 4'h6) )
			b[11:5] = 7'b0000000;
		else if ((op == 4'h7))
			b[11:5] = 7'b0100000;
		else
			b = { {20{b[11]} }, b[11:0] };

	end
	else
	begin

		if (rs2 != 0)
        		dut.regfile_inst.registers[rs2] = b;

		if (rs2 == 0)
    			b = 32'b0;

		if (rs1 == rs2)
    			a = b;

	end

	//Generate instruction and calculate expected result
	case (op)

		4'h0: begin op_string = (immediate) ? "ADDI" : "ADD"; alu_funct7 = 7'b0000000; alu_op = 3'b000; expected = a + b; end
        	4'h1: begin op_string = "SUB";  alu_funct7 = 7'b0100000; alu_op = 3'b000; expected = a - b; end
        	4'h2: begin op_string = (immediate) ? "SLLI" : "SLL";  alu_funct7 = 7'b0000000; alu_op = 3'b001; expected = a << b[4:0]; end
        	4'h3: begin op_string = (immediate) ? "SLTI" : "SLT";  alu_funct7 = 7'b0000000; alu_op = 3'b010; expected = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0; end
        	4'h4: begin op_string = (immediate) ? "SLTIU" : "SLTU"; alu_funct7 = 7'b0000000; alu_op = 3'b011; expected = (a < b) ? 32'd1 : 32'd0; end
        	4'h5: begin op_string = (immediate) ? "XORI" : "XOR";  alu_funct7 = 7'b0000000; alu_op = 3'b100; expected = a ^ b; end
        	4'h6: begin op_string = (immediate) ? "SRLI" : "SRL";  alu_funct7 = 7'b0000000; alu_op = 3'b101; expected = a >> b[4:0]; end
        	4'h7: begin op_string = (immediate) ? "SRAI" : "SRA";  alu_funct7 = 7'b0100000; alu_op = 3'b101; expected = $signed(a) >>> b[4:0]; end
        	4'h8: begin op_string = (immediate) ? "ORI" : "OR";   alu_funct7 = 7'b0000000; alu_op = 3'b110; expected = a | b; end
        	4'h9: begin op_string = (immediate) ? "ANDI" : "AND";  alu_funct7 = 7'b0000000; alu_op = 3'b111; expected = a & b; end
		default: $fatal(1, "Invalid ALU test operation");

	endcase

	if (immediate)
		instruction = {b[11:0], rs1, alu_op, rd, 7'b0010011};
	else
		instruction = {alu_funct7, rs2, rs1, alu_op, rd, 7'b0110011};

	if (rd == 0)
		expected = 32'b0;

	//Execute instruction
	@(posedge clk);
	#1;


	//Compare results
	if (dut.regfile_inst.registers[rd] === expected)
    		$display("PASS: %s", op_string);
	else
   		$fatal(1, "FAIL: %s, Expected = %h, Actual = %h", op_string, expected, dut.regfile_inst.registers[rd]);

endtask


//Running the tests
always #5 clk = ~clk;

initial begin

	instruction = 32'h00000013; // NOP

	reset = 1;
	repeat (2) @(negedge clk);
	reset = 0;
	

begin : alu_cases
    localparam int RAND_COUNT = 25;

    //ADD
    rand_alu(4'h0, RAND_COUNT, 1'b0);

    // Signed positive overflow
    test_alu(4'h0, 1, 2, 3, 32'h7FFF_FFFF, 32'h0000_0002, 1'b0);
    test_alu(4'h0, 1, 2, 3, 32'h6000_0000, 32'h6000_0000, 1'b0);

    // Signed negative overflow
    test_alu(4'h0, 1, 2, 3, 32'h8000_0000, 32'hFFFF_FFFE, 1'b0);
    test_alu(4'h0, 1, 2, 3, 32'hB000_0000, 32'hB000_0000, 1'b0);

    // rs1 = rs2
    test_alu(4'h0, 5, 5, 6, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h0, 5, 5, 6, 32'h89AB_CDEF, 32'h89AB_CDEF, 1'b0);

    // rd = rs1
    test_alu(4'h0, 7, 8, 7, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h0, 7, 8, 7, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs2
    test_alu(4'h0, 9, 10, 10, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h0, 9, 10, 10, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs1 = rs2
    test_alu(4'h0, 11, 11, 11, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h0, 11, 11, 11, 32'h89AB_CDEF, 32'h89AB_CDEF, 1'b0);

    // rd = x0
    test_alu(4'h0, 12, 13, 0, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h0, 12, 13, 0, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rs1 = x0
    test_alu(4'h0, 0, 14, 15, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h0, 0, 14, 15, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rs2 = x0
    test_alu(4'h0, 16, 0, 17, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h0, 16, 0, 17, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // Commutativity
    test_alu(4'h0, 1, 2, 3, 32'h1234_5679, 32'h89AB_CDEF, 1'b0);
    test_alu(4'h0, 2, 1, 3, 32'h89AB_CDEF, 32'h1234_5679, 1'b0);
    test_alu(4'h0, 1, 2, 3, 32'hDEAD_BEEF, 32'h3132_3344, 1'b0);
    test_alu(4'h0, 2, 1, 3, 32'h3132_3344, 32'hDEAD_BEEF, 1'b0);

    // All ones, zero, signed boundaries and alternating bits
    test_alu(4'h0, 1, 2, 3, 32'hFFFF_FFFF, 32'hFFFF_FFFF, 1'b0);
    test_alu(4'h0, 1, 2, 3, 32'h0000_0000, 32'h0000_0000, 1'b0);
    test_alu(4'h0, 1, 2, 3, 32'h0000_0000, 32'hFFFF_FFFF, 1'b0);
    test_alu(4'h0, 1, 2, 3, 32'h7FFF_FFFF, 32'h0000_0001, 1'b0);
    test_alu(4'h0, 1, 2, 3, 32'hAAAA_AAAA, 32'h5555_5555, 1'b0);
    test_alu(4'h0, 1, 2, 3, 32'h8000_0000, 32'hFFFF_FFFF, 1'b0);

    //SUB
    rand_alu(4'h1, RAND_COUNT, 1'b0);

    // Signed positive overflow
    test_alu(4'h1, 1, 2, 3, 32'h7FFF_FFFF, 32'hFFFF_FFFF, 1'b0);
    test_alu(4'h1, 1, 2, 3, 32'h0000_0001, 32'h8000_0000, 1'b0);

    // Negative minus a more negative value (representable)
    test_alu(4'h1, 1, 2, 3, 32'hFFFF_FFFF, 32'h8000_0000, 1'b0);
    test_alu(4'h1, 1, 2, 3, 32'hFFFF_FFFB, 32'hFFFF_FFF6, 1'b0);

    // Unsigned borrow, signed result representable
    test_alu(4'h1, 1, 2, 3, 32'h0000_0001, 32'h0000_0002, 1'b0);
    test_alu(4'h1, 1, 2, 3, 32'h0000_007B, 32'h7FFF_FFFF, 1'b0);

    // Signed negative overflow
    test_alu(4'h1, 1, 2, 3, 32'h8000_0000, 32'h0000_0001, 1'b0);
    test_alu(4'h1, 1, 2, 3, 32'h8000_0003, 32'h7FFF_FFFF, 1'b0);

    // rs1 = rs2
    test_alu(4'h1, 5, 5, 6, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h1, 5, 5, 6, 32'h89AB_CDEF, 32'h89AB_CDEF, 1'b0);

    // rd = rs1
    test_alu(4'h1, 7, 8, 7, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h1, 7, 8, 7, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs2
    test_alu(4'h1, 9, 10, 10, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h1, 9, 10, 10, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs1 = rs2
    test_alu(4'h1, 11, 11, 11, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h1, 11, 11, 11, 32'h89AB_CDEF, 32'h89AB_CDEF, 1'b0);

    // rd = x0
    test_alu(4'h1, 12, 13, 0, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h1, 12, 13, 0, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rs1 = x0
    test_alu(4'h1, 0, 14, 15, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h1, 0, 14, 15, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rs2 = x0
    test_alu(4'h1, 16, 0, 17, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h1, 16, 0, 17, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // Anti-commutativity (modulo 2^32)
    test_alu(4'h1, 1, 2, 3, 32'h1234_5679, 32'h89AB_CDEF, 1'b0);
    test_alu(4'h1, 2, 1, 3, 32'h89AB_CDEF, 32'h1234_5679, 1'b0);
    test_alu(4'h1, 1, 2, 3, 32'hDEAD_BEEF, 32'h3132_3344, 1'b0);
    test_alu(4'h1, 2, 1, 3, 32'h3132_3344, 32'hDEAD_BEEF, 1'b0);

    // Boundary and bit patterns
    test_alu(4'h1, 1, 2, 3, 32'h0000_0000, 32'h8000_0000, 1'b0);
    test_alu(4'h1, 1, 2, 3, 32'hFFFF_FFFF, 32'hFFFF_FFFF, 1'b0);
    test_alu(4'h1, 1, 2, 3, 32'h0000_0000, 32'h0000_0000, 1'b0);
    test_alu(4'h1, 1, 2, 3, 32'h0000_0000, 32'hFFFF_FFFF, 1'b0);
    test_alu(4'h1, 1, 2, 3, 32'hFFFF_FFFF, 32'h0000_0000, 1'b0);
    test_alu(4'h1, 1, 2, 3, 32'h7FFF_FFFF, 32'h0000_0001, 1'b0);
    test_alu(4'h1, 1, 2, 3, 32'hAAAA_AAAA, 32'h5555_5555, 1'b0);

    //SLL
    rand_alu(4'h2, RAND_COUNT, 1'b0);

    // rd = rs1
    test_alu(4'h2, 7, 8, 7, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h2, 7, 8, 7, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs2
    test_alu(4'h2, 9, 10, 10, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h2, 9, 10, 10, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs1 = rs2
    test_alu(4'h2, 11, 11, 11, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h2, 11, 11, 11, 32'h89AB_CDEF, 32'h89AB_CDEF, 1'b0);

    // rd = x0
    test_alu(4'h2, 12, 13, 0, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h2, 12, 13, 0, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rs1 = x0
    test_alu(4'h2, 0, 14, 15, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h2, 0, 14, 15, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rs2 = x0
    test_alu(4'h2, 16, 0, 17, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h2, 16, 0, 17, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // Zero data
    test_alu(4'h2, 1, 2, 3, 32'h0000_0000, 32'h0000_0003, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_0000, 32'h0000_001F, 1'b0);

    // Effective shift zero, rs2 value 0
    test_alu(4'h2, 1, 2, 3, 32'h1234_5679, 32'h0000_0000, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_0000, 1'b0);

    // Effective shift zero, rs2 value 32
    test_alu(4'h2, 1, 2, 3, 32'h1234_5679, 32'h0000_0020, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_0020, 1'b0);

    // Effective shift zero, rs2 value 64
    test_alu(4'h2, 1, 2, 3, 32'h1234_5679, 32'h0000_0040, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_0040, 1'b0);

    // Effective shift zero, rs2 value 128
    test_alu(4'h2, 1, 2, 3, 32'h1234_5679, 32'h0000_0080, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_0080, 1'b0);

    // Random upper bits, shift zero
    repeat (5)
        test_alu(4'h2, 1, 2, 3, $urandom, ($urandom & 32'hFFFF_FFE0), 1'b0);

    // High bit set in shift operand
    repeat (5)
        test_alu(4'h2, 1, 2, 3, $urandom, ($urandom | 32'h8000_0000), 1'b0);

    // Compare 31 and 63
    test_alu(4'h2, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_001F, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_003F, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h4001_0001, 32'h0000_001F, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h4001_0001, 32'h0000_003F, 1'b0);

    // Compare 31 and 15
    test_alu(4'h2, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_001F, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_000F, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h4001_0001, 32'h0000_001F, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h4001_0001, 32'h0000_000F, 1'b0);

    // Shift by 31, odd and even data
    test_alu(4'h2, 1, 2, 3, 32'h1234_5679, 32'h0000_001F, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'hAAAA_AAAA, 32'h0000_001F, 1'b0);

    // Nonzero data, shift 31
    repeat (5)
        test_alu(4'h2, 1, 2, 3, $urandom_range(32'hFFFF_FFFF, 1), ($urandom | 32'h0000_001F), 1'b0);

    // Move bit zero to bit 31
    test_alu(4'h2, 1, 2, 3, 32'h0000_0001, 32'h0000_001F, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_0001, 32'hFFFF_FFFF, 1'b0);

    // Clear all set bits
    test_alu(4'h2, 1, 2, 3, 32'h1234_0000, 32'h0000_0010, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'hABCD_0000, 32'h0000_0011, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'hFFFF_0000, 32'h0000_0017, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h9876_0000, 32'h0000_001C, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h5A5A_0000, 32'h0000_001F, 1'b0);

    // Shift data pattern by 4
    test_alu(4'h2, 1, 2, 3, 32'h0000_1234, 32'h0000_0004, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_ABCD, 32'h0000_0004, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_FFFF, 32'h0000_0004, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_9876, 32'h0000_0004, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_5A5A, 32'h0000_0004, 1'b0);

    // Shift data pattern by 8
    test_alu(4'h2, 1, 2, 3, 32'h0000_1234, 32'h0000_0008, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_ABCD, 32'h0000_0008, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_FFFF, 32'h0000_0008, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_9876, 32'h0000_0008, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_5A5A, 32'h0000_0008, 1'b0);

    // Shift data pattern by 12
    test_alu(4'h2, 1, 2, 3, 32'h0000_1234, 32'h0000_000C, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_ABCD, 32'h0000_000C, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_FFFF, 32'h0000_000C, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_9876, 32'h0000_000C, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_5A5A, 32'h0000_000C, 1'b0);

    // Shift data pattern by 16
    test_alu(4'h2, 1, 2, 3, 32'h0000_1234, 32'h0000_0010, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_ABCD, 32'h0000_0010, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_FFFF, 32'h0000_0010, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_9876, 32'h0000_0010, 1'b0);
    test_alu(4'h2, 1, 2, 3, 32'h0000_5A5A, 32'h0000_0010, 1'b0);

    //SLT
    rand_alu(4'h3, RAND_COUNT, 1'b0);

    // Both bit 31 = 0, rs1 < rs2
    test_alu(4'h3, 1, 2, 3, 32'h0000_0000, 32'h0000_0001, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h0000_0001, 32'h0000_0002, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h0000_00FF, 32'h0000_0100, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h0000_0002, 32'h0000_FFFF, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h0000_FFFF, 32'h0001_0000, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h1234_5678, 32'h1234_5679, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h0000_0001, 32'h4000_0000, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h1234_5679, 32'h5555_5555, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h4000_0000, 32'h7FFF_FFFE, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h7FFF_FFFE, 32'h7FFF_FFFF, 1'b0);

    // Both bit 31 = 0, rs1 > rs2
    test_alu(4'h3, 1, 2, 3, 32'h0000_0001, 32'h0000_0000, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h0000_0002, 32'h0000_0001, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h0000_0100, 32'h0000_00FF, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h0000_FFFF, 32'h0000_0002, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h0001_0000, 32'h0000_FFFF, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h1234_5679, 32'h1234_5678, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h4000_0000, 32'h0000_0001, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h5555_5555, 32'h1234_5679, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h7FFF_FFFE, 32'h4000_0000, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h7FFF_FFFF, 32'h7FFF_FFFE, 1'b0);

    // Both bit 31 = 0, rs1 = rs2
    test_alu(4'h3, 6, 6, 3, 32'h0000_0001, 32'h0000_0001, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'h0000_0002, 32'h0000_0002, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'h0000_0100, 32'h0000_0100, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'h0000_FFFF, 32'h0000_FFFF, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'h0001_0000, 32'h0001_0000, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'h4000_0000, 32'h4000_0000, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'h5555_5555, 32'h5555_5555, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'h7FFF_FFFE, 32'h7FFF_FFFE, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'h7FFF_FFFF, 32'h7FFF_FFFF, 1'b0);

    // Equal values in different registers
    test_alu(4'h3, 1, 2, 3, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h7FFF_FFFF, 32'h7FFF_FFFF, 1'b0);

    // Both bit 31 = 1, rs1 < rs2
    test_alu(4'h3, 1, 2, 3, 32'h8000_0000, 32'h8000_0001, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h8000_0001, 32'h8000_0002, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h8000_00FF, 32'h8000_0100, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h8000_0002, 32'h8000_FFFF, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h8000_FFFF, 32'h8001_0000, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h9234_5678, 32'h9234_5679, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h8000_0001, 32'hC000_0000, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h9234_5679, 32'hD555_5555, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'hC000_0000, 32'hFFFF_FFFE, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'hFFFF_FFFE, 32'hFFFF_FFFF, 1'b0);

    // Both bit 31 = 1, rs1 > rs2
    test_alu(4'h3, 1, 2, 3, 32'h8000_0001, 32'h8000_0000, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h8000_0002, 32'h8000_0001, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h8000_0100, 32'h8000_00FF, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h8000_FFFF, 32'h8000_0002, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h8001_0000, 32'h8000_FFFF, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h9234_5679, 32'h9234_5678, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'hC000_0000, 32'h8000_0001, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'hD555_5555, 32'h9234_5679, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'hFFFF_FFFE, 32'hC000_0000, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'hFFFF_FFFF, 32'hFFFF_FFFE, 1'b0);

    // Both bit 31 = 1, rs1 = rs2
    test_alu(4'h3, 6, 6, 3, 32'h8000_0001, 32'h8000_0001, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'h8000_0002, 32'h8000_0002, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'h8000_0100, 32'h8000_0100, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'h8000_FFFF, 32'h8000_FFFF, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'h8001_0000, 32'h8001_0000, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'h9234_5679, 32'h9234_5679, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'hC000_0000, 32'hC000_0000, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'hD555_5555, 32'hD555_5555, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'hFFFF_FFFE, 32'hFFFF_FFFE, 1'b0);
    test_alu(4'h3, 6, 6, 3, 32'hFFFF_FFFF, 32'hFFFF_FFFF, 1'b0);

    // Equal values in different registers
    test_alu(4'h3, 1, 2, 3, 32'h9234_5679, 32'h9234_5679, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'hFFFF_FFFF, 32'hFFFF_FFFF, 1'b0);

    // rd = rs1
    test_alu(4'h3, 7, 8, 7, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h3, 7, 8, 7, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs2
    test_alu(4'h3, 9, 10, 10, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h3, 9, 10, 10, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs1 = rs2
    test_alu(4'h3, 11, 11, 11, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h3, 11, 11, 11, 32'h89AB_CDEF, 32'h89AB_CDEF, 1'b0);

    // rd = x0
    test_alu(4'h3, 12, 13, 0, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h3, 12, 13, 0, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rs1 = x0
    test_alu(4'h3, 0, 14, 15, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h3, 0, 14, 15, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rs2 = x0
    test_alu(4'h3, 16, 0, 17, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h3, 16, 0, 17, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // Comparison boundaries
    test_alu(4'h3, 1, 2, 3, 32'h8000_0000, 32'h8000_0001, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h8000_0000, 32'h7FFF_FFFF, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h7FFF_FFFF, 32'h8000_0000, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h0000_0000, 32'h7FFF_FFFF, 1'b0);
    test_alu(4'h3, 1, 2, 3, 32'h7FFF_FFFF, 32'h0000_0000, 1'b0);

    //SLTU
    rand_alu(4'h4, RAND_COUNT, 1'b0);

    // Both bit 31 = 0, rs1 < rs2
    test_alu(4'h4, 1, 2, 3, 32'h0000_0000, 32'h0000_0001, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h0000_0001, 32'h0000_0002, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h0000_00FF, 32'h0000_0100, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h0000_0002, 32'h0000_FFFF, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h0000_FFFF, 32'h0001_0000, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h1234_5678, 32'h1234_5679, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h0000_0001, 32'h4000_0000, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h1234_5679, 32'h5555_5555, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h4000_0000, 32'h7FFF_FFFE, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h7FFF_FFFE, 32'h7FFF_FFFF, 1'b0);

    // Both bit 31 = 0, rs1 > rs2
    test_alu(4'h4, 1, 2, 3, 32'h0000_0001, 32'h0000_0000, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h0000_0002, 32'h0000_0001, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h0000_0100, 32'h0000_00FF, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h0000_FFFF, 32'h0000_0002, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h0001_0000, 32'h0000_FFFF, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h1234_5679, 32'h1234_5678, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h4000_0000, 32'h0000_0001, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h5555_5555, 32'h1234_5679, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h7FFF_FFFE, 32'h4000_0000, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h7FFF_FFFF, 32'h7FFF_FFFE, 1'b0);

    // Both bit 31 = 0, rs1 = rs2
    test_alu(4'h4, 6, 6, 3, 32'h0000_0001, 32'h0000_0001, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'h0000_0002, 32'h0000_0002, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'h0000_0100, 32'h0000_0100, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'h0000_FFFF, 32'h0000_FFFF, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'h0001_0000, 32'h0001_0000, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'h4000_0000, 32'h4000_0000, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'h5555_5555, 32'h5555_5555, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'h7FFF_FFFE, 32'h7FFF_FFFE, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'h7FFF_FFFF, 32'h7FFF_FFFF, 1'b0);

    // Equal values in different registers
    test_alu(4'h4, 1, 2, 3, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h7FFF_FFFF, 32'h7FFF_FFFF, 1'b0);

    // Both bit 31 = 1, rs1 < rs2
    test_alu(4'h4, 1, 2, 3, 32'h8000_0000, 32'h8000_0001, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h8000_0001, 32'h8000_0002, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h8000_00FF, 32'h8000_0100, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h8000_0002, 32'h8000_FFFF, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h8000_FFFF, 32'h8001_0000, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h9234_5678, 32'h9234_5679, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h8000_0001, 32'hC000_0000, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h9234_5679, 32'hD555_5555, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'hC000_0000, 32'hFFFF_FFFE, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'hFFFF_FFFE, 32'hFFFF_FFFF, 1'b0);

    // Both bit 31 = 1, rs1 > rs2
    test_alu(4'h4, 1, 2, 3, 32'h8000_0001, 32'h8000_0000, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h8000_0002, 32'h8000_0001, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h8000_0100, 32'h8000_00FF, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h8000_FFFF, 32'h8000_0002, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h8001_0000, 32'h8000_FFFF, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h9234_5679, 32'h9234_5678, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'hC000_0000, 32'h8000_0001, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'hD555_5555, 32'h9234_5679, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'hFFFF_FFFE, 32'hC000_0000, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'hFFFF_FFFF, 32'hFFFF_FFFE, 1'b0);

    // Both bit 31 = 1, rs1 = rs2
    test_alu(4'h4, 6, 6, 3, 32'h8000_0001, 32'h8000_0001, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'h8000_0002, 32'h8000_0002, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'h8000_0100, 32'h8000_0100, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'h8000_FFFF, 32'h8000_FFFF, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'h8001_0000, 32'h8001_0000, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'h9234_5679, 32'h9234_5679, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'hC000_0000, 32'hC000_0000, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'hD555_5555, 32'hD555_5555, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'hFFFF_FFFE, 32'hFFFF_FFFE, 1'b0);
    test_alu(4'h4, 6, 6, 3, 32'hFFFF_FFFF, 32'hFFFF_FFFF, 1'b0);

    // Equal values in different registers
    test_alu(4'h4, 1, 2, 3, 32'h9234_5679, 32'h9234_5679, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'hFFFF_FFFF, 32'hFFFF_FFFF, 1'b0);

    // rd = rs1
    test_alu(4'h4, 7, 8, 7, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h4, 7, 8, 7, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs2
    test_alu(4'h4, 9, 10, 10, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h4, 9, 10, 10, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs1 = rs2
    test_alu(4'h4, 11, 11, 11, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h4, 11, 11, 11, 32'h89AB_CDEF, 32'h89AB_CDEF, 1'b0);

    // rd = x0
    test_alu(4'h4, 12, 13, 0, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h4, 12, 13, 0, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rs1 = x0
    test_alu(4'h4, 0, 14, 15, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h4, 0, 14, 15, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rs2 = x0
    test_alu(4'h4, 16, 0, 17, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h4, 16, 0, 17, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // Comparison boundaries
    test_alu(4'h4, 1, 2, 3, 32'h8000_0000, 32'h8000_0001, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h8000_0000, 32'h7FFF_FFFF, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h7FFF_FFFF, 32'h8000_0000, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h0000_0000, 32'h7FFF_FFFF, 1'b0);
    test_alu(4'h4, 1, 2, 3, 32'h7FFF_FFFF, 32'h0000_0000, 1'b0);

    //XOR
    rand_alu(4'h5, RAND_COUNT, 1'b0);

    // rs1 = rs2
    test_alu(4'h5, 4, 4, 3, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h5, 4, 4, 3, 32'h89AB_CDEF, 32'h89AB_CDEF, 1'b0);
    test_alu(4'h5, 4, 4, 3, 32'hFFFF_FFFF, 32'hFFFF_FFFF, 1'b0);
    test_alu(4'h5, 4, 4, 3, 32'hAAAA_AAAA, 32'hAAAA_AAAA, 1'b0);
    test_alu(4'h5, 4, 4, 3, 32'h8000_0000, 32'h8000_0000, 1'b0);

    // Complementary values
    test_alu(4'h5, 1, 2, 3, 32'h1234_5679, 32'hEDCB_A986, 1'b0);
    test_alu(4'h5, 1, 2, 3, 32'h89AB_CDEF, 32'h7654_3210, 1'b0);
    test_alu(4'h5, 1, 2, 3, 32'hDEAD_BEEF, 32'h2152_4110, 1'b0);
    test_alu(4'h5, 1, 2, 3, 32'h8000_0000, 32'h7FFF_FFFF, 1'b0);
    test_alu(4'h5, 1, 2, 3, 32'hF00F_F00F, 32'h0FF0_0FF0, 1'b0);

    // Invert low half
    test_alu(4'h5, 1, 2, 3, 32'h1234_5679, 32'h0000_FFFF, 1'b0);
    test_alu(4'h5, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_FFFF, 1'b0);

    // rs2 value = 32'h0000_0000
    test_alu(4'h5, 1, 2, 3, 32'h1234_5679, 32'h0000_0000, 1'b0);
    test_alu(4'h5, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_0000, 1'b0);

    // rs2 value = 32'hFFFF_FFFF
    test_alu(4'h5, 1, 2, 3, 32'h1234_5679, 32'hFFFF_FFFF, 1'b0);
    test_alu(4'h5, 1, 2, 3, 32'h89AB_CDEF, 32'hFFFF_FFFF, 1'b0);

    // Alternating bits
    test_alu(4'h5, 1, 2, 3, 32'hAAAA_AAAA, 32'h5555_5555, 1'b0);
    test_alu(4'h5, 1, 2, 3, 32'h5555_5555, 32'hAAAA_AAAA, 1'b0);

    // Commutativity
    test_alu(4'h5, 1, 2, 3, 32'h1234_5679, 32'h89AB_CDEF, 1'b0);
    test_alu(4'h5, 2, 1, 3, 32'h89AB_CDEF, 32'h1234_5679, 1'b0);
    test_alu(4'h5, 1, 2, 3, 32'hDEAD_BEEF, 32'h3132_3344, 1'b0);
    test_alu(4'h5, 2, 1, 3, 32'h3132_3344, 32'hDEAD_BEEF, 1'b0);

    // rd = rs1
    test_alu(4'h5, 7, 8, 7, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h5, 7, 8, 7, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs2
    test_alu(4'h5, 9, 10, 10, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h5, 9, 10, 10, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs1 = rs2
    test_alu(4'h5, 11, 11, 11, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h5, 11, 11, 11, 32'h89AB_CDEF, 32'h89AB_CDEF, 1'b0);

    // rd = x0
    test_alu(4'h5, 12, 13, 0, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h5, 12, 13, 0, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    //SRL
    rand_alu(4'h6, RAND_COUNT, 1'b0);

    // rd = rs1
    test_alu(4'h6, 7, 8, 7, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h6, 7, 8, 7, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs2
    test_alu(4'h6, 9, 10, 10, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h6, 9, 10, 10, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs1 = rs2
    test_alu(4'h6, 11, 11, 11, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h6, 11, 11, 11, 32'h89AB_CDEF, 32'h89AB_CDEF, 1'b0);

    // rd = x0
    test_alu(4'h6, 12, 13, 0, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h6, 12, 13, 0, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rs1 = x0
    test_alu(4'h6, 0, 14, 15, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h6, 0, 14, 15, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rs2 = x0
    test_alu(4'h6, 16, 0, 17, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h6, 16, 0, 17, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // Zero data
    test_alu(4'h6, 1, 2, 3, 32'h0000_0000, 32'h0000_0003, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h0000_0000, 32'h0000_001F, 1'b0);

    // Effective shift zero, rs2 value 0
    test_alu(4'h6, 1, 2, 3, 32'h1234_5679, 32'h0000_0000, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_0000, 1'b0);

    // Effective shift zero, rs2 value 32
    test_alu(4'h6, 1, 2, 3, 32'h1234_5679, 32'h0000_0020, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_0020, 1'b0);

    // Effective shift zero, rs2 value 64
    test_alu(4'h6, 1, 2, 3, 32'h1234_5679, 32'h0000_0040, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_0040, 1'b0);

    // Effective shift zero, rs2 value 128
    test_alu(4'h6, 1, 2, 3, 32'h1234_5679, 32'h0000_0080, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_0080, 1'b0);

    // Random upper bits, shift zero
    repeat (5)
        test_alu(4'h6, 1, 2, 3, $urandom, ($urandom & 32'hFFFF_FFE0), 1'b0);

    // High bit set in shift operand
    repeat (5)
        test_alu(4'h6, 1, 2, 3, $urandom, ($urandom | 32'h8000_0000), 1'b0);

    // Compare 31 and 63
    test_alu(4'h6, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_001F, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_003F, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h4001_0001, 32'h0000_001F, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h4001_0001, 32'h0000_003F, 1'b0);

    // Compare 31 and 15
    test_alu(4'h6, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_001F, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_000F, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h4001_0001, 32'h0000_001F, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h4001_0001, 32'h0000_000F, 1'b0);

    // Move sign bit to bit zero
    repeat (5)
        test_alu(4'h6, 1, 2, 3, 32'h8000_0000, ($urandom | 32'h0000_001F), 1'b0);

    // Logical zero fill
    test_alu(4'h6, 1, 2, 3, 32'hFFFF_FFFF, 32'h0000_0001, 1'b0);

    // Clear all set bits
    test_alu(4'h6, 1, 2, 3, 32'h0000_1234, 32'h0000_0010, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h0000_ABCD, 32'h0000_0011, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h0000_FFFF, 32'h0000_0017, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h0000_9876, 32'h0000_001C, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h0000_5A5A, 32'h0000_001F, 1'b0);

    // Shift data pattern by 4
    test_alu(4'h6, 1, 2, 3, 32'h1234_0000, 32'h0000_0004, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'hABCD_0000, 32'h0000_0004, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'hFFFF_0000, 32'h0000_0004, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h9876_0000, 32'h0000_0004, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h5A5A_0000, 32'h0000_0004, 1'b0);

    // Shift data pattern by 8
    test_alu(4'h6, 1, 2, 3, 32'h1234_0000, 32'h0000_0008, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'hABCD_0000, 32'h0000_0008, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'hFFFF_0000, 32'h0000_0008, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h9876_0000, 32'h0000_0008, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h5A5A_0000, 32'h0000_0008, 1'b0);

    // Shift data pattern by 12
    test_alu(4'h6, 1, 2, 3, 32'h1234_0000, 32'h0000_000C, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'hABCD_0000, 32'h0000_000C, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'hFFFF_0000, 32'h0000_000C, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h9876_0000, 32'h0000_000C, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h5A5A_0000, 32'h0000_000C, 1'b0);

    // Shift data pattern by 16
    test_alu(4'h6, 1, 2, 3, 32'h1234_0000, 32'h0000_0010, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'hABCD_0000, 32'h0000_0010, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'hFFFF_0000, 32'h0000_0010, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h9876_0000, 32'h0000_0010, 1'b0);
    test_alu(4'h6, 1, 2, 3, 32'h5A5A_0000, 32'h0000_0010, 1'b0);

    //SRA
    rand_alu(4'h7, RAND_COUNT, 1'b0);

    // rd = rs1
    test_alu(4'h7, 7, 8, 7, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h7, 7, 8, 7, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs2
    test_alu(4'h7, 9, 10, 10, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h7, 9, 10, 10, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs1 = rs2
    test_alu(4'h7, 11, 11, 11, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h7, 11, 11, 11, 32'h89AB_CDEF, 32'h89AB_CDEF, 1'b0);

    // rd = x0
    test_alu(4'h7, 12, 13, 0, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h7, 12, 13, 0, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rs1 = x0
    test_alu(4'h7, 0, 14, 15, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h7, 0, 14, 15, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rs2 = x0
    test_alu(4'h7, 16, 0, 17, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h7, 16, 0, 17, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // Zero data
    test_alu(4'h7, 1, 2, 3, 32'h0000_0000, 32'h0000_0003, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h0000_0000, 32'h0000_001F, 1'b0);

    // Effective shift zero, rs2 value 0
    test_alu(4'h7, 1, 2, 3, 32'h1234_5679, 32'h0000_0000, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_0000, 1'b0);

    // Effective shift zero, rs2 value 32
    test_alu(4'h7, 1, 2, 3, 32'h1234_5679, 32'h0000_0020, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_0020, 1'b0);

    // Effective shift zero, rs2 value 64
    test_alu(4'h7, 1, 2, 3, 32'h1234_5679, 32'h0000_0040, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_0040, 1'b0);

    // Effective shift zero, rs2 value 128
    test_alu(4'h7, 1, 2, 3, 32'h1234_5679, 32'h0000_0080, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_0080, 1'b0);

    // Random upper bits, shift zero
    repeat (5)
        test_alu(4'h7, 1, 2, 3, $urandom, ($urandom & 32'hFFFF_FFE0), 1'b0);

    // Compare 31 and 63
    test_alu(4'h7, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_001F, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_003F, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h4001_0001, 32'h0000_001F, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h4001_0001, 32'h0000_003F, 1'b0);

    // Compare 31 and 15
    test_alu(4'h7, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_001F, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_000F, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h4001_0001, 32'h0000_001F, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h4001_0001, 32'h0000_000F, 1'b0);

    // Sign extension by 4
    test_alu(4'h7, 1, 2, 3, 32'h8000_0009, 32'h0000_0004, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h8000_000F, 32'h0000_0004, 1'b0);

    // Sign extension by 8
    test_alu(4'h7, 1, 2, 3, 32'h8000_0079, 32'h0000_0008, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h8000_00EF, 32'h0000_0008, 1'b0);

    // Sign extension by 12
    test_alu(4'h7, 1, 2, 3, 32'h8000_0679, 32'h0000_000C, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h8000_0DEF, 32'h0000_000C, 1'b0);

    // Sign extension by 16
    test_alu(4'h7, 1, 2, 3, 32'h8000_5679, 32'h0000_0010, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h8000_CDEF, 32'h0000_0010, 1'b0);

    // Negative data shifted by 31
    repeat (10)
        test_alu(4'h7, 1, 2, 3, ($urandom | 32'h8000_0000), 32'h0000_001F, 1'b0);

    // Most negative value
    test_alu(4'h7, 1, 2, 3, 32'h8000_0000, 32'h0000_001F, 1'b0);

    // All ones
    repeat (3)
        test_alu(4'h7, 1, 2, 3, 32'hFFFF_FFFF, $urandom, 1'b0);

    // Clear all set bits
    test_alu(4'h7, 1, 2, 3, 32'h0000_1234, 32'h0000_0010, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h0000_ABCD, 32'h0000_0011, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h0000_FFFF, 32'h0000_0017, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h0000_9876, 32'h0000_001C, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h0000_5A5A, 32'h0000_001F, 1'b0);

    // Shift data pattern by 4
    test_alu(4'h7, 1, 2, 3, 32'h0123_4000, 32'h0000_0004, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h0ABC_D000, 32'h0000_0004, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h0FFF_F000, 32'h0000_0004, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h0987_6000, 32'h0000_0004, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h05A5_A000, 32'h0000_0004, 1'b0);

    // Shift data pattern by 8
    test_alu(4'h7, 1, 2, 3, 32'h0123_4000, 32'h0000_0008, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h0ABC_D000, 32'h0000_0008, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h0FFF_F000, 32'h0000_0008, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h0987_6000, 32'h0000_0008, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h05A5_A000, 32'h0000_0008, 1'b0);

    // Shift data pattern by 12
    test_alu(4'h7, 1, 2, 3, 32'h0123_4000, 32'h0000_000C, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h0ABC_D000, 32'h0000_000C, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h0FFF_F000, 32'h0000_000C, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h0987_6000, 32'h0000_000C, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h05A5_A000, 32'h0000_000C, 1'b0);

    // Shift data pattern by 16
    test_alu(4'h7, 1, 2, 3, 32'h0123_4000, 32'h0000_0010, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h0ABC_D000, 32'h0000_0010, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h0FFF_F000, 32'h0000_0010, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h0987_6000, 32'h0000_0010, 1'b0);
    test_alu(4'h7, 1, 2, 3, 32'h05A5_A000, 32'h0000_0010, 1'b0);

    //OR
    rand_alu(4'h8, RAND_COUNT, 1'b0);

    // rs1 value = 32'h0000_0000
    test_alu(4'h8, 1, 2, 3, 32'h0000_0000, 32'h1234_5679, 1'b0);
    test_alu(4'h8, 1, 2, 3, 32'h0000_0000, 32'h89AB_CDEF, 1'b0);

    // rs2 value = 32'h0000_0000
    test_alu(4'h8, 1, 2, 3, 32'h1234_5679, 32'h0000_0000, 1'b0);
    test_alu(4'h8, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_0000, 1'b0);

    // rs1 value = 32'hFFFF_FFFF
    test_alu(4'h8, 1, 2, 3, 32'hFFFF_FFFF, 32'h1234_5679, 1'b0);
    test_alu(4'h8, 1, 2, 3, 32'hFFFF_FFFF, 32'h89AB_CDEF, 1'b0);

    // rs2 value = 32'hFFFF_FFFF
    test_alu(4'h8, 1, 2, 3, 32'h1234_5679, 32'hFFFF_FFFF, 1'b0);
    test_alu(4'h8, 1, 2, 3, 32'h89AB_CDEF, 32'hFFFF_FFFF, 1'b0);

    // Alternating bits
    test_alu(4'h8, 1, 2, 3, 32'hAAAA_AAAA, 32'h5555_5555, 1'b0);
    test_alu(4'h8, 1, 2, 3, 32'h5555_5555, 32'hAAAA_AAAA, 1'b0);

    // Commutativity
    test_alu(4'h8, 1, 2, 3, 32'h1234_5679, 32'h89AB_CDEF, 1'b0);
    test_alu(4'h8, 2, 1, 3, 32'h89AB_CDEF, 32'h1234_5679, 1'b0);
    test_alu(4'h8, 1, 2, 3, 32'hDEAD_BEEF, 32'h3132_3344, 1'b0);
    test_alu(4'h8, 2, 1, 3, 32'h3132_3344, 32'hDEAD_BEEF, 1'b0);

    // rd = rs1
    test_alu(4'h8, 7, 8, 7, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h8, 7, 8, 7, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs2
    test_alu(4'h8, 9, 10, 10, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h8, 9, 10, 10, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs1 = rs2
    test_alu(4'h8, 11, 11, 11, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h8, 11, 11, 11, 32'h89AB_CDEF, 32'h89AB_CDEF, 1'b0);

    // rd = x0
    test_alu(4'h8, 12, 13, 0, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h8, 12, 13, 0, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // Byte mask 32'h00FF_FFFF
    test_alu(4'h8, 1, 2, 3, 32'h00FF_FFFF, 32'h1234_5679, 1'b0);
    test_alu(4'h8, 1, 2, 3, 32'h00FF_FFFF, 32'h89AB_CDEF, 1'b0);

    // Byte mask 32'hFF00_FFFF
    test_alu(4'h8, 1, 2, 3, 32'h1234_5679, 32'hFF00_FFFF, 1'b0);
    test_alu(4'h8, 1, 2, 3, 32'h89AB_CDEF, 32'hFF00_FFFF, 1'b0);

    // Byte mask 32'hFFFF_00FF
    test_alu(4'h8, 1, 2, 3, 32'hFFFF_00FF, 32'h1234_5679, 1'b0);
    test_alu(4'h8, 1, 2, 3, 32'hFFFF_00FF, 32'h89AB_CDEF, 1'b0);

    // Byte mask 32'hFFFF_FF00
    test_alu(4'h8, 1, 2, 3, 32'h1234_5679, 32'hFFFF_FF00, 1'b0);
    test_alu(4'h8, 1, 2, 3, 32'h89AB_CDEF, 32'hFFFF_FF00, 1'b0);

    //AND
    rand_alu(4'h9, RAND_COUNT, 1'b0);

    // rs1 value = 32'h0000_0000
    test_alu(4'h9, 1, 2, 3, 32'h0000_0000, 32'h1234_5679, 1'b0);
    test_alu(4'h9, 1, 2, 3, 32'h0000_0000, 32'h89AB_CDEF, 1'b0);

    // rs2 value = 32'h0000_0000
    test_alu(4'h9, 1, 2, 3, 32'h1234_5679, 32'h0000_0000, 1'b0);
    test_alu(4'h9, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_0000, 1'b0);

    // rs1 value = 32'hFFFF_FFFF
    test_alu(4'h9, 1, 2, 3, 32'hFFFF_FFFF, 32'h1234_5679, 1'b0);
    test_alu(4'h9, 1, 2, 3, 32'hFFFF_FFFF, 32'h89AB_CDEF, 1'b0);

    // rs2 value = 32'hFFFF_FFFF
    test_alu(4'h9, 1, 2, 3, 32'h1234_5679, 32'hFFFF_FFFF, 1'b0);
    test_alu(4'h9, 1, 2, 3, 32'h89AB_CDEF, 32'hFFFF_FFFF, 1'b0);

    // Alternating bits
    test_alu(4'h9, 1, 2, 3, 32'hAAAA_AAAA, 32'h5555_5555, 1'b0);
    test_alu(4'h9, 1, 2, 3, 32'h5555_5555, 32'hAAAA_AAAA, 1'b0);

    // Commutativity
    test_alu(4'h9, 1, 2, 3, 32'h1234_5679, 32'h89AB_CDEF, 1'b0);
    test_alu(4'h9, 2, 1, 3, 32'h89AB_CDEF, 32'h1234_5679, 1'b0);
    test_alu(4'h9, 1, 2, 3, 32'hDEAD_BEEF, 32'h3132_3344, 1'b0);
    test_alu(4'h9, 2, 1, 3, 32'h3132_3344, 32'hDEAD_BEEF, 1'b0);

    // rs1 = rs2
    test_alu(4'h9, 5, 5, 6, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h9, 5, 5, 6, 32'h89AB_CDEF, 32'h89AB_CDEF, 1'b0);

    // rd = rs1
    test_alu(4'h9, 7, 8, 7, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h9, 7, 8, 7, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs2
    test_alu(4'h9, 9, 10, 10, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h9, 9, 10, 10, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // rd = rs1 = rs2
    test_alu(4'h9, 11, 11, 11, 32'h1234_5679, 32'h1234_5679, 1'b0);
    test_alu(4'h9, 11, 11, 11, 32'h89AB_CDEF, 32'h89AB_CDEF, 1'b0);

    // rd = x0
    test_alu(4'h9, 12, 13, 0, 32'h1234_5679, 32'h7654_3214, 1'b0);
    test_alu(4'h9, 12, 13, 0, 32'h89AB_CDEF, 32'h8123_4567, 1'b0);

    // Byte mask 32'hFF00_0000
    test_alu(4'h9, 1, 2, 3, 32'hFF00_0000, 32'h1234_5679, 1'b0);
    test_alu(4'h9, 1, 2, 3, 32'hFF00_0000, 32'h89AB_CDEF, 1'b0);

    // Byte mask 32'h00FF_0000
    test_alu(4'h9, 1, 2, 3, 32'h1234_5679, 32'h00FF_0000, 1'b0);
    test_alu(4'h9, 1, 2, 3, 32'h89AB_CDEF, 32'h00FF_0000, 1'b0);

    // Byte mask 32'h0000_FF00
    test_alu(4'h9, 1, 2, 3, 32'h0000_FF00, 32'h1234_5679, 1'b0);
    test_alu(4'h9, 1, 2, 3, 32'h0000_FF00, 32'h89AB_CDEF, 1'b0);

    // Byte mask 32'h0000_00FF
    test_alu(4'h9, 1, 2, 3, 32'h1234_5679, 32'h0000_00FF, 1'b0);
    test_alu(4'h9, 1, 2, 3, 32'h89AB_CDEF, 32'h0000_00FF, 1'b0);

    //ADDI
    rand_alu(4'h0, RAND_COUNT, 1'b1);

    // Random negative immediates from 0x800 through 0x8FF
    repeat (15)
        test_alu(4'h0, $urandom_range(31, 1), 0, $urandom_range(31, 1), $urandom, $urandom_range(12'h8FF, 12'h800), 1'b1);

    // rd = x0
    test_alu(4'h0, 1, 0, 0, 32'h1234_5678, 12'h001, 1'b1);
    test_alu(4'h0, 2, 0, 0, 32'h89AB_CDEF, 12'h800, 1'b1);

    // rs1 = x0
    test_alu(4'h0, 0, 0, 1, 32'h0000_0000, 12'h001, 1'b1);
    test_alu(4'h0, 0, 0, 2, 32'h0000_0000, 12'h7FF, 1'b1);
    test_alu(4'h0, 0, 0, 3, 32'h0000_0000, 12'h800, 1'b1);
    test_alu(4'h0, 0, 0, 4, 32'h0000_0000, 12'hABC, 1'b1);
    test_alu(4'h0, 0, 0, 5, 32'h0000_0000, 12'hFFF, 1'b1);

    // rd = rs1
    test_alu(4'h0, 4, 0, 4, 32'h1234_5678, 12'h123, 1'b1);
    test_alu(4'h0, 5, 0, 5, 32'h89AB_CDEF, 12'hFED, 1'b1);

    // Zero immediate
    test_alu(4'h0, 1, 0, 3, 32'h1234_5678, 12'h000, 1'b1);
    test_alu(4'h0, 1, 0, 3, 32'h89AB_CDEF, 12'h000, 1'b1);

    // Wraparound and sign extension
    test_alu(4'h0, 1, 0, 3, 32'hFFFF_FFFF, 12'h001, 1'b1);
    test_alu(4'h0, 1, 0, 3, 32'h0000_0000, 12'h800, 1'b1);
    test_alu(4'h0, 1, 0, 3, 32'h0000_0000, 12'h7FF, 1'b1);
    test_alu(4'h0, 1, 0, 3, 32'h0000_0000, 12'hFFF, 1'b1);
    test_alu(4'h0, 1, 0, 3, 32'h7FFF_FFFF, 12'h001, 1'b1);
    test_alu(4'h0, 1, 0, 3, 32'h8000_0000, 12'hFFF, 1'b1);

    // Zero data and a negative immediate starting with 8
    test_alu(4'h0, 1, 0, 3, 32'h0000_0000, 12'h801, 1'b1);
    test_alu(4'h0, 1, 0, 3, 32'h0000_0000, 12'h812, 1'b1);
    test_alu(4'h0, 1, 0, 3, 32'h0000_0000, 12'h855, 1'b1);
    test_alu(4'h0, 1, 0, 3, 32'h0000_0000, 12'h8A5, 1'b1);
    test_alu(4'h0, 1, 0, 3, 32'h0000_0000, 12'h8FF, 1'b1);

    //XORI
    rand_alu(4'h5, RAND_COUNT, 1'b1);

    // rd = x0
    test_alu(4'h5, 1, 0, 0, 32'h1234_5678, 12'h001, 1'b1);
    test_alu(4'h5, 2, 0, 0, 32'h89AB_CDEF, 12'h800, 1'b1);

    // rs1 = x0
    test_alu(4'h5, 0, 0, 1, 32'h0000_0000, 12'h001, 1'b1);
    test_alu(4'h5, 0, 0, 2, 32'h0000_0000, 12'h7FF, 1'b1);
    test_alu(4'h5, 0, 0, 3, 32'h0000_0000, 12'h800, 1'b1);
    test_alu(4'h5, 0, 0, 4, 32'h0000_0000, 12'hABC, 1'b1);
    test_alu(4'h5, 0, 0, 5, 32'h0000_0000, 12'hFFF, 1'b1);

    // rd = rs1
    test_alu(4'h5, 4, 0, 4, 32'h1234_5678, 12'h123, 1'b1);
    test_alu(4'h5, 5, 0, 5, 32'h89AB_CDEF, 12'hFED, 1'b1);

    // Zero immediate
    test_alu(4'h5, 1, 0, 3, 32'h1234_5678, 12'h000, 1'b1);
    test_alu(4'h5, 1, 0, 3, 32'h89AB_CDEF, 12'h000, 1'b1);

    // Zero and all-ones combinations
    test_alu(4'h5, 1, 0, 3, 32'h0000_0000, 12'h000, 1'b1);
    test_alu(4'h5, 1, 0, 3, 32'h0000_0000, 12'hFFF, 1'b1);
    test_alu(4'h5, 1, 0, 3, 32'hFFFF_FFFF, 12'h000, 1'b1);
    test_alu(4'h5, 1, 0, 3, 32'hFFFF_FFFF, 12'hFFF, 1'b1);

    // Invert all bits
    test_alu(4'h5, 1, 0, 3, 32'h1234_5678, 12'hFFF, 1'b1);
    test_alu(4'h5, 1, 0, 3, 32'h89AB_CDEF, 12'hFFF, 1'b1);

    // Invert bits [10:0] only
    test_alu(4'h5, 1, 0, 3, 32'h1234_5678, 12'h7FF, 1'b1);
    test_alu(4'h5, 1, 0, 3, 32'h89AB_CDEF, 12'h7FF, 1'b1);

    // Invert bits [31:11] only
    test_alu(4'h5, 1, 0, 3, 32'h1234_5678, 12'h800, 1'b1);
    test_alu(4'h5, 1, 0, 3, 32'h89AB_CDEF, 12'h800, 1'b1);

// op imm rs1 base rd stored_value

test_load(0,  3,  1, 100, 3, 32'h80FF7F01); // LB
test_load(1,  2,  1, 100, 3, 32'h80FF7F01); // LH
test_load(2,  0,  1, 100, 3, 32'h80FF7F01); // LW
test_load(3,  3,  1, 100, 3, 32'h80FF7F01); // LBU
test_load(4,  2,  1, 100, 3, 32'h80FF7F01); // LHU

end

	$display("ALL TESTS PASSED");


	$stop;
end


endmodule