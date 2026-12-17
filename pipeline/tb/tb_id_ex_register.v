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
// Arquivo: tb/tb_id_ex_register.v
//=============================================================================

// Testa latch normal dos sinais de controle e insercao de bolha (flush)
// para hazard de load-use.
`timescale 1ns/1ps

module tb_id_ex_register;

    parameter WIDTH = 32;
    parameter REG_ADDR_WIDTH = 5;

    reg  clk = 0, reset, flush;
    reg  [WIDTH-1:0] pc_plus4_in, read_data1_in, read_data2_in, sign_ext_imm_in;
    reg  [4:0] shamt_in;
    reg  [5:0] funct_in;
    reg  [REG_ADDR_WIDTH-1:0] rs_in, rt_in, rd_in;
    reg  reg_dst_in, alu_src_in, mem_to_reg_in, reg_write_in, mem_read_in, mem_write_in;
    reg  [1:0] alu_op_in;

    wire [WIDTH-1:0] pc_plus4_out, read_data1_out, read_data2_out, sign_ext_imm_out;
    wire [4:0] shamt_out;
    wire [5:0] funct_out;
    wire [REG_ADDR_WIDTH-1:0] rs_out, rt_out, rd_out;
    wire reg_dst_out, alu_src_out, mem_to_reg_out, reg_write_out, mem_read_out, mem_write_out;
    wire [1:0] alu_op_out;

    integer erros = 0;
    integer testes = 0;

    id_ex_register #(.WIDTH(WIDTH), .REG_ADDR_WIDTH(REG_ADDR_WIDTH)) dut (
        .clk(clk), .reset(reset), .flush(flush),
        .pc_plus4_in(pc_plus4_in), .read_data1_in(read_data1_in), .read_data2_in(read_data2_in),
        .sign_ext_imm_in(sign_ext_imm_in), .shamt_in(shamt_in), .funct_in(funct_in),
        .rs_in(rs_in), .rt_in(rt_in), .rd_in(rd_in),
        .reg_dst_in(reg_dst_in), .alu_src_in(alu_src_in), .mem_to_reg_in(mem_to_reg_in),
        .reg_write_in(reg_write_in), .mem_read_in(mem_read_in), .mem_write_in(mem_write_in),
        .alu_op_in(alu_op_in),
        .pc_plus4_out(pc_plus4_out), .read_data1_out(read_data1_out), .read_data2_out(read_data2_out),
        .sign_ext_imm_out(sign_ext_imm_out), .shamt_out(shamt_out), .funct_out(funct_out),
        .rs_out(rs_out), .rt_out(rt_out), .rd_out(rd_out),
        .reg_dst_out(reg_dst_out), .alu_src_out(alu_src_out), .mem_to_reg_out(mem_to_reg_out),
        .reg_write_out(reg_write_out), .mem_read_out(mem_read_out), .mem_write_out(mem_write_out),
        .alu_op_out(alu_op_out)
    );

    always #5 clk = ~clk;

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave
        $dumpfile("sim/tb_id_ex_register.vcd");
        $dumpvars(0, tb_id_ex_register);

        $display("=== Testbench ID/EX Register ===");
        reset = 1; flush = 0;
        pc_plus4_in = 0; read_data1_in = 0; read_data2_in = 0; sign_ext_imm_in = 0;
        shamt_in = 0; funct_in = 0; rs_in = 0; rt_in = 0; rd_in = 0;
        reg_dst_in = 0; alu_src_in = 0; mem_to_reg_in = 0; reg_write_in = 0;
        mem_read_in = 0; mem_write_in = 0; alu_op_in = 0;
        @(posedge clk); #1;
        reset = 0;

        // Latch normal com sinais de controle "ligados" (ex: uma instrucao R-type)
        read_data1_in = 32'd10; read_data2_in = 32'd20; rd_in = 5'd7;
        reg_dst_in = 1; reg_write_in = 1; alu_op_in = 2'b10;
        @(posedge clk); #1;
        testes = testes + 1;
        if (read_data1_out !== 32'd10 || reg_write_out !== 1'b1 || rd_out !== 5'd7) begin
            erros = erros + 1;
            $display("FALHOU [latch normal]: read_data1_out=%0d reg_write_out=%b rd_out=%0d",
                       read_data1_out, reg_write_out, rd_out);
        end else begin
            $display("OK     [latch normal]: read_data1_out=%0d reg_write_out=%b rd_out=%0d",
                       read_data1_out, reg_write_out, rd_out);
        end

        // Vetor com TODOS os campos e sinais de controle ligados (ex.: um sw
        // parado por load-use); a bolha abaixo tem que zerar todos, inclusive
        // mem_write e mem_read (senao a bolha escreveria na memoria)
        pc_plus4_in = 32'd100; read_data1_in = 32'd10; read_data2_in = 32'd20;
        sign_ext_imm_in = 32'd4; shamt_in = 5'd31; funct_in = 6'b100010;
        rs_in = 5'd1; rt_in = 5'd2; rd_in = 5'd3;
        reg_dst_in = 1; alu_src_in = 1; mem_to_reg_in = 1; reg_write_in = 1;
        mem_read_in = 1; mem_write_in = 1; alu_op_in = 2'b11;
        @(posedge clk); #1;
        testes = testes + 1;
        if (pc_plus4_out !== 32'd100 || read_data1_out !== 32'd10 || read_data2_out !== 32'd20 ||
            sign_ext_imm_out !== 32'd4 || shamt_out !== 5'd31 || funct_out !== 6'b100010 ||
            rs_out !== 5'd1 || rt_out !== 5'd2 || rd_out !== 5'd3 ||
            reg_dst_out !== 1 || alu_src_out !== 1 || mem_to_reg_out !== 1 || reg_write_out !== 1 ||
            mem_read_out !== 1 || mem_write_out !== 1 || alu_op_out !== 2'b11) begin
            erros = erros + 1;
            $display("FALHOU [latch de todos os campos]");
        end else begin
            $display("OK     [latch de todos os campos e sinais de controle]");
        end

        // Flush (bolha): TODOS os sinais de controle devem virar 0,
        // mesmo que a entrada continue pedindo tudo ligado
        flush = 1;
        @(posedge clk); #1;
        flush = 0;
        testes = testes + 1;
        if (reg_write_out !== 1'b0 || mem_write_out !== 1'b0 || mem_read_out !== 1'b0 ||
            reg_dst_out !== 1'b0 || mem_to_reg_out !== 1'b0 || alu_src_out !== 1'b0 || alu_op_out !== 2'b00) begin
            erros = erros + 1;
            $display("FALHOU [flush/bolha]: reg_write=%b mem_write=%b mem_read=%b reg_dst=%b mem_to_reg=%b alu_src=%b alu_op=%b",
                       reg_write_out, mem_write_out, mem_read_out, reg_dst_out, mem_to_reg_out, alu_src_out, alu_op_out);
        end else begin
            $display("OK     [flush/bolha]: todos os sinais de controle zerados");
        end

        // A bolha tambem zera os dados e campos de registrador (endereco 0, dado 0)
        testes = testes + 1;
        if (read_data1_out !== 0 || read_data2_out !== 0 || sign_ext_imm_out !== 0 ||
            rs_out !== 0 || rt_out !== 0 || rd_out !== 0 || shamt_out !== 0 || funct_out !== 0) begin
            erros = erros + 1;
            $display("FALHOU [bolha zera dados/campos]");
        end else begin
            $display("OK     [bolha zera dados e campos de registrador]");
        end

        // Depois do flush volta a carregar normalmente
        read_data1_in = 32'd33;
        @(posedge clk); #1;
        testes = testes + 1;
        if (read_data1_out !== 32'd33 || mem_write_out !== 1'b1) begin
            erros = erros + 1;
            $display("FALHOU [latch apos flush]: rd1=%0d mem_write=%b", read_data1_out, mem_write_out);
        end else begin
            $display("OK     [latch normal apos flush]");
        end

        // Reset tambem zera tudo
        reset = 1;
        @(posedge clk); #1;
        reset = 0;
        testes = testes + 1;
        if (read_data1_out !== 0 || reg_write_out !== 0 || mem_write_out !== 0 || rt_out !== 0) begin
            erros = erros + 1;
            $display("FALHOU [reset]");
        end else begin
            $display("OK     [reset zera as saidas]");
        end

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule
