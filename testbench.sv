//Mohammad Bazzar	1222028	Ahmad Afaneh - 2
//Amro Qutna	1231229	Ahmad Afaneh - 2
//Malek Zeghari	1230358	Ahmad Afaneh - 3


//=====================================================
// TEST BENCH
//=====================================================

module tb_Pipelined_Processor();
    reg clk, reset;
    integer i;
    reg [31:0] cycle_count;

    Pipelined_Predicated_RISC uut (.clk(clk), .reset(reset));
    always #5 clk = ~clk;

    function [8*6-1:0] get_mnemonic;
        input [31:0] instr;
        reg [4:0] op;
        begin
            op = instr[31:27];
            if (instr == 32'h0) get_mnemonic = "NOP   ";
            else case(op)
                // Arithmetic R-Type
                5'd0:  get_mnemonic = "ADD   ";
                5'd1:  get_mnemonic = "SUB   ";
                5'd2:  get_mnemonic = "OR    ";
                5'd3:  get_mnemonic = "NOR   ";
                5'd4:  get_mnemonic = "AND   ";

                // Immediate I-Type
                5'd5:  get_mnemonic = "ADDI  ";
                5'd6:  get_mnemonic = "ORI   ";
                5'd7:  get_mnemonic = "NORI  ";
                5'd9:  get_mnemonic = "ANDI  ";

                // Memory & Control
                5'd10: get_mnemonic = "LW    ";
                5'd11: get_mnemonic = "SW    ";
                5'd12: get_mnemonic = "JUMP  ";
                5'd13: get_mnemonic = "CALL  ";
                5'd14: get_mnemonic = "JR    ";
                
                default: get_mnemonic = "UNK   ";
            endcase
        end
    endfunction

    initial begin
        clk = 0; reset = 1; cycle_count = 0;
        $display("-------------------------------------------------------------------------------------------------------------------------");
        $display(" Time | Cyc |   IF   |   ID   |   EX   |  MEM   |   WB   | Stall | Hazard/Fwd  | R1(Val) | R2(Val) | R3(Val) | R31(RA)");
        $display("-------------------------------------------------------------------------------------------------------------------------");
        
        #10 reset = 0;
        
        #600; 
        
        $display("-------------------------------------------------------------------------------------------------------------------------");
        $display("FINAL REGISTER STATE:");
        for (i = 0; i < 32; i = i + 1) begin
            $write("R%-2d: %-11d  ", i, uut.datapath.rf.registers[i]); 
            if ((i+1) % 4 == 0) $display("");
        end
        $finish;
    end

    always @(negedge clk) begin
        reg [8*6-1:0] if_str;
        reg [8*6-1:0] id_str;
        reg [8*6-1:0] ex_str;
        reg [8*6-1:0] mem_str;
        reg [8*6-1:0] wb_str;
        reg [9*8:0] hazard_info;

        if (!reset) begin
            cycle_count = cycle_count + 1;
            
            if_str = get_mnemonic(uut.datapath.IF_instr);

            if (uut.datapath.ID_instr == 0) id_str = "---   ";
            else id_str = get_mnemonic(uut.datapath.ID_instr);

            if (uut.datapath.EX_RegWrite || uut.datapath.EX_MemWrite || uut.datapath.EX_MemRead)
                ex_str = get_mnemonic(uut.datapath.imem.rom[uut.datapath.EX_pc_plus_1 - 1]);
            else ex_str = "---   ";

            if (uut.datapath.MEM_RegWrite || uut.datapath.MEM_MemWrite || uut.datapath.MEM_MemRead)
                mem_str = get_mnemonic(uut.datapath.imem.rom[uut.datapath.MEM_pc_plus_1 - 1]);
            else mem_str = "---   ";

            if (uut.datapath.WB_RegWrite)
                wb_str = get_mnemonic(uut.datapath.imem.rom[uut.datapath.WB_pc_plus_1 - 1]);
            else wb_str = "---   ";

            hazard_info = "";
            if (uut.datapath.stall) hazard_info = "STALL"; 
            else if (uut.datapath.ForwardA != 0 || uut.datapath.ForwardB != 0) begin
                if (uut.datapath.ForwardA == 1 || uut.datapath.ForwardB == 1) hazard_info = "FWD(MEM)";
                if (uut.datapath.ForwardA == 2 || uut.datapath.ForwardB == 2) hazard_info = "FWD(WB)";
            end
            
            $display(" %4t | %3d | %s | %s | %s | %s | %s |   %b   | %-11s |   %2d    |   %2d    |   %2d    |   %2d", 
                $time, cycle_count,
                if_str, id_str, ex_str, mem_str, wb_str,
                uut.datapath.stall, hazard_info,
                uut.datapath.rf.registers[1], 
                uut.datapath.rf.registers[2], 
                uut.datapath.rf.registers[3],
                uut.datapath.rf.registers[31]
            );
        end
    end
endmodule