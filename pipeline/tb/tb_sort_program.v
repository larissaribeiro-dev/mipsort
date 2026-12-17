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
// Arquivo: tb/tb_sort_program.v
//=============================================================================

// Roda o programa real de ordenacao (tb/sort_program.bin, montado a partir
// de asm/sort.asm) no processador completo, e verifica se o vetor
// v = {8, 3, 7, 1, 9, 4} fica ordenado como {1, 3, 4, 7, 8, 9}.
//
// Esse e' o teste que comprova, na pratica, que o processador com
// pipeline e tratamento de hazards executa corretamente o programa de
// teste pedido no enunciado do trabalho.
`timescale 1ns/1ps

module tb_sort_program;

    // Largura do datapath (o script de testes tambem roda com 16 e 64)
    parameter WIDTH = 32;

    reg clk = 0;
    reg reset;

    integer erros = 0;
    integer testes = 0;
    integer i;

    mips_pipeline_top #(
        .WIDTH(WIDTH), .REG_ADDR_WIDTH(5),
        .INSTR_MEM_WORDS(64), .DATA_MEM_WORDS(64),
        .INSTR_INIT_FILE("tb/sort_program.bin"), .DATA_INIT_FILE("")
    ) dut (
        .clk(clk), .reset(reset),
        .debug_addr({WIDTH{1'b0}}), .debug_data()
    );

    always #5 clk = ~clk;

    // Vetor esperado apos a ordenacao (v = {8,3,7,1,9,4} ordenado crescente)
    reg [31:0] esperado [0:5];

    // O Icarus nao grava arrays no .vcd. Estes fios espelham v[0..5], que
    // ficam nas 6 primeiras palavras da memoria de dados, e os registradores
    // i ($s0), j ($s1) e n ($a1), so' para poder observa-los no GTKWave
    // (prints/06_sort_vetor_ordenado.gtkw e demais).
    wire [WIDTH-1:0] v0 = dut.DMEM.mem[0];
    wire [WIDTH-1:0] v1 = dut.DMEM.mem[1];
    wire [WIDTH-1:0] v2 = dut.DMEM.mem[2];
    wire [WIDTH-1:0] v3 = dut.DMEM.mem[3];
    wire [WIDTH-1:0] v4 = dut.DMEM.mem[4];
    wire [WIDTH-1:0] v5 = dut.DMEM.mem[5];
    wire [WIDTH-1:0] reg_i = dut.RF.regs[16];
    wire [WIDTH-1:0] reg_j = dut.RF.regs[17];
    wire [WIDTH-1:0] reg_n = dut.RF.regs[5];

    // Medida de desempenho: ciclos desde a liberacao do reset ate o laco final
    // "done: j done" (palavra 32 => PC = 128) chegar de verdade ao estagio ID.
    // (Testar so' "pc == 128" contaria errado: a instrucao logo apos o
    // "j for1tst" tambem e' a 128, mas e' uma busca errada, descartada pelo flush.)
    integer ciclos = 0;
    integer ciclo_done = -1;
    always @(posedge clk) begin
        if (!reset) begin
            ciclos <= ciclos + 1;
            if (ciclo_done < 0 && dut.if_id_pc_plus4 == 132 && dut.if_id_instruction[31:26] == 6'h02)
                ciclo_done <= ciclos;
        end
    end

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave.
        // So' para WIDTH = 32: as execucoes com WIDTH=16/64 sobrescreveriam o
        // mesmo arquivo e os sinais de 32 bits sumiriam do GTKWave.
        if (WIDTH == 32) begin
            $dumpfile("sim/tb_sort_program.vcd");
            $dumpvars(0, tb_sort_program);
        end

        esperado[0] = 1; esperado[1] = 3; esperado[2] = 4;
        esperado[3] = 7; esperado[4] = 8; esperado[5] = 9;
    end

    initial begin
        $display("=== Teste do Programa de Ordenacao (insertion sort) - Pipeline ===");
        reset = 1;
        repeat (2) @(posedge clk);
        reset = 0;

        $display("Vetor antes de rodar (memoria inicia zerada, programa ainda nao escreveu): ");
        for (i = 0; i < 6; i = i + 1) begin
            testes = testes + 1;
            if (dut.DMEM.mem[i] !== 0) begin
                erros = erros + 1;
                $display("FALHOU  v[%0d] = %0d (esperado=0 antes de rodar)", i, dut.DMEM.mem[i]);
            end else begin
                $display("OK      v[%0d] = %0d", i, dut.DMEM.mem[i]);
            end
        end

        // Ciclos suficientes para as instrucoes + stalls + flushes + laco completo
        repeat (400) @(posedge clk);
        #1;

        $display("");
        $display("Vetor depois de rodar sort():");
        for (i = 0; i < 6; i = i + 1) begin
            testes = testes + 1;
            if (dut.DMEM.mem[i] !== esperado[i]) begin
                erros = erros + 1;
                $display("FALHOU  v[%0d] = %0d (esperado=%0d)", i, dut.DMEM.mem[i], esperado[i]);
            end else begin
                $display("OK      v[%0d] = %0d", i, dut.DMEM.mem[i]);
            end
        end

        // Estado final dos registradores: i = n = 6 (o laco externo terminou)
        testes = testes + 1;
        if (dut.RF.regs[16] !== 6 || dut.RF.regs[5] !== 6) begin
            erros = erros + 1;
            $display("FALHOU  estado final: i=$s0=%0d n=$a1=%0d (esperado 6 e 6)", dut.RF.regs[16], dut.RF.regs[5]);
        end else begin
            $display("OK      estado final: i=$s0=%0d n=$a1=%0d", dut.RF.regs[16], dut.RF.regs[5]);
        end

        // O programa termina no laco "done: j done" (palavra 32 => PC = 128).
        // No pipeline o PC alterna entre 128 (busca do j) e 132 (busca da
        // instrucao seguinte, descartada pelo flush do jump).
        testes = testes + 1;
        if (dut.pc !== 128 && dut.pc !== 132) begin
            erros = erros + 1;
            $display("FALHOU  PC final = %0d (esperado 128 ou 132, laco 'done')", dut.pc);
        end else begin
            $display("OK      PC final = %0d (preso no laco 'done', como esperado)", dut.pc);
        end

        $display("");
        $display("Estado final: i=$s0=%0d  j=$s1=%0d  n=$a1=%0d", dut.RF.regs[16], dut.RF.regs[17], dut.RF.regs[5]);
        $display("Desempenho: laco 'done' chegou ao estagio ID no ciclo %0d apos o reset", ciclo_done);

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM - VETOR ORDENADO CORRETAMENTE");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule
