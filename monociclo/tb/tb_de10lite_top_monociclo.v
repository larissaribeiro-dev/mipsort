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
// Arquivo: tb/tb_de10lite_top_monociclo.v
//=============================================================================

// Testa o wrapper da placa de ponta a ponta: roda o programa de ordenacao e
// confere que os 6 displays mostram o vetor ordenado AO MESMO TEMPO
// (HEX5 = v[0] ... HEX0 = v[5]). Tambem confere que:
//   - o reset (KEY[0]) reinicia o programa e o vetor volta a ficar ordenado;
//   - KEY[1] (nao usado) nao altera nada nos displays;
//   - com N_ITEMS = 4, so' 4 displays acendem e os 2 da direita ficam apagados.
// O resultado esperado dos displays e' calculado por instancias do proprio
// seven_seg_decoder, entao o teste nao depende de constantes de segmentos.
`timescale 1ns/1ps

module tb_de10lite_top_monociclo;

    reg        clk = 0;
    reg  [1:0] KEY;
    wire [6:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5;
    wire [6:0] B_HEX0, B_HEX1, B_HEX2, B_HEX3, B_HEX4, B_HEX5; // instancia com N_ITEMS=4

    integer erros = 0;
    integer testes = 0;

    de10lite_top_monociclo #(
        .INSTR_INIT_FILE("tb/sort_program.bin"), .N_ITEMS(6), .CPU_CLK_HZ(5_000_000)
    ) dut (
        .MAX10_CLK1_50(clk), .KEY(KEY),
        .HEX0(HEX0), .HEX1(HEX1), .HEX2(HEX2), .HEX3(HEX3), .HEX4(HEX4), .HEX5(HEX5)
    );

    de10lite_top_monociclo #(
        .INSTR_INIT_FILE("tb/sort_program.bin"), .N_ITEMS(4), .CPU_CLK_HZ(5_000_000)
    ) dut4 (
        .MAX10_CLK1_50(clk), .KEY(KEY),
        .HEX0(B_HEX0), .HEX1(B_HEX1), .HEX2(B_HEX2), .HEX3(B_HEX3), .HEX4(B_HEX4), .HEX5(B_HEX5)
    );

    // Clock de 50 MHz (periodo = 20 ns)
    always #10 clk = ~clk;

    // Vetor esperado apos a ordenacao
    reg [3:0] esperado [0:5];

    // Decodificadores de referencia (um por posicao do vetor)
    wire [6:0] ref_seg [0:5];
    genvar g;
    generate
        for (g = 0; g < 6; g = g + 1) begin : REF
            seven_seg_decoder R (.value(esperado[g]), .seg(ref_seg[g]));
        end
    endgenerate

    localparam [6:0] APAGADO = 7'h7F;

    task confere_6_displays;
        input [8*40-1:0] nome;
        begin
            #1;
            testes = testes + 1;
            if (HEX5 !== ref_seg[0] || HEX4 !== ref_seg[1] || HEX3 !== ref_seg[2] ||
                HEX2 !== ref_seg[3] || HEX1 !== ref_seg[4] || HEX0 !== ref_seg[5]) begin
                erros = erros + 1;
                $display("FALHOU [%0s]: HEX5..0 = %b %b %b %b %b %b", nome, HEX5, HEX4, HEX3, HEX2, HEX1, HEX0);
                $display("        esperado    = %b %b %b %b %b %b",
                         ref_seg[0], ref_seg[1], ref_seg[2], ref_seg[3], ref_seg[4], ref_seg[5]);
            end else begin
                $display("OK     [%0s]: HEX5..0 mostram %0d %0d %0d %0d %0d %0d", nome,
                         esperado[0], esperado[1], esperado[2], esperado[3], esperado[4], esperado[5]);
            end
        end
    endtask

    task confere_4_displays;
        begin
            #1;
            testes = testes + 1;
            if (B_HEX5 !== ref_seg[0] || B_HEX4 !== ref_seg[1] || B_HEX3 !== ref_seg[2] ||
                B_HEX2 !== ref_seg[3] || B_HEX1 !== APAGADO   || B_HEX0 !== APAGADO) begin
                erros = erros + 1;
                $display("FALHOU [N_ITEMS=4]: HEX5..0 = %b %b %b %b %b %b",
                         B_HEX5, B_HEX4, B_HEX3, B_HEX2, B_HEX1, B_HEX0);
            end else begin
                $display("OK     [N_ITEMS=4]: 4 displays acesos (v[0..3]) e HEX1/HEX0 apagados");
            end
        end
    endtask

    task aplica_reset;
        begin
            // reset precisa durar pelo menos 1 borda de clk_cpu
            // (CPU_CLK_HZ = 5 MHz -> 1 periodo da CPU = 10 ciclos de 50 MHz)
            KEY[0] = 0;
            repeat (25) @(posedge clk);
            KEY[0] = 1;
            // tempo de sobra para o programa de ordenacao terminar
            repeat (2500) @(posedge clk); // 160 ciclos da CPU x 10 + folga
        end
    endtask

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave
        $dumpfile("sim/tb_de10lite_top_monociclo.vcd");
        $dumpvars(0, tb_de10lite_top_monociclo);

        esperado[0] = 1; esperado[1] = 3; esperado[2] = 4;
        esperado[3] = 7; esperado[4] = 8; esperado[5] = 9;

        $display("=== Testbench DE10-Lite Top (monociclo) - 6 displays ===");

        KEY = 2'b11;  // botoes soltos (pull-up)
        aplica_reset;

        confere_6_displays("apos reset e sort: vetor nos 6 displays");
        confere_4_displays;

        // KEY[1] nao faz nada: segura e solta, os displays nao mudam
        KEY[1] = 0; repeat (200) @(posedge clk); KEY[1] = 1; repeat (200) @(posedge clk);
        confere_6_displays("KEY[1] nao altera os displays");

        // Reset no meio da execucao: reinicia o programa e volta ao mesmo resultado
        aplica_reset;
        confere_6_displays("reset reinicia e o vetor volta ordenado");

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule
