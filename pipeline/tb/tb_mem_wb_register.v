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
// Arquivo: tb/tb_mem_wb_register.v
//=============================================================================

// Verifica o latch simples (sem stall/flush) do registrador MEM/WB.
`timescale 1ns/1ps

module tb_mem_wb_register;

    parameter WIDTH = 32;
    parameter REG_ADDR_WIDTH = 5;

    reg clk = 0, reset;
    reg [WIDTH-1:0] read_data_in, alu_result_in;
    reg [REG_ADDR_WIDTH-1:0] write_reg_in;
    reg reg_write_in, mem_to_reg_in;

    wire [WIDTH-1:0] read_data_out, alu_result_out;
    wire [REG_ADDR_WIDTH-1:0] write_reg_out;
    wire reg_write_out, mem_to_reg_out;

    integer erros = 0, testes = 0;

    mem_wb_register #(.WIDTH(WIDTH), .REG_ADDR_WIDTH(REG_ADDR_WIDTH)) dut (
        .clk(clk), .reset(reset),
        .read_data_in(read_data_in), .alu_result_in(alu_result_in), .write_reg_in(write_reg_in),
        .reg_write_in(reg_write_in), .mem_to_reg_in(mem_to_reg_in),
        .read_data_out(read_data_out), .alu_result_out(alu_result_out), .write_reg_out(write_reg_out),
        .reg_write_out(reg_write_out), .mem_to_reg_out(mem_to_reg_out)
    );

    always #5 clk = ~clk;

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave
        $dumpfile("sim/tb_mem_wb_register.vcd");
        $dumpvars(0, tb_mem_wb_register);

        $display("=== Testbench MEM/WB Register ===");
        reset = 1; read_data_in = 0; alu_result_in = 0; write_reg_in = 0;
        reg_write_in = 0; mem_to_reg_in = 0;
        @(posedge clk); #1;
        reset = 0;

        read_data_in = 32'd77; alu_result_in = 32'd55; write_reg_in = 5'd9;
        reg_write_in = 1; mem_to_reg_in = 1;
        @(posedge clk); #1;

        testes = testes + 1;
        if (read_data_out !== 32'd77 || alu_result_out !== 32'd55 || write_reg_out !== 5'd9 ||
            reg_write_out !== 1'b1 || mem_to_reg_out !== 1'b1) begin
            erros = erros + 1;
            $display("FALHOU: read_data_out=%0d alu_result_out=%0d write_reg_out=%0d", read_data_out, alu_result_out, write_reg_out);
        end else begin
            $display("OK: read_data_out=%0d alu_result_out=%0d write_reg_out=%0d", read_data_out, alu_result_out, write_reg_out);
        end

        // Segundo vetor: flags opostos (instrucao R-type: reg_write=1, mem_to_reg=0)
        read_data_in = 32'd11; alu_result_in = 32'd22; write_reg_in = 5'd31;
        reg_write_in = 1; mem_to_reg_in = 0;
        @(posedge clk); #1;
        testes = testes + 1;
        if (read_data_out !== 32'd11 || alu_result_out !== 32'd22 || write_reg_out !== 5'd31 ||
            reg_write_out !== 1'b1 || mem_to_reg_out !== 1'b0) begin
            erros = erros + 1;
            $display("FALHOU [vetor 2]: rd=%0d alu=%0d wr=%0d rw=%b m2r=%b", read_data_out, alu_result_out, write_reg_out, reg_write_out, mem_to_reg_out);
        end else begin
            $display("OK     [vetor 2: flags opostos passam sozinhos]");
        end

        // Sem reg_write na entrada, a saida tambem fica 0 (ex.: sw)
        reg_write_in = 0;
        @(posedge clk); #1;
        testes = testes + 1;
        if (reg_write_out !== 1'b0) begin
            erros = erros + 1;
            $display("FALHOU [reg_write 0 propaga]: reg_write_out=%b", reg_write_out);
        end else begin
            $display("OK     [reg_write=0 propaga (sw nao escreve registrador)]");
        end

        // Reset limpa tudo
        reset = 1;
        @(posedge clk); #1;
        reset = 0;
        testes = testes + 1;
        if (read_data_out !== 0 || alu_result_out !== 0 || write_reg_out !== 0 ||
            reg_write_out !== 0 || mem_to_reg_out !== 0) begin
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
