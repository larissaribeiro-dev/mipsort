//=============================================================================
// MIPSort - Processador MIPS (disciplina de Arquitetura de Sistemas Digitais e
// Laboratorio) - UFAM - Depto. de Engenharia da Computacao
//
// Autores:
//   Larissa Rafaela Ribeiro de Souza
//   Samy Mallmann
//   Paulo Filho
// Assistencia de desenvolvimento, revisao e correcoes: Claude (Anthropic)
//
// Arquivo: rtl/control_unit.v
//=============================================================================

// Unidade de controle principal. Decodifica o opcode e gera os sinais de
// controle usados pelo restante do datapath (bloco reaproveitado sem
// alteracao entre o monociclo e as entregas com pipeline).
//
// Subconjunto de instrucoes implementado:
//   R-type: add, sub, and, or, slt, sll (funct decide qual)
//   I-type: addi, lw, sw, beq, bne
//   J-type: j
//
// alu_op codifica pra alu_control o que fazer no estagio EX:
//   00 = forca ADD (lw/sw/addi), 01 = forca SUB (beq/bne), 10 = olha o funct (R-type)

module control_unit #(
    // Opcodes do subconjunto MIPS implementado (parametrizaveis)
    parameter [5:0] OPC_RTYPE = 6'b000000,
    parameter [5:0] OPC_ADDI  = 6'b001000,
    parameter [5:0] OPC_LW    = 6'b100011,
    parameter [5:0] OPC_SW    = 6'b101011,
    parameter [5:0] OPC_BEQ   = 6'b000100,
    parameter [5:0] OPC_BNE   = 6'b000101,
    parameter [5:0] OPC_J     = 6'b000010
) (
    input  wire [5:0] opcode,

    output reg         reg_dst,
    output reg         alu_src,
    output reg         mem_to_reg,
    output reg         reg_write,
    output reg         mem_read,
    output reg         mem_write,
    output reg         branch_eq,
    output reg         branch_ne,
    output reg         jump,
    output reg  [1:0]  alu_op
);

    always @(*) begin
        // Valores padrao (instrucao invalida/NOP nao altera estado nenhum)
        reg_dst    = 1'b0;
        alu_src    = 1'b0;
        mem_to_reg = 1'b0;
        reg_write  = 1'b0;
        mem_read   = 1'b0;
        mem_write  = 1'b0;
        branch_eq  = 1'b0;
        branch_ne  = 1'b0;
        jump       = 1'b0;
        alu_op     = 2'b00;

        case (opcode)
            OPC_RTYPE: begin
                reg_dst    = 1'b1;
                alu_src    = 1'b0;
                mem_to_reg = 1'b0;
                reg_write  = 1'b1;
                alu_op     = 2'b10;
            end
            OPC_ADDI: begin
                reg_dst    = 1'b0;
                alu_src    = 1'b1;
                mem_to_reg = 1'b0;
                reg_write  = 1'b1;
                alu_op     = 2'b00;
            end
            OPC_LW: begin
                reg_dst    = 1'b0;
                alu_src    = 1'b1;
                mem_to_reg = 1'b1;
                reg_write  = 1'b1;
                mem_read   = 1'b1;
                alu_op     = 2'b00;
            end
            OPC_SW: begin
                alu_src    = 1'b1;
                mem_write  = 1'b1;
                alu_op     = 2'b00;
            end
            OPC_BEQ: begin
                alu_src    = 1'b0;
                branch_eq  = 1'b1;
                alu_op     = 2'b01;
            end
            OPC_BNE: begin
                alu_src    = 1'b0;
                branch_ne  = 1'b1;
                alu_op     = 2'b01;
            end
            OPC_J: begin
                jump = 1'b1;
            end
            default: begin
                // opcode desconhecido -> nao escreve em nada (seguro)
            end
        endcase
    end

endmodule
