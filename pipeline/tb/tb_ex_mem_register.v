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
// Arquivo: tb/tb_ex_mem_register.v
//=============================================================================

// Verifica o latch simples (sem stall/flush) do registrador EX/MEM.
`timescale 1ns/1ps

module tb_ex_mem_register;

    parameter WIDTH = 32;
    parameter REG_ADDR_WIDTH = 5;

    reg clk = 0, reset;
    reg [WIDTH-1:0] alu_result_in, write_data_in;
    reg [REG_ADDR_WIDTH-1:0] write_reg_in;
    reg reg_write_in, mem_to_reg_in, mem_read_in, mem_write_in;

    wire [WIDTH-1:0] alu_result_out, write_data_out;
    wire [REG_ADDR_WIDTH-1:0] write_reg_out;
    wire reg_write_out, mem_to_reg_out, mem_read_out, mem_write_out;

    integer erros = 0, testes = 0;

    ex_mem_register #(.WIDTH(WIDTH), .REG_ADDR_WIDTH(REG_ADDR_WIDTH)) dut (
        .clk(clk), .reset(reset),
        .alu_result_in(alu_result_in), .write_data_in(write_data_in), .write_reg_in(write_reg_in),
        .reg_write_in(reg_write_in), .mem_to_reg_in(mem_to_reg_in),
        .mem_read_in(mem_read_in), .mem_write_in(mem_write_in),
        .alu_result_out(alu_result_out), .write_data_out(write_data_out), .write_reg_out(write_reg_out),
        .reg_write_out(reg_write_out), .mem_to_reg_out(mem_to_reg_out),
        .mem_read_out(mem_read_out), .mem_write_out(mem_write_out)
    );

    always #5 clk = ~clk;

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave
        $dumpfile("sim/tb_ex_mem_register.vcd");
        $dumpvars(0, tb_ex_mem_register);

        $display("=== Testbench EX/MEM Register ===");
        reset = 1; alu_result_in = 0; write_data_in = 0; write_reg_in = 0;
        reg_write_in = 0; mem_to_reg_in = 0; mem_read_in = 0; mem_write_in = 0;
        @(posedge clk); #1;
        reset = 0;

        alu_result_in = 32'd42; write_data_in = 32'd99; write_reg_in = 5'd3;
        reg_write_in = 1; mem_write_in = 1;
        @(posedge clk); #1;

        testes = testes + 1;
        if (alu_result_out !== 32'd42 || write_data_out !== 32'd99 || write_reg_out !== 5'd3 ||
            reg_write_out !== 1'b1 || mem_write_out !== 1'b1) begin
            erros = erros + 1;
            $display("FALHOU: alu_result_out=%0d write_data_out=%0d write_reg_out=%0d reg_write_out=%b mem_write_out=%b",
                       alu_result_out, write_data_out, write_reg_out, reg_write_out, mem_write_out);
        end else begin
            $display("OK: alu_result_out=%0d write_data_out=%0d write_reg_out=%0d", alu_result_out, write_data_out, write_reg_out);
        end

        // Segundo vetor: flags no sentido oposto (lw: mem_to_reg/mem_read ligados,
        // reg_write ligado, mem_write desligado) - cada bit tem que passar sozinho
        alu_result_in = 32'd7; write_data_in = 32'd8; write_reg_in = 5'd31;
        reg_write_in = 0; mem_to_reg_in = 1; mem_read_in = 1; mem_write_in = 0;
        @(posedge clk); #1;
        testes = testes + 1;
        if (alu_result_out !== 32'd7 || write_data_out !== 32'd8 || write_reg_out !== 5'd31 ||
            reg_write_out !== 1'b0 || mem_to_reg_out !== 1'b1 || mem_read_out !== 1'b1 || mem_write_out !== 1'b0) begin
            erros = erros + 1;
            $display("FALHOU [vetor 2]: alu=%0d wd=%0d wr=%0d rw=%b m2r=%b mr=%b mw=%b",
                       alu_result_out, write_data_out, write_reg_out, reg_write_out, mem_to_reg_out, mem_read_out, mem_write_out);
        end else begin
            $display("OK     [vetor 2: flags opostos passam sozinhos]");
        end

        // Reset limpa tudo
        reset = 1;
        @(posedge clk); #1;
        reset = 0;
        testes = testes + 1;
        if (alu_result_out !== 0 || write_data_out !== 0 || write_reg_out !== 0 ||
            reg_write_out !== 0 || mem_to_reg_out !== 0 || mem_read_out !== 0 || mem_write_out !== 0) begin
            erros = erros + 1;
            $display("FALHOU [reset]: saidas nao zeradas");
        end else begin
            $display("OK     [reset zera todas as saidas]");
        end

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0) $display("TODOS OS TESTES PASSARAM"); else $display("%0d TESTE(S) FALHARAM", erros);
        $finish;
    end

endmodule
