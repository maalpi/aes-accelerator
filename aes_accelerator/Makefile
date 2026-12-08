RTL_DIR = rtl

RTL_FILES = $(RTL_DIR)/minisoc_aes/minisoc_aes_sbox.sv \
            $(RTL_DIR)/minisoc_aes/minisoc_aes_sub_bytes.sv \
            $(RTL_DIR)/minisoc_aes/minisoc_aes_shift_rows.sv \
            $(RTL_DIR)/minisoc_aes/minisoc_aes_mix_columns.sv \
            $(RTL_DIR)/minisoc_aes/minisoc_aes_add_round_key.sv \
            $(RTL_DIR)/minisoc_aes/minisoc_aes_inv_sbox.sv \
            $(RTL_DIR)/minisoc_aes/minisoc_aes_inv_sub_bytes.sv \
            $(RTL_DIR)/minisoc_aes/minisoc_aes_inv_shift_rows.sv \
            $(RTL_DIR)/minisoc_aes/minisoc_aes_inv_mix_columns.sv \
            $(RTL_DIR)/minisoc_aes/minisoc_aes_key_exp.sv \
            $(RTL_DIR)/minisoc_aes/minisoc_aes_dp.sv \
            $(RTL_DIR)/minisoc_aes/minisoc_aes_ctrl.sv \
            $(RTL_DIR)/minisoc_aes/minisoc_aes_top.sv \
            $(RTL_DIR)/minisoc_mem/minisoc_mem_mux.sv \
            $(RTL_DIR)/minisoc_mem/minisoc_memory.sv \
            $(RTL_DIR)/minisoc_pll/minisoc_pll_mock.sv \
            $(RTL_DIR)/minisoc_spi/minisoc_spi.sv

# Por padrão, roda o testbench da Semana 6 (tb_minisoc_aes_top).
# Para rodar outro TB individual, basta usar:
#   make TOP=tb_minisoc_memory
#   make TOP=tb_minisoc_spi
TOP ?= tb_minisoc_aes_top
TB_FILES = $(wildcard tb/tb_*/$(TOP).sv)

TIMESCALE = 1ns/1ps

VLOGAN_FLAGS = -full64 -sverilog -kdb +lint=all -timescale=$(TIMESCALE)
VCS_FLAGS    = -full64 -timescale=$(TIMESCALE) -debug_access+all -kdb

all: run

# Sintaxe + lint (RTL e testbench escolhido)
syntax:
	vlogan $(VLOGAN_FLAGS) $(RTL_FILES) $(TB_FILES)

# Lint apenas do RTL
lint:
	vlogan $(VLOGAN_FLAGS) $(RTL_FILES)

# Compilação / elaboração
compile: syntax
	vcs $(VCS_FLAGS) -top $(TOP)

# Simulação do testbench escolhido
run: compile
	./simv

# Roda TODOS os testbenches individuais em sequência!
ALL_TBS = tb_minisoc_aes_sbox \
          tb_minisoc_aes_sub_bytes \
          tb_minisoc_aes_shift_rows \
          tb_minisoc_aes_mix_columns \
          tb_minisoc_aes_add_round_key \
          tb_minisoc_aes_inv_sbox \
          tb_minisoc_aes_inv_sub_bytes \
          tb_minisoc_aes_inv_shift_rows \
          tb_minisoc_aes_inv_mix_columns \
          tb_minisoc_aes_key_exp \
          tb_minisoc_aes_dp \
          tb_minisoc_pll_mock \
          tb_minisoc_spi \
          tb_minisoc_memory \
          tb_minisoc_aes_top

test_all:
	vlogan $(VLOGAN_FLAGS) $(RTL_FILES) tb/tb_*/*.sv
	@for tb in $(ALL_TBS); do \
		echo "--------------------------------------------------------"; \
		echo " Compilando e rodando: $$tb"; \
		echo "--------------------------------------------------------"; \
		vcs $(VCS_FLAGS) -top $$tb && ./simv || exit 1; \
	done

wave:
	verdi -ssf waves.fsdb &

clean:
	rm -rf csrc simv* *.daidir novas* AN.DB ucli.key verdi* DVEfiles \
		.vlogan* *.fsdb *.vcd *.log work work.lib++

.PHONY: all syntax lint compile run test_all wave clean
