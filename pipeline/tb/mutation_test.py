#!/usr/bin/env python3
# MIPSort - teste de mutacao (UFAM - Arquitetura de Sistemas Digitais e Laboratorio)
# Autores: Larissa Rafaela Ribeiro de Souza, Samy Mallmann, Paulo Filho
# Assistencia de desenvolvimento, revisao e correcoes: Claude (Anthropic)
#
# Injeta bugs de proposito (mutantes) numa COPIA do rtl/ e roda todos os
# testbenches em tb/. Um mutante e' "MORTO" se algum testbench falha (bom);
# "SOBREVIVEU" indica lacuna de teste ou mutante equivalente.
# Uso (da raiz do projeto):  python tb/mutation_test.py .   [filtro-regex]
# Requer iverilog/vvp no PATH. O RTL original nao e' alterado.
import sys, os, re, shutil, subprocess, tempfile, concurrent.futures as cf
proj = os.path.abspath(sys.argv[1]); filt = sys.argv[2] if len(sys.argv)>2 else ""
# (id, arquivo, regex, substituicao, descricao)
M = [
 ("B1","hazard_detection_unit.v", r"assign branch_ex_hazard  = id_is_branch && id_ex_reg_write  && depends_on_id_ex;", "assign branch_ex_hazard = id_is_branch && id_ex_reg_write && (id_ex_write_reg != 0) && (id_ex_write_reg == if_id_rs);", "branch ignora rt produzido por ID/EX"),
 ("B2","hazard_detection_unit.v", r"assign branch_mem_hazard = id_is_branch && ex_mem_reg_write && depends_on_ex_mem;", "assign branch_mem_hazard = id_is_branch && ex_mem_reg_write && (ex_mem_write_reg != 0) && (ex_mem_write_reg == if_id_rs);", "branch ignora rt produzido por EX/MEM"),
 ("B3","mips_pipeline_top.v", r"wire ex_equal = \(alu_in_a_fwd == alu_in_b_fwd\);", "wire ex_equal = (alu_in_a_fwd[WIDTH-2:0] == alu_in_b_fwd[WIDTH-2:0]);", "comparador ignora o bit mais significativo"),
 ("B4","mips_pipeline_top.v", r"wire ex_equal = \(alu_in_a_fwd == alu_in_b_fwd\);", "wire ex_equal = (alu_in_a_fwd[15:0] == alu_in_b_fwd[15:0]);", "comparador ignora bits altos (>15)"),
 ("F1","forwarding_unit.v", r"(if \(ex_mem_reg_write && \(ex_mem_rd != \{REG_ADDR_WIDTH\{1'b0\}\}\) && \(ex_mem_rd == id_ex_rs\)\))", r"if (1'b0 && ex_mem_reg_write)", "forward_a: sem EX/MEM"),
 ("F2","forwarding_unit.v", r"else if \(mem_wb_reg_write && \(mem_wb_rd != \{REG_ADDR_WIDTH\{1'b0\}\}\) && \(mem_wb_rd == id_ex_rs\)\)", "else if (1'b0)", "forward_a: sem MEM/WB"),
 ("F3","forwarding_unit.v", r"if \(ex_mem_reg_write && \(ex_mem_rd != \{REG_ADDR_WIDTH\{1'b0\}\}\) && \(ex_mem_rd == id_ex_rt\)\)", "if (1'b0)", "forward_b: sem EX/MEM"),
 ("F4","forwarding_unit.v", r"else if \(mem_wb_reg_write && \(mem_wb_rd != \{REG_ADDR_WIDTH\{1'b0\}\}\) && \(mem_wb_rd == id_ex_rt\)\)", "else if (1'b0)", "forward_b: sem MEM/WB"),
 ("F5","forwarding_unit.v", r"forward_a = 2'b10; // EX hazard tem prioridade \(dado mais recente\)", "forward_a = 2'b01;", "forward_a: EX/MEM codifica 01 (troca)"),
 ("F6","forwarding_unit.v", r"if \(ex_mem_reg_write && \(ex_mem_rd != \{REG_ADDR_WIDTH\{1'b0\}\}\) && \(ex_mem_rd == id_ex_rs\)\)", "if (ex_mem_reg_write && (ex_mem_rd == id_ex_rs))", "forward_a: sem checar $0 (EX/MEM)"),
 ("F7","forwarding_unit.v", r"else if \(mem_wb_reg_write && \(mem_wb_rd != \{REG_ADDR_WIDTH\{1'b0\}\}\) && \(mem_wb_rd == id_ex_rt\)\)", "else if (mem_wb_reg_write && (mem_wb_rd == id_ex_rt))", "forward_b: sem checar $0 (MEM/WB)"),
 ("F8","forwarding_unit.v", r"if \(ex_mem_reg_write && \(ex_mem_rd != \{REG_ADDR_WIDTH\{1'b0\}\}\) && \(ex_mem_rd == id_ex_rt\)\)", "if ((ex_mem_rd != {REG_ADDR_WIDTH{1'b0}}) && (ex_mem_rd == id_ex_rt))", "forward_b: sem checar reg_write (EX/MEM)"),
 ("F9","forwarding_unit.v", r"else if \(mem_wb_reg_write && \(mem_wb_rd != \{REG_ADDR_WIDTH\{1'b0\}\}\) && \(mem_wb_rd == id_ex_rs\)\)", "else if ((mem_wb_rd != {REG_ADDR_WIDTH{1'b0}}) && (mem_wb_rd == id_ex_rs))", "forward_a: sem checar reg_write (MEM/WB)"),
 ("T1","mips_pipeline_top.v", r"\(forward_a == 2'b10\) \? exmem_alu_result :", "(forward_a == 2'b10) ? memwb_write_back_data :", "mux A: EX/MEM usa dado do MEM/WB"),
 ("T2","mips_pipeline_top.v", r"\(forward_b == 2'b01\) \? memwb_write_back_data :", "(forward_b == 2'b01) ? memwb_alu_result :", "mux B: MEM/WB ignora dado do load"),
 ("T3","mips_pipeline_top.v", r"\.write_data_in\(alu_in_b_fwd\)", ".write_data_in(idex_read_data2)", "sw sem forwarding do dado"),
 ("T4","mips_pipeline_top.v", r"idex_reg_dst \? idex_rd : idex_rt", "idex_rt", "destino ignora reg_dst (rd)"),
 ("T5","mips_pipeline_top.v", r"wire jump_taken_qualified = id_jump & pc_write;", "wire jump_taken_qualified = id_jump;", "flush do jump sem qualificar por pc_write"),
 ("T6","mips_pipeline_top.v", r"\(id_sign_ext_imm << 2\)", "id_sign_ext_imm", "branch offset sem <<2"),
 ("T7","mips_pipeline_top.v", r"if_id_pc_plus4 \+ \(id_sign_ext_imm << 2\)", "if_id_pc_plus4 - 32'd4 + (id_sign_ext_imm << 2)", "branch relativo a PC em vez de PC+4"),
 ("T8","mips_pipeline_top.v", r"\{if_id_pc_plus4_32\[31:28\], id_addr26, 2'b00\}", "{if_id_pc_plus4_32[31:28], 2'b00, id_addr26}", "jump sem <<2"),
 ("T9","mips_pipeline_top.v", r"\(idex_branch_ne & ~ex_equal\)", "(idex_branch_ne & ex_equal)", "bne com polaridade invertida"),
 ("T10","mips_pipeline_top.v", r"\(idex_branch_eq & ex_equal\)", "(idex_branch_eq & ~ex_equal)", "beq com polaridade invertida"),
 ("T11","mips_pipeline_top.v", r"assign ex_branch_taken = .*;", "assign ex_branch_taken = 1'b0;", "branch nunca desvia"),
 ("BX1","mips_pipeline_top.v", r"assign id_ex_flush = hdu_id_ex_flush \| ex_branch_taken;", "assign id_ex_flush = hdu_id_ex_flush;", "branch no EX nao descarta a 2a instrucao (ID/EX)"),
 ("BX2","mips_pipeline_top.v", r"assign if_id_flush = hdu_if_id_flush \| ex_branch_taken;", "assign if_id_flush = hdu_if_id_flush;", "branch no EX nao descarta a 1a instrucao (IF/ID)"),
 ("BX3","id_ex_register.v", r"branch_eq_out    <= 1'b0;   // bolha nunca desvia", "branch_eq_out    <= branch_eq_out;", "bolha no ID/EX mantem o beq (desvia 2x)"),
 ("BX4","mips_pipeline_top.v", r"wire \[WIDTH-1:0\] alu_in_a_fwd = \(forward_a == 2'b10\) \? exmem_alu_result :", "wire [WIDTH-1:0] alu_in_a_fwd = (1'b0) ? exmem_alu_result :", "sem forwarding EX/MEM no operando A (ULA e branch)"),
 ("T12","sign_extend.v", r"assign out = in_signed;", "assign out = in;", "imediato sem extensao de sinal"),
 ("T18","mips_pipeline_top.v", r"pc \+ FOUR;", "pc + (FOUR << 1);", "PC+4 vira PC+8"),
 ("A5","alu.v", r"assign zero = \(result == \{WIDTH\{1'b0\}\}\);", "assign zero = (result != {WIDTH{1'b0}});", "flag zero invertida"),
 ("X1","instruction_memory.v", r"mem\[k\] = \{WIDTH\{1'b0\}\};", "k = k;", "imem sem zerar (X alem do programa)"),
 ("X2","data_memory.v", r"mem\[k\] = \{WIDTH\{1'b0\}\};", "k = k;", "dmem sem zerar (X)"),
 ("J1","mips_pipeline_top.v", r"\{if_id_pc_plus4_32\[31:28\], id_addr26, 2'b00\}", "{4'b0000, id_addr26, 2'b00}", "jump sem os 4 bits altos do PC+4"),
 ("T13","mips_pipeline_top.v", r"else if \(id_jump\)\n\s+pc <= jump_target;", "else if (1'b0)\n            pc <= jump_target;", "jump nunca atualiza PC"),
 ("T14","mips_pipeline_top.v", r"\.mem_to_reg_in\(exmem_mem_to_reg\)", ".mem_to_reg_in(1'b0)", "MEM/WB perde mem_to_reg (lw vira ALU)"),
 ("T15","mips_pipeline_top.v", r"wire ex_is_sll = \(ex_alu_ctrl == 4'b0100\);", "wire ex_is_sll = 1'b0;", "sll sem tratamento especial"),
 ("T16","mips_pipeline_top.v", r"wire \[WIDTH-1:0\] alu_operand_a = ex_is_sll \? alu_in_b_fwd : alu_in_a_fwd;", "wire [WIDTH-1:0] alu_operand_a = ex_is_sll ? idex_read_data2 : alu_in_a_fwd;", "sll: rt sem forwarding"),
 ("T17","mips_pipeline_top.v", r"\.address\(exmem_alu_result\), \.write_data\(exmem_write_data_out\)", ".address(exmem_alu_result), .write_data(idex_read_data2)", "sw grava dado do estagio EX (errado)"),
 ("H1","hazard_detection_unit.v", r"assign load_use_hazard  = .*;", "assign load_use_hazard = 1'b0;", "sem stall de load-use"),
 ("H2","hazard_detection_unit.v", r"\(\(id_ex_write_reg == if_id_rs\) \|\| \(id_ex_write_reg == if_id_rt\)\)", "(id_ex_write_reg == if_id_rs)", "load-use so' checa rs"),
 ("H3","hazard_detection_unit.v", r"\(\(id_ex_write_reg == if_id_rs\) \|\| \(id_ex_write_reg == if_id_rt\)\)", "(id_ex_write_reg == if_id_rt)", "load-use so' checa rt"),
 ("H4","hazard_detection_unit.v", r"assign branch_ex_hazard  = .*;", "assign branch_ex_hazard = 1'b0;", "sem stall branch dep. de ID/EX"),
 ("H5","hazard_detection_unit.v", r"assign branch_mem_hazard = .*;", "assign branch_mem_hazard = 1'b0;", "sem stall branch dep. de EX/MEM"),
 ("H6","hazard_detection_unit.v", r"assign pc_write    = ~stall;", "assign pc_write = 1'b1;", "stall nao congela PC"),
 ("H7","hazard_detection_unit.v", r"assign if_id_stall = stall;", "assign if_id_stall = 1'b0;", "stall nao segura IF/ID"),
 ("H8","hazard_detection_unit.v", r"assign id_ex_flush = stall;", "assign id_ex_flush = 1'b0;", "stall nao injeta bolha"),
 ("H9","hazard_detection_unit.v", r"assign if_id_flush = branch_or_jump_taken;", "assign if_id_flush = 1'b0;", "sem flush em desvio"),
 ("H10","hazard_detection_unit.v", r"\(id_ex_write_reg != \{REG_ADDR_WIDTH\{1'b0\}\}\) &&\n\s+", "", "hazard ID/EX sem checar $0"),
 ("H11","hazard_detection_unit.v", r"\(ex_mem_write_reg != \{REG_ADDR_WIDTH\{1'b0\}\}\) &&\n\s+", "", "hazard EX/MEM sem checar $0"),
 ("H12","hazard_detection_unit.v", r"assign branch_ex_hazard  = id_is_branch && id_ex_reg_write  && depends_on_id_ex;", "assign branch_ex_hazard = id_is_branch && depends_on_id_ex;", "branch_ex sem checar reg_write"),
 ("H13","hazard_detection_unit.v", r"assign branch_mem_hazard = id_is_branch && ex_mem_reg_write && depends_on_ex_mem;", "assign branch_mem_hazard = id_is_branch && depends_on_ex_mem;", "branch_mem sem checar reg_write"),
 ("R1","register_file.v", r"else if \(reg_write && write_reg != \{REG_ADDR_WIDTH\{1'b0\}\}\) begin", "else if (reg_write) begin", "banco permite escrever em $0"),
 ("R2","register_file.v", r"\(reg_write && write_reg == read_reg1\) \? write_data :", "1'b0 ? write_data :", "banco sem bypass write-first (porta 1)"),
 ("R3","register_file.v", r"\(reg_write && write_reg == read_reg2\) \? write_data :", "1'b0 ? write_data :", "banco sem bypass write-first (porta 2)"),
 ("R4","register_file.v", r"assign read_data1 = \(read_reg1 == \{REG_ADDR_WIDTH\{1'b0\}\}\) \? \{WIDTH\{1'b0\}\} :", "assign read_data1 = ", "leitura porta 1 sem forcar $0=0"),
 ("R5","register_file.v", r"assign read_data2 = \(read_reg2 == \{REG_ADDR_WIDTH\{1'b0\}\}\) \? \{WIDTH\{1'b0\}\} :", "assign read_data2 = ", "leitura porta 2 sem forcar $0=0"),
 ("R6","register_file.v", r"else if \(reg_write && write_reg", "else if (write_reg", "banco ignora reg_write"),
 ("I1","if_id_register.v", r"end else if \(flush\) begin\n\s+pc_plus4_out    <= pc_plus4_in;[^\n]*\n\s+instruction_out <= NOP;", "end else if (flush) begin\n            pc_plus4_out <= pc_plus4_in;\n            instruction_out <= instruction_in;", "IF/ID flush nao vira NOP"),
 ("I2","if_id_register.v", r"end else if \(stall\) begin\n\s+pc_plus4_out    <= pc_plus4_out;", "end else if (stall) begin\n            pc_plus4_out    <= pc_plus4_in;", "IF/ID stall nao segura pc_plus4"),
 ("I3","if_id_register.v", r"end else if \(flush\) begin", "end else if (stall) begin\n            pc_plus4_out <= pc_plus4_out; instruction_out <= instruction_out;\n        end else if (flush) begin", "IF/ID: stall vence flush"),
 ("D1","id_ex_register.v", r"reg_write_out    <= 1'b0;", "reg_write_out    <= reg_write_in;", "bolha ID/EX nao zera reg_write"),
 ("D2","id_ex_register.v", r"mem_write_out    <= 1'b0;", "mem_write_out    <= mem_write_in;", "bolha ID/EX nao zera mem_write"),
 ("D3","id_ex_register.v", r"mem_read_out     <= 1'b0;", "mem_read_out     <= mem_read_in;", "bolha ID/EX nao zera mem_read"),
 ("D4","id_ex_register.v", r"if \(reset \|\| flush\) begin", "if (reset) begin", "ID/EX sem flush"),
 ("D5","id_ex_register.v", r"rt_out           <= rt_in;", "rt_out           <= rd_in;", "ID/EX rt <- rd"),
 ("D6","id_ex_register.v", r"shamt_out        <= shamt_in;", "shamt_out        <= 5'd0;", "ID/EX perde shamt"),
 ("E1","ex_mem_register.v", r"mem_write_out  <= mem_write_in;", "mem_write_out  <= 1'b0;", "EX/MEM perde mem_write"),
 ("E2","ex_mem_register.v", r"write_data_out <= write_data_in;", "write_data_out <= alu_result_in;", "EX/MEM write_data <- alu_result"),
 ("E3","ex_mem_register.v", r"reg_write_out  <= reg_write_in;", "reg_write_out  <= 1'b1;", "EX/MEM reg_write sempre 1"),
 ("W1","mem_wb_register.v", r"write_reg_out  <= write_reg_in;", "write_reg_out  <= {REG_ADDR_WIDTH{1'b0}};", "MEM/WB perde destino"),
 ("W2","mem_wb_register.v", r"reg_write_out  <= reg_write_in;", "reg_write_out  <= 1'b1;", "MEM/WB reg_write sempre 1"),
 ("A1","alu.v", r"\(a_signed < b_signed\)", "(a < b)", "slt sem sinal"),
 ("A2","alu.v", r"4'b0110: result = a - b;", "4'b0110: result = a + b;", "sub vira add"),
 ("A3","alu.v", r"result = a << b\[4:0\];", "result = a >> b[4:0];", "sll vira srl"),
 ("A4","alu.v", r"4'b1100: result = ~\(a \| b\);", "4'b1100: result = (a | b);", "nor vira or"),
 ("C1","control_unit.v", r"(OPC_BNE: begin\n\s+alu_src    = 1'b0;\n\s+)branch_ne  = 1'b1;", r"\1branch_ne  = 1'b0;", "bne sem branch_ne"),
 ("C2","control_unit.v", r"(OPC_SW: begin\n\s+alu_src    = 1'b1;\n\s+)mem_write  = 1'b1;", r"\1mem_write  = 1'b0;", "sw sem mem_write"),
 ("C3","control_unit.v", r"(OPC_LW: begin\n(?:.*\n){3}\s+reg_write  = 1'b1;\n)\s+mem_read   = 1'b1;", r"\1        mem_read   = 1'b0;", "lw sem mem_read (deixa de gerar stall)"),
 ("C4","control_unit.v", r"(OPC_ADDI: begin\n(?:.*\n){2}\s+mem_to_reg = 1'b0;\n\s+)reg_write  = 1'b1;", r"\1reg_write  = 1'b0;", "addi sem reg_write"),
 ("C5","control_unit.v", r"OPC_J: begin\n\s+jump = 1'b1;", "OPC_J: begin\n                jump = 1'b0;", "j sem jump"),
 ("C6","alu_control.v", r"FUNCT_SLT: alu_ctrl = 4'b0111;", "FUNCT_SLT: alu_ctrl = 4'b0110;", "alu_control slt->sub"),
 ("P1","control_unit.v", r"OPC_RTYPE: begin", "6'b000000: begin", "opcode do R-type ignora o parametro (valor fixo)"),
 ("P2","control_unit.v", r"OPC_ADDI: begin", "6'b001000: begin", "opcode do addi ignora o parametro (valor fixo)"),
 ("P3","control_unit.v", r"OPC_LW: begin", "6'b100011: begin", "opcode do lw ignora o parametro (valor fixo)"),
 ("P4","control_unit.v", r"OPC_SW: begin", "6'b101011: begin", "opcode do sw ignora o parametro (valor fixo)"),
 ("P5","control_unit.v", r"OPC_BEQ: begin", "6'b000100: begin", "opcode do beq ignora o parametro (valor fixo)"),
 ("P6","control_unit.v", r"OPC_BNE: begin", "6'b000101: begin", "opcode do bne ignora o parametro (valor fixo)"),
 ("P7","control_unit.v", r"OPC_J: begin", "6'b000010: begin", "opcode do j ignora o parametro (valor fixo)"),
 ("P8","alu_control.v", r"FUNCT_ADD:( +)alu_ctrl", "6'b100000:\\1alu_ctrl", "funct do add ignora o parametro (valor fixo)"),
 ("P9","alu_control.v", r"FUNCT_SUB:( +)alu_ctrl", "6'b100010:\\1alu_ctrl", "funct do sub ignora o parametro (valor fixo)"),
 ("P10","alu_control.v", r"FUNCT_AND:( +)alu_ctrl", "6'b100100:\\1alu_ctrl", "funct do and ignora o parametro (valor fixo)"),
 ("P11","alu_control.v", r"FUNCT_OR:( +)alu_ctrl", "6'b100101:\\1alu_ctrl", "funct do or ignora o parametro (valor fixo)"),
 ("P12","alu_control.v", r"FUNCT_SLT:( +)alu_ctrl", "6'b101010:\\1alu_ctrl", "funct do slt ignora o parametro (valor fixo)"),
 ("P13","alu_control.v", r"FUNCT_SLL:( +)alu_ctrl", "6'b000000:\\1alu_ctrl", "funct do sll ignora o parametro (valor fixo)"),
 ("M1","data_memory.v", r"mem\[word_addr\] <= write_data;", "mem[word_addr] <= {WIDTH{1'b0}};", "dmem grava zero"),
 ("M2","data_memory.v", r"wire \[WORD_ADDR_BITS-1:0\] word_addr = address\[WORD_ADDR_BITS\+1:2\];", "wire [WORD_ADDR_BITS-1:0] word_addr = address[WORD_ADDR_BITS-1:0];", "dmem endereco sem >>2"),
 ("M3","data_memory.v", r"if \(mem_write\)\n", "if (1'b1)\n", "dmem escreve sempre"),
]
tbs_unit = "alu alu_control control_unit data_memory ex_mem_register forwarding_unit hazard_detection_unit id_ex_register if_id_register instruction_memory mem_wb_register register_file".split()
def sh(cmd, cwd, t=120):
    return subprocess.run(cmd, shell=True, cwd=cwd, capture_output=True, text=True, timeout=t)
def tb_list(d):
    tops = sorted(f[:-2] for f in os.listdir(d+"/tb") if f.startswith("tb_") and f.endswith(".v"))
    return tops
def run_mut(m):
    mid, f, rx, rep, desc = m
    d = tempfile.mkdtemp(prefix="mut_"+mid+"_")
    shutil.copytree(proj+"/rtl", d+"/rtl"); shutil.copytree(proj+"/tb", d+"/tb"); os.makedirs(d+"/sim")
    p = d+"/rtl/"+f; s = open(p).read()
    n = len(re.findall(rx, s))
    if n != 1:
        return (mid, desc, "PADRAO-NAO-ACHADO(%d)"%n, "")
    open(p,"w").write(re.sub(rx, rep, s, count=1))
    if s == open(p).read(): return (mid,desc,"SEM-MUDANCA","")
    killers = []
    allrtl = " ".join("rtl/"+x for x in sorted(os.listdir(d+"/rtl")))
    for tb in tb_list(d):
        base = tb[3:]
        src = allrtl if (base in ("mips_pipeline_top", "de10lite_top_pipeline") or not os.path.exists(d+"/rtl/"+base+".v")) else "rtl/"+base+".v"
        r = sh("iverilog -g2005 -s %s -o x_%s.vvp tb/%s.v %s"%(tb,tb,tb,src), d)
        if r.returncode != 0: killers.append(tb+"(comp)"); continue
        try: r = sh("vvp x_%s.vvp"%tb, d, 60)
        except subprocess.TimeoutExpired: killers.append(tb+"(timeout)"); continue
        if "TODOS OS TESTES PASSARAM" not in r.stdout: killers.append(tb)
    shutil.rmtree(d, ignore_errors=True)
    return (mid, desc, "MORTO" if killers else "SOBREVIVEU", ",".join(killers))
sel = [m for m in M if re.search(filt, m[0]+" "+m[4])] if filt else M
with cf.ThreadPoolExecutor(8) as ex:
    res = list(ex.map(run_mut, sel))
surv = 0
for r in res:
    print("%-4s %-11s %-42s %s"%(r[0], r[2], r[1], r[3][:70]))
    if r[2] != "MORTO": surv += 1
print("TOTAL=%d MORTOS=%d NAO-MORTOS=%d"%(len(res), len(res)-surv, surv))
