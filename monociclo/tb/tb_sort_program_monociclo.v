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
// Arquivo: tb/tb_sort_program_monociclo.v
//=============================================================================

// Roda o programa real de ordenacao (tb/sort_program.bin, montado a partir
// de asm/sort.asm) no processador MONOCICLO, e verifica se o vetor
// v = {8, 3, 7, 1, 9, 4} fica ordenado como {1, 3, 4, 7, 8, 9}. Serve para
// comprovar que o datapath monociclo com jumps executa corretamente o
// programa de teste pedido no enunciado.
// =============================================================================
`timescale 1ns/1ps

module tb_sort_program_monociclo;

    // Largura do datapath (o script de testes tambem roda com 16 e 64)
    parameter WIDTH = 32;

    reg clk = 0;
    reg reset;

    integer erros = 0;
    integer testes = 0;
    integer i;

    mips_monociclo_top #(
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
    // ficam nas 6 primeiras palavras da memoria de dados, so' para poder
    // observar o vetor no GTKWave (prints/05_sort_vetor_ordenado.gtkw).
    wire [WIDTH-1:0] v0 = dut.DMEM.mem[0];
    wire [WIDTH-1:0] v1 = dut.DMEM.mem[1];
    wire [WIDTH-1:0] v2 = dut.DMEM.mem[2];
    wire [WIDTH-1:0] v3 = dut.DMEM.mem[3];
    wire [WIDTH-1:0] v4 = dut.DMEM.mem[4];
    wire [WIDTH-1:0] v5 = dut.DMEM.mem[5];

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave.
        // So' para WIDTH = 32 (ver comentario em tb_mips_monociclo_top.v).
        if (WIDTH == 32) begin
            $dumpfile("sim/tb_sort_program_monociclo.vcd");
            $dumpvars(0, tb_sort_program_monociclo);
        end

        esperado[0] = 1; esperado[1] = 3; esperado[2] = 4;
        esperado[3] = 7; esperado[4] = 8; esperado[5] = 9;
    end

    initial begin
        $display("=== Teste do Programa de Ordenacao (insertion sort) - Monociclo ===");
        reset = 1;
        repeat (2) @(posedge clk);
        reset = 0;

        $display("Vetor antes de rodar (memoria inicia zerada, programa ainda nao escreveu): ");
        for (i = 0; i < 6; i = i + 1)
            $display("  v[%0d] = %0d", i, dut.DMEM.mem[i]);

        // Monociclo: 1 instrucao por ciclo, sem stalls. O laco de insertion
        // sort executa bem mais de 33 instrucoes DINAMICAS (o laco interno
        // repete varias vezes) - 500 ciclos da' folga de sobra.
        repeat (500) @(posedge clk);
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

        // O programa termina no laco "done: j done" (palavra 32 => PC = 128)
        testes = testes + 1;
        if (dut.pc !== 128) begin
            erros = erros + 1;
            $display("FALHOU  PC final = %0d (esperado=128, laco 'done')", dut.pc);
        end else begin
            $display("OK      PC final = %0d (preso no laco 'done', como esperado)", dut.pc);
        end

        $display("");
        $display("Estado final: i=$s0=%0d  j=$s1=%0d  n=$a1=%0d", dut.RF.regs[16], dut.RF.regs[17], dut.RF.regs[5]);

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM - VETOR ORDENADO CORRETAMENTE");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule
