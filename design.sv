//Mohammad Bazzar	1222028	Ahmad Afaneh - 2
//Amro Qutna	1231229	Ahmad Afaneh - 2
//Malek Zeghari	1230358	Ahmad Afaneh - 3


// ==========================================================
// 1. TOP LEVEL MODULE
// ==========================================================
module Pipelined_Predicated_RISC (
    input clk,
    input reset
);
    wire [4:0] opcode;
    wire reg_write, alu_src, mem_read, mem_write, ext_type, stall;
    wire rt_sel, reg_dst;
    wire [3:0] alu_control;
    wire [1:0] mem_to_reg, pc_src;

    Control_Unit control (
        .opcode(opcode),
        .stall(stall),
        .RegWrite(reg_write),
        .ALUSrc(alu_src),
        .ALUControl(alu_control),
        .MemRead(mem_read),
        .MemWrite(mem_write),
        .MemToReg(mem_to_reg),
        .PCSrc(pc_src),
        .ExtType(ext_type),
        .RtSel(rt_sel),
        .RegDst(reg_dst)
    );

    Pipelined_Datapath datapath (
        .clk(clk),
        .reset(reset),
        .RegWrite(reg_write),
        .MemWrite(mem_write),
        .MemRead(mem_read),
        .ALUSrc(alu_src),
        .ALUControl(alu_control),
        .MemToReg(mem_to_reg),
        .PCSrc(pc_src),
        .ExtType(ext_type),
        .RtSel(rt_sel),
        .RegDst(reg_dst),
        .Opcode_Out(opcode),
        .Stall_Out(stall)
    );
endmodule

// ==========================================================
// 2. PIPELINED DATAPATH
// ==========================================================
module Pipelined_Datapath (
    input clk, reset,
    input RegWrite, MemWrite, MemRead, ALUSrc, ExtType,
    input RtSel, RegDst,
    input [3:0] ALUControl,
    input [1:0] MemToReg, PCSrc,
    output [4:0] Opcode_Out,
    output Stall_Out
);
    wire stall;
    assign Stall_Out = stall;
    
    // SIGNALS
    wire [31:0] IF_instr, IF_pc_plus_1, IF_pc_next;
    reg  [31:0] pc_reg;

    reg  [31:0] ID_instr, ID_pc_plus_1;
    wire [31:0] ID_BUS_rs, ID_BUS_rt, ID_BUS_rp, ID_imm_ext;
    wire [31:0] ID_branch_target;
    wire [4:0]  ID_rs, ID_rt, ID_rd, ID_rp;
    wire ID_predicate_met, branch_taken;

    // Internal Mux Wires
    wire [4:0] mux_rt_addr;
    wire [4:0] mux_write_addr_in;

    reg  [31:0] EX_pc_plus_1, EX_BUS_rs, EX_BUS_rt, EX_imm;
    reg  [4:0]  EX_rs, EX_rt, EX_rd_addr;
    reg         EX_RegWrite, EX_MemWrite, EX_MemRead, EX_ALUSrc, EX_predicate_met;
    reg  [3:0]  EX_ALUControl; 
    reg  [1:0]  EX_MemToReg;
    
    reg  [31:0] EX_alu_in_a, EX_fwd_rt;
    wire [31:0] EX_alu_in_b_final, EX_alu_result;
    wire [1:0]  ForwardA, ForwardB; 

    reg  [31:0] MEM_pc_plus_1, MEM_alu_result, MEM_store_data;
    reg  [4:0]  MEM_rd_addr;
    reg         MEM_RegWrite, MEM_MemWrite, MEM_MemRead, MEM_predicate_met;
    reg  [1:0]  MEM_MemToReg;
    wire [31:0] MEM_mem_read_data;

    reg  [31:0] WB_pc_plus_1, WB_alu_result, WB_mem_read_data;
    reg  [4:0]  WB_rd_addr;
    reg         WB_RegWrite, WB_predicate_met;
    reg  [1:0]  WB_MemToReg;
    reg  [31:0] WB_final_data;

    // ==========================================================
    // STAGE 1: IF
    // ==========================================================
    assign IF_pc_plus_1 = pc_reg + 1;
    assign IF_pc_next = (branch_taken) ? ID_branch_target : IF_pc_plus_1;

    always @(posedge clk or posedge reset) begin
        if (reset) pc_reg <= 0;
        else if (!stall) pc_reg <= IF_pc_next;
    end
    InstructionMemory imem (.address(pc_reg), .instruction(IF_instr));

    // ==========================================================
    // STAGE 2: ID
    // ==========================================================
    always @(posedge clk) begin
        if (reset || branch_taken) begin ID_instr <= 0; ID_pc_plus_1 <= 0; end
        else if (!stall) begin ID_instr <= IF_instr; ID_pc_plus_1 <= IF_pc_plus_1; end
    end

    assign Opcode_Out = ID_instr[31:27];
    assign ID_rp = ID_instr[26:22];
    assign ID_rd = ID_instr[21:17];
    assign ID_rs = ID_instr[16:12];
    assign ID_rt = ID_instr[11:7];

  
    assign mux_rt_addr = (RtSel) ? ID_rd : ID_rt;
    assign mux_write_addr_in = (RegDst) ? 5'd31 : ID_rd;

    Hazard_Detection hu (
        .ID_rs(ID_rs), 
        .ID_rt(mux_rt_addr),
        .ID_rp(ID_rp),
        .EX_rd(EX_rd_addr), .MEM_rd(MEM_rd_addr),    
        .EX_MemRead(EX_MemRead), 
        .EX_RegWrite(EX_RegWrite), .MEM_RegWrite(MEM_RegWrite),
        .stall(stall)
    );

    RegisterFile rf (
        .clk(clk), .reset(reset), 
        .reg_write(WB_RegWrite && WB_predicate_met), 
        .rs(ID_rs), 
        .rt(mux_rt_addr),
        .rp(ID_rp),
        .write_reg(WB_rd_addr), 
        .write_data(WB_final_data), 
        .pc_in(IF_pc_next), 
        .BUS_rs(ID_BUS_rs), .BUS_rt(ID_BUS_rt), .BUS_rp(ID_BUS_rp)
    );
    
    Extender ext (.immediate(ID_instr[11:0]), .extend_type(ExtType), .extended_imm(ID_imm_ext));

    assign ID_predicate_met = (ID_rp == 0) ? 1 : (ID_BUS_rp != 0);
    assign ID_branch_target = (PCSrc == 2'b10) ? ID_BUS_rs : (ID_pc_plus_1 + {{10{ID_instr[21]}}, ID_instr[21:0]} - 32'd1);
    assign branch_taken = (PCSrc == 2'b01 && ID_predicate_met) || (PCSrc == 2'b10 && ID_predicate_met);
    
    wire insert_bubble = stall;

    // ==========================================================
    // STAGE 3: EX
    // ==========================================================
    always @(posedge clk) begin
        if (reset || insert_bubble) begin
            EX_RegWrite<=0; EX_MemWrite<=0; EX_MemRead<=0; EX_ALUSrc<=0; EX_ALUControl<=0; 
            EX_MemToReg<=0; EX_predicate_met<=0; 
            EX_rd_addr<=0; EX_rs<=0; EX_rt<=0; 
        end else begin
            EX_RegWrite<=RegWrite; EX_MemWrite<=MemWrite; EX_MemRead<=MemRead;
            EX_ALUSrc<=ALUSrc; EX_ALUControl<=ALUControl; EX_MemToReg<=MemToReg;
            EX_predicate_met<=ID_predicate_met; EX_pc_plus_1<=ID_pc_plus_1;
            
            EX_BUS_rs<=ID_BUS_rs; EX_BUS_rt<=ID_BUS_rt; EX_imm<=ID_imm_ext;
            
            EX_rs<=ID_rs; 
            EX_rt<=mux_rt_addr;
            EX_rd_addr <= mux_write_addr_in;
        end
    end

    Forwarding_Unit fu (
        .EX_rs(EX_rs), .EX_rt(EX_rt), 
        .MEM_rd(MEM_rd_addr), .WB_rd(WB_rd_addr),
        .MEM_RegWr(MEM_RegWrite), .WB_RegWr(WB_RegWrite),
        .ForwardA(ForwardA), .ForwardB(ForwardB)
    );

    always @(*) begin
        // Forward A Mux
        case (ForwardA)
            2'b01: EX_alu_in_a = MEM_alu_result;
            2'b10: EX_alu_in_a = WB_final_data;
            default: EX_alu_in_a = EX_BUS_rs;
        endcase
        // Forward B Mux
        case (ForwardB)
            2'b01: EX_fwd_rt = MEM_alu_result;
            2'b10: EX_fwd_rt = WB_final_data;
            default: EX_fwd_rt = EX_BUS_rt;
        endcase
    end
    
    assign EX_alu_in_b_final = (EX_ALUSrc) ? EX_imm : EX_fwd_rt;
    ALU alu (.a(EX_alu_in_a), .b(EX_alu_in_b_final), .alu_control(EX_ALUControl), .result(EX_alu_result));

    // ==========================================================
    // STAGE 4: MEM
    // ==========================================================
    always @(posedge clk) begin
        if (reset) begin MEM_RegWrite<=0; MEM_MemWrite<=0; MEM_MemRead<=0; end
        else begin
            MEM_RegWrite<=EX_RegWrite; MEM_MemWrite<=EX_MemWrite; MEM_MemRead<=EX_MemRead;
            MEM_MemToReg<=EX_MemToReg; MEM_predicate_met<=EX_predicate_met;
            MEM_pc_plus_1<=EX_pc_plus_1; MEM_alu_result<=EX_alu_result;
            MEM_store_data <= EX_fwd_rt; // Using forwarded Rt as store data
            MEM_rd_addr<=EX_rd_addr;
        end
    end
    DataMemory dmem (.clk(clk), .mem_write(MEM_MemWrite && MEM_predicate_met), .mem_read(MEM_MemRead), .address(MEM_alu_result), .write_data(MEM_store_data), .read_data(MEM_mem_read_data));

    // ==========================================================
    // STAGE 5: WB
    // ==========================================================
    always @(posedge clk) begin
        if (reset) begin WB_RegWrite<=0; end
        else begin
            WB_RegWrite<=MEM_RegWrite; WB_predicate_met<=MEM_predicate_met;
            WB_MemToReg<=MEM_MemToReg; WB_pc_plus_1<=MEM_pc_plus_1;
            WB_alu_result<=MEM_alu_result; WB_mem_read_data<=MEM_mem_read_data;
            WB_rd_addr<=MEM_rd_addr;
        end
    end
    always @(*) begin
        case (WB_MemToReg)
            2'b01: WB_final_data = WB_mem_read_data;
            2'b10: WB_final_data = WB_pc_plus_1;
            default: WB_final_data = WB_alu_result;
        endcase
    end
endmodule

// ==========================================================
// 3. HAZARD & FORWARDING
// ==========================================================
module Forwarding_Unit (
    input [4:0] EX_rs, EX_rt, 
    input [4:0] MEM_rd, WB_rd,
    input MEM_RegWr, WB_RegWr,
    output reg [1:0] ForwardA, ForwardB
);
    always @(*) begin
        // Forward A
        if (MEM_RegWr && (MEM_rd != 0) && (MEM_rd == EX_rs)) ForwardA = 2'b01;
        else if (WB_RegWr && (WB_rd != 0) && (WB_rd == EX_rs)) ForwardA = 2'b10;
        else ForwardA = 2'b00;

        // Forward B
        if (MEM_RegWr && (MEM_rd != 0) && (MEM_rd == EX_rt)) ForwardB = 2'b01;
        else if (WB_RegWr && (WB_rd != 0) && (WB_rd == EX_rt)) ForwardB = 2'b10;
        else ForwardB = 2'b00;
    end
endmodule

module Hazard_Detection (
    input [4:0] ID_rs, ID_rt, ID_rp, 
    input [4:0] EX_rd, MEM_rd,        
    input EX_MemRead, EX_RegWrite, MEM_RegWrite, 
    output reg stall
);
    always @(*) begin
        stall = 0; 
        // 1. Load-Use Hazard
        if (EX_MemRead && ((EX_rd == ID_rs) || (EX_rd == ID_rt)) && (EX_rd != 0))
            stall = 1'b1;
        
        // 2. Predicate Hazard
        if (ID_rp != 0) begin
            if (EX_RegWrite && (EX_rd == ID_rp)) stall = 1'b1;
            if (MEM_RegWrite && (MEM_rd == ID_rp)) stall = 1'b1;
        end
    end
endmodule

// ==========================================================
// 4. CONTROL UNIT
// ==========================================================
module Control_Unit (
    input [4:0] opcode,
    input stall,
    output reg RegWrite, ALUSrc, MemRead, MemWrite, ExtType,
    output reg [3:0] ALUControl,
    output reg [1:0] MemToReg, PCSrc,
    output reg RtSel, RegDst
);
    always @(*) begin
        // Defaults
        RegWrite = 0; ALUSrc = 0; ALUControl = 4'b0000;
        MemRead = 0; MemWrite = 0; MemToReg = 2'b00;
        PCSrc = 2'b00; ExtType = 1;
        RtSel = 0; 
        RegDst = 0;

        if (!stall) begin
            case (opcode)
                5'd0:  begin RegWrite = 1; ALUControl = 4'b0000; end // ADD
                5'd1:  begin RegWrite = 1; ALUControl = 4'b0001; end // SUB
                5'd2:  begin RegWrite = 1; ALUControl = 4'b0010; end // OR
                5'd3:  begin RegWrite = 1; ALUControl = 4'b0011; end // NOR
                5'd4:  begin RegWrite = 1; ALUControl = 4'b0100; end // AND
                
                // Immediate Ops
                5'd5:  begin RegWrite = 1; ALUSrc = 1; ALUControl = 4'b0000; end // ADDI
                5'd6:  begin RegWrite = 1; ALUSrc = 1; ALUControl = 4'b0010; ExtType = 0; end // ORI
                5'd7:  begin RegWrite = 1; ALUSrc = 1; ALUControl = 4'b0011; ExtType = 0; end // NORI
                5'd9:  begin RegWrite = 1; ALUSrc = 1; ALUControl = 4'b0100; ExtType = 0; end // ANDI
                
                // Memory
                5'd10: begin RegWrite = 1; ALUSrc = 1; MemRead = 1; MemToReg = 2'b01; end // LW
                
                // SW
                5'd11: begin ALUSrc = 1; MemWrite = 1; RtSel = 1; end 
                
                // Control Flow
                5'd12: begin PCSrc = 2'b01; end // JUMP
                
                // CALL
                5'd13: begin RegWrite = 1; MemToReg = 2'b10; PCSrc = 2'b01; RegDst = 1; end 
                
                5'd14: begin PCSrc = 2'b10; end // JR
            endcase
        end
    end
endmodule

// ==========================================================
// 5. Register File
// ==========================================================
module RegisterFile (
    input clk, reset, reg_write, 
    input [4:0] rs, rt, rp, 
    input [4:0] write_reg, 
    input [31:0] write_data, pc_in, 
    output [31:0] BUS_rs, BUS_rt, BUS_rp
);
    reg [31:0] registers [0:31];
    integer i;
    always @(negedge clk or posedge reset) begin
        if (reset) for(i=0; i<32; i=i+1) registers[i] <= 0;
        else begin 
            registers[30]<=pc_in; 
            if(reg_write && write_reg!=0) registers[write_reg]<=write_data; 
        end
    end
    assign BUS_rs = (rs==0)?0:registers[rs]; 
    assign BUS_rt = (rt==0)?0:registers[rt];
    assign BUS_rp = (rp==0)?1:registers[rp];
endmodule

// ==========================================================
// 6. ALU
// ==========================================================
module ALU (input [31:0] a, b, input [3:0] alu_control, output reg [31:0] result);
    always @(*) case(alu_control) 0:result=a+b; 1:result=a-b; 2:result=a|b; 3:result=~(a|b); 4:result=a&b; default:result=0; endcase
endmodule

// ==========================================================
// 7. Data Memory
// ==========================================================
module DataMemory (input clk, mem_write, mem_read, input [31:0] address, write_data, output [31:0] read_data);
    reg [31:0] ram [0:1023];
    assign read_data = (mem_read) ? ram[address] : 0;
    always @(posedge clk) if (mem_write) ram[address] <= write_data;
endmodule

// ==========================================================
// 8. Extender
// ==========================================================
module Extender (input [11:0] immediate, input extend_type, output [31:0] extended_imm);
    assign extended_imm = (extend_type) ? {{20{immediate[11]}}, immediate} : {20'b0, immediate};
endmodule

// ==========================================================
// 9. Instruction Memory
// ==========================================================
module InstructionMemory (
    input [31:0] address,
    output [31:0] instruction
);
    reg [31:0] rom [0:127];
    integer i;

    initial begin
      for (i = 0; i < 128; i = i + 1) rom[i] = 32'b0;  
      
      // ADDI R0, R3, R0, 5  #R3 = 5
      rom[1] = 32'b00101_00000_00011_00000_000000000101;
      
      // ADDI R0, R2, R0, 8  #R2 = 8
      rom[2] = 32'b00101_00000_00010_00000_000000001000;
        
      // SW R0, R3, 20(R0) -> Mem[20]=5    
      rom[3] = 32'b01011_00000_00011_00000_000000010100; 
      
      // LW R0, R10, 20(R0) -> R10=Mem[20]=5
      rom[4] = 32'b01010_00000_01010_00000_000000010100; 
      
      // SW R0, R2, 4(R0) -> Mem[4]=8
      rom[33] = 32'b01011_00000_00010_00000_000000000100; 
      
      // LW R0, R9, 4(R0) -> R9=Mem[4]=8
      rom[34] = 32'b01010_00000_01001_00000_000000000100; 
    end
    assign instruction = (address < 128) ? rom[address] : 32'b0;
endmodule