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
// Arquivo: tb/tb_hazard_detection_unit.v
//=============================================================================

// Testa load-use hazard, hazard de branch dependendo de EX/MEM em
// andamento, e flush por branch/jump tomado.
`timescale 1ns/1ps

module tb_hazard_detection_unit;

    parameter REG_ADDR_WIDTH = 5;

    reg  id_ex_mem_read, id_ex_reg_write, ex_mem_reg_write, id_is_branch, branch_or_jump_taken;
    reg  [REG_ADDR_WIDTH-1:0] id_ex_write_reg, ex_mem_write_reg, if_id_rs, if_id_rt;
    wire pc_write, if_id_stall, id_ex_flush, if_id_flush;

    integer erros = 0, testes = 0;

    hazard_detection_unit #(.REG_ADDR_WIDTH(REG_ADDR_WIDTH)) dut (
        .id_ex_mem_read(id_ex_mem_read), .id_ex_reg_write(id_ex_reg_write), .id_ex_write_reg(id_ex_write_reg),
        .ex_mem_reg_write(ex_mem_reg_write), .ex_mem_write_reg(ex_mem_write_reg),
        .if_id_rs(if_id_rs), .if_id_rt(if_id_rt), .id_is_branch(id_is_branch),
        .branch_or_jump_taken(branch_or_jump_taken),
        .pc_write(pc_write), .if_id_stall(if_id_stall),
        .id_ex_flush(id_ex_flush), .if_id_flush(if_id_flush)
    );

    task check;
        input pc_write_e, if_id_stall_e, id_ex_flush_e, if_id_flush_e;
        input [8*40-1:0] nome;
        begin
            #1;
            testes = testes + 1;
            if (pc_write !== pc_write_e || if_id_stall !== if_id_stall_e ||
                id_ex_flush !== id_ex_flush_e || if_id_flush !== if_id_flush_e) begin
                erros = erros + 1;
                $display("FALHOU [%0s]: pc_write=%b if_id_stall=%b id_ex_flush=%b if_id_flush=%b",
                           nome, pc_write, if_id_stall, id_ex_flush, if_id_flush);
            end else begin
                $display("OK     [%0s]: pc_write=%b if_id_stall=%b id_ex_flush=%b if_id_flush=%b",
                           nome, pc_write, if_id_stall, id_ex_flush, if_id_flush);
            end
        end
    endtask

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave
        $dumpfile("sim/tb_hazard_detection_unit.vcd");
        $dumpvars(0, tb_hazard_detection_unit);

        $display("=== Testbench Hazard Detection Unit ===");

        // Nenhum hazard
        id_ex_mem_read=0; id_ex_reg_write=0; id_ex_write_reg=5;
        ex_mem_reg_write=0; ex_mem_write_reg=0;
        if_id_rs=1; if_id_rt=2; id_is_branch=0; branch_or_jump_taken=0;
        check(1,0,0,0, "sem hazard");

        // Load-use hazard classico (instrucao normal apos LW)
        id_ex_mem_read=1; id_ex_reg_write=1; id_ex_write_reg=5;
        ex_mem_reg_write=0; ex_mem_write_reg=0;
        if_id_rs=5; if_id_rt=2; id_is_branch=0; branch_or_jump_taken=0;
        check(0,1,1,0, "load-use classico");

        // LW mas sem dependencia -> sem stall
        id_ex_mem_read=1; id_ex_reg_write=1; id_ex_write_reg=5;
        ex_mem_reg_write=0; ex_mem_write_reg=0;
        if_id_rs=1; if_id_rt=2; id_is_branch=0; branch_or_jump_taken=0;
        check(1,0,0,0, "LW sem dependencia");

        // Branch dependendo de instrucao (nao-load) ainda em ID/EX -> stall
        id_ex_mem_read=0; id_ex_reg_write=1; id_ex_write_reg=6;
        ex_mem_reg_write=0; ex_mem_write_reg=0;
        if_id_rs=6; if_id_rt=2; id_is_branch=1; branch_or_jump_taken=0;
        check(0,1,1,0, "branch depende de ID/EX");

        // Branch dependendo de instrucao ainda em EX/MEM -> stall
        id_ex_mem_read=0; id_ex_reg_write=0; id_ex_write_reg=0;
        ex_mem_reg_write=1; ex_mem_write_reg=7;
        if_id_rs=1; if_id_rt=7; id_is_branch=1; branch_or_jump_taken=0;
        check(0,1,1,0, "branch depende de EX/MEM");

        // Instrucao normal (nao-branch) dependendo de ID/EX nao-load -> SEM stall
        // (esse caso e' resolvido pela forwarding_unit no EX, nao precisa parar)
        id_ex_mem_read=0; id_ex_reg_write=1; id_ex_write_reg=6;
        ex_mem_reg_write=0; ex_mem_write_reg=0;
        if_id_rs=6; if_id_rt=2; id_is_branch=0; branch_or_jump_taken=0;
        check(1,0,0,0, "instrucao normal usa forwarding, nao stall");

        // Branch/jump tomado -> flush do IF/ID
        id_ex_mem_read=0; id_ex_reg_write=0; id_ex_write_reg=0;
        ex_mem_reg_write=0; ex_mem_write_reg=0;
        if_id_rs=1; if_id_rt=2; id_is_branch=1; branch_or_jump_taken=1;
        check(1,0,0,1, "branch/jump tomado");

        // Load-use so' no rt (rs sem relacao): tambem precisa parar
        id_ex_mem_read=1; id_ex_reg_write=1; id_ex_write_reg=5;
        ex_mem_reg_write=0; ex_mem_write_reg=0;
        if_id_rs=1; if_id_rt=5; id_is_branch=0; branch_or_jump_taken=0;
        check(0,1,1,0, "load-use so no rt");

        // Destino $0 em ID/EX (ex.: NOP, lw $0) nunca gera stall, nem em branch
        id_ex_mem_read=1; id_ex_reg_write=1; id_ex_write_reg=0;
        ex_mem_reg_write=0; ex_mem_write_reg=0;
        if_id_rs=0; if_id_rt=2; id_is_branch=0; branch_or_jump_taken=0;
        check(1,0,0,0, "lw com destino $0 nao para");
        id_ex_mem_read=0; id_ex_reg_write=1; id_ex_write_reg=0;
        if_id_rs=0; if_id_rt=2; id_is_branch=1; branch_or_jump_taken=0;
        check(1,0,0,0, "branch com $0 vs NOP em ID/EX nao para");

        // Destino $0 em EX/MEM nunca gera stall
        id_ex_mem_read=0; id_ex_reg_write=0; id_ex_write_reg=0;
        ex_mem_reg_write=1; ex_mem_write_reg=0;
        if_id_rs=0; if_id_rt=2; id_is_branch=1; branch_or_jump_taken=0;
        check(1,0,0,0, "branch com $0 vs NOP em EX/MEM nao para");

        // Instrucao em ID/EX que NAO escreve registrador (ex.: sw, cujo rt
        // coincide com o do branch) nao gera dependencia
        id_ex_mem_read=0; id_ex_reg_write=0; id_ex_write_reg=6;
        ex_mem_reg_write=0; ex_mem_write_reg=0;
        if_id_rs=6; if_id_rt=2; id_is_branch=1; branch_or_jump_taken=0;
        check(1,0,0,0, "ID/EX sem reg_write nao para branch");

        // Idem para EX/MEM
        id_ex_mem_read=0; id_ex_reg_write=0; id_ex_write_reg=0;
        ex_mem_reg_write=0; ex_mem_write_reg=7;
        if_id_rs=1; if_id_rt=7; id_is_branch=1; branch_or_jump_taken=0;
        check(1,0,0,0, "EX/MEM sem reg_write nao para branch");

        // Branch que depende so' do rs (rt sem relacao) em ID/EX -> stall
        id_ex_mem_read=0; id_ex_reg_write=1; id_ex_write_reg=6;
        ex_mem_reg_write=0; ex_mem_write_reg=0;
        if_id_rs=6; if_id_rt=2; id_is_branch=1; branch_or_jump_taken=0;
        check(0,1,1,0, "branch depende so do rs (ID/EX)");

        // Instrucao normal (nao-branch) dependendo de EX/MEM -> SEM stall
        id_ex_mem_read=0; id_ex_reg_write=0; id_ex_write_reg=0;
        ex_mem_reg_write=1; ex_mem_write_reg=7;
        if_id_rs=7; if_id_rt=2; id_is_branch=0; branch_or_jump_taken=0;
        check(1,0,0,0, "instrucao normal vs EX/MEM: forwarding");

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0) $display("TODOS OS TESTES PASSARAM"); else $display("%0d TESTE(S) FALHARAM", erros);
        $finish;
    end

endmodule
