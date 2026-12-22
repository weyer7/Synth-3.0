# SPDX-FileCopyrightText: 2020 Efabless Corporation
# Modified for use by Purdue University 2026
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
# SPDX-License-Identifier: Apache-2.0
export CUP_ROOT ?= $(shell pwd)
export TIMING_ROOT ?= $(shell pwd)/dependencies/timing-scripts
export PROJECT_ROOT = $(CUP_ROOT)
MAKEFLAGS += --warn-undefined-variables

# Do the following when working in "eceprog" or in a Purdue ECE Lab
ifeq ($(shell bash -c '[ -n "$$HOSTNAME" ] && [[ "$$HOSTNAME" == ecelnx* || "$$HOSTNAME" == eceprog* ]] && echo yes'),yes)
# To have access to ECE 270 tool binaries
export PATH := /home/shay/a/ece270/bin:$(PATH)
export LD_LIBRARY_PATH := /home/shay/a/ece270/lib:$(LD_LIBRARY_PATH)
endif

export CARAVEL_ROOT?=$(PWD)/caravel
export UPRJ_ROOT?=$(PWD)
PRECHECK_ROOT?=${HOME}/mpw_precheck
export MCW_ROOT?=$(PWD)/mgmt_core_wrapper
SIM?=RTL

# Install lite version of caravel, (1): caravel-lite, (0): caravel
CARAVEL_LITE?=1

# PDK switch varient
export PDK?=sky130A
#export PDK?=gf180mcuC
export PDKPATH?=$(PDK_ROOT)/$(PDK)

PYTHON_BIN ?= python3
PYTHON_VENV := ./venv/bin/python

# Locate RISC-V toolchain automatically across common paths
# (riscv64-elf-gcc is the Homebrew name on macOS: `brew install riscv64-elf-gcc`)
RISCV_GCC_BIN := $(shell which riscv64-unknown-elf-gcc riscv64-elf-gcc 2>/dev/null | head -n 1 || \
                        find /usr/bin /bin /package/riscv-gnu-toolchain/bin /opt/riscv32/bin \
                        -maxdepth 1 -name "riscv64-unknown-elf-gcc" 2>/dev/null | head -n 1)

ifneq ($(RISCV_GCC_BIN),)
    DETECTED_GCC_PATH := $(dir $(RISCV_GCC_BIN))
    # Strip trailing slash for consistency
    DETECTED_GCC_PATH := $(DETECTED_GCC_PATH:/=)
    DETECTED_GCC_PREFIX := $(patsubst %-gcc,%,$(notdir $(RISCV_GCC_BIN)))
else
    DETECTED_GCC_PATH :=
    DETECTED_GCC_PREFIX := riscv64-unknown-elf
endif

ROOTLESS ?= 0
USER_ARGS = -u $$(id -u $$USER):$$(id -g $$USER)
ifeq ($(ROOTLESS), 1)
	USER_ARGS =
endif

# export OPENLANE_ROOT?=$(PWD)/dependencies/openlane_src  # We are not using OpenLane1

# export OPENLANE2_ROOT?=${HOME}/STARS2024/openlane2-2.0.7  # for nanoHUB
export OPENLANE2_ROOT?=~/librelane# Working somewhere with LibreLane
export BUS_WRAP_ROOT=$(PWD)/dependencies/BusWrap
export PLL_CALC_ROOT=$(PWD)/dependencies/caravel-pll-calculator
export PDK_ROOT?=$(PWD)/dependencies/pdks
# export PDK_ROOT?=/apps/share64/rocky8/openlane2/openlane2-stars2024-20240613/PDKS   # for nanoHUB
export DISABLE_LVS?=0

export ROOTLESS

export CIEL_DATA_SOURCE=static-web:https://chipfoundry.github.io/ciel-releases

# Make sure the PDK is up-to-date before submitting a tapeout
ifeq ($(PDK),sky130A)
	export OPEN_PDKS_COMMIT_LVS?=6d4d11780c40b20ee63cc98e645307a9bf2b2ab8
	export OPEN_PDKS_COMMIT?=3e0e31dcce8519a7dbb82590346db16d91b7244f
	MPW_TAG ?= CC2509

ifeq ($(CARAVEL_LITE),1)
	CARAVEL_NAME := caravel-lite
	CARAVEL_REPO := https://github.com/chipfoundry/caravel-lite
	CARAVEL_TAG := $(MPW_TAG)
else
	CARAVEL_NAME := caravel
	CARAVEL_REPO := https://github.com/chipfoundry/caravel
	CARAVEL_TAG := $(MPW_TAG)
endif

endif

ifeq ($(PDK),sky130B)
	export OPEN_PDKS_COMMIT_LVS?=6d4d11780c40b20ee63cc98e645307a9bf2b2ab8
	export OPEN_PDKS_COMMIT?=3e0e31dcce8519a7dbb82590346db16d91b7244f
	MPW_TAG ?= 2024.09.12-1

ifeq ($(CARAVEL_LITE),1)
	CARAVEL_NAME := caravel-lite
	CARAVEL_REPO := https://github.com/chipfoundry/caravel-lite
	CARAVEL_TAG := $(MPW_TAG)
else
	CARAVEL_NAME := caravel
	CARAVEL_REPO := https://github.com/chipfoundry/caravel
	CARAVEL_TAG := $(MPW_TAG)
endif

endif

ifeq ($(PDK),gf180mcuD)
	MPW_TAG ?= gfmpw-1c
	CARAVEL_NAME := caravel
	CARAVEL_REPO := https://github.com/chipfoundry/caravel-gf180mcu
	CARAVEL_TAG := $(MPW_TAG)
	export OPEN_PDKS_COMMIT?=78b7bc32ddb4b6f14f76883c2e2dc5b5de9d1cbc
endif

# PDK sky130A Standard Cell Libraries
LIBERTY := $(PDKPATH)/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_100C_1v80.lib
VERILOG := $(PDKPATH)/libs.ref/sky130_fd_sc_hd/verilog/primitives.v $(PDKPATH)/libs.ref/sky130_fd_sc_hd/verilog/sky130_fd_sc_hd.v
MAP = mapped

.PHONY: help
help:
	@cat Makefile_explain.txt

.PHONY: check-venv
check-venv:
	@python3 -c "import sys; sys.exit(0 if sys.prefix != sys.base_prefix else 1)" || \
		if [ -d venv ]; then \
			echo "\033[31mrun 'source venv/bin/activate' before running this target\033[0m"; \
			exit 1; \
		else \
			$(MAKE) venv; \
		fi

# Include Caravel Makefile Targets
# Use the caravel- prefix to avoid intercepting local Makefile targets.
.PHONY: caravel-%
caravel-%: check-caravel
	+$(MAKE) -f "$(CARAVEL_ROOT)/Makefile" $* \
		CARAVEL_ROOT="$(CARAVEL_ROOT)" \
		MPW_TAG="$(MPW_TAG)"

.PHONY: compress
compress: caravel-compress

.PHONY: uncompress
uncompress: caravel-uncompress

.PHONY: install
install:
	if [ -d "$(CARAVEL_ROOT)" ]; then\
		echo "Deleting exisiting $(CARAVEL_ROOT)" && \
		rm -rf $(CARAVEL_ROOT) && sleep 2;\
	fi
	echo "Installing $(CARAVEL_NAME).."
	git clone -b $(CARAVEL_TAG) $(CARAVEL_REPO) $(CARAVEL_ROOT) --depth=1

# Install DV setup
.PHONY: simenv
simenv:
	docker pull chipfoundry/dv:latest

# Install cocotb docker
.PHONY: simenv-cocotb
simenv-cocotb:
	docker pull chipfoundry/dv:cocotb

.PHONY: caravel-setup
caravel-setup: install
	+$(MAKE) -f "$(CARAVEL_ROOT)/Makefile" check-env install_mcw pdk-with-ciel \
		CARAVEL_ROOT="$(CARAVEL_ROOT)" \
		MPW_TAG="$(MPW_TAG)"

.PHONY: setup
setup: check_dependencies caravel-setup openlane setup-timing-scripts setup-cocotb precheck


.PHONY: purdue-setup
purdue-setup: check-venv check_dependencies caravel-setup bus-wrap-setup pll-calc-setup
	@echo "\033[0;32mSetup complete!!\n\033[0m"

dv_patterns=$(shell cd verilog/dv && find * -maxdepth 0 -type d)
cocotb-dv_patterns=$(shell cd verilog/dv/cocotb && find . -name "*.c"  | sed -e 's|^.*/||' -e 's/.c//')
dv-targets-rtl=$(dv_patterns:%=verify-%-rtl)
purdue-dv-targets-rtl=$(dv_patterns:%=purdue-verify-%-rtl)
cocotb-dv-targets-rtl=$(cocotb-dv_patterns:%=cocotb-verify-%-rtl)
dv-targets-gl=$(dv_patterns:%=verify-%-gl)
purdue-dv-targets-gl=$(dv_patterns:%=purdue-verify-%-gl)
cocotb-dv-targets-gl=$(cocotb-dv_patterns:%=cocotb-verify-%-gl)
dv-targets-gl-sdf=$(dv_patterns:%=verify-%-gl-sdf)
purdue-dv-targets-gl-sdf=$(dv_patterns:%=purdue-verify-%-gl-sdf)


TARGET_PATH=$(shell pwd)
verify_command="source ~/.bashrc && cd ${TARGET_PATH}/verilog/dv/$* && export SIM=${SIM} && make"
dv_base_dependencies=simenv
docker_run_verify=\
	docker run \
		$(USER_ARGS) \
		-v ${TARGET_PATH}:${TARGET_PATH} -v ${PDK_ROOT}:${PDK_ROOT} \
		-v ${CARAVEL_ROOT}:${CARAVEL_ROOT} \
		-v ${MCW_ROOT}:${MCW_ROOT} \
		-e TARGET_PATH=${TARGET_PATH} -e PDK_ROOT=${PDK_ROOT} \
		-e CARAVEL_ROOT=${CARAVEL_ROOT} \
		-e TOOLS=/foss/tools/riscv-gnu-toolchain-rv32i/217e7f3debe424d61374d31e33a091a630535937 \
		-e DESIGNS=$(TARGET_PATH) \
		-e USER_PROJECT_VERILOG=$(TARGET_PATH)/verilog \
		-e PDK=$(PDK) \
		-e CORE_VERILOG_PATH=$(TARGET_PATH)/mgmt_core_wrapper/verilog \
		-e CARAVEL_VERILOG_PATH=$(TARGET_PATH)/caravel/verilog \
		-e MCW_ROOT=$(MCW_ROOT) \
		chipfoundry/dv:latest \
		sh -c $(verify_command)

#SIM is GL or RTL
custom_run_verify =\
	@if [ -z "$(DETECTED_GCC_PATH)" ]; then \
        echo "\033[0;31m========================================================================\033[0m"; \
        echo "\033[0;31mERROR: RISC-V toolchain (riscv64-unknown-elf-gcc) not found!\033[0m"; \
        echo "Checked: /bin, /usr/bin, /package/riscv-gnu-toolchain/bin, and system PATH."; \
        echo "If running locally, please install it using: 'sudo apt install gcc-riscv64-unknown-elf'"; \
        echo "\033[0;31m========================================================================\033[0m"; \
        exit 1; \
    fi; \
    export TARGET_PATH=${TARGET_PATH} &&\
    export PDK_ROOT=${PDK_ROOT} &&\
    export CARAVEL_ROOT=${CARAVEL_ROOT} &&\
    export DESIGNS=$(TARGET_PATH) &&\
    export USER_PROJECT_VERILOG=$(TARGET_PATH)/verilog &&\
    export PDK=$(PDK) &&\
    export CORE_VERILOG_PATH=$(TARGET_PATH)/mgmt_core_wrapper/verilog &&\
    export CARAVEL_VERILOG_PATH=$(TARGET_PATH)/caravel/verilog &&\
    export MCW_ROOT=$(MCW_ROOT) &&\
	export GCC_PREFIX=$(DETECTED_GCC_PREFIX) &&\
	export GCC_PATH=$(DETECTED_GCC_PATH) &&\
	export USER_PROJECT_VERILOG=$(PWD)/verilog &&\
    cd verilog/dv/$* && export SIM=${SIM} && make
# If you're Aidan, use this:
# export GCC_PREFIX=riscv32-unknown-elf &&\
# export GCC_PATH=/opt/riscv32/bin &&\

# If working on eceprog, use this:
# export GCC_PREFIX=riscv64-unknown-elf &&\
# export GCC_PATH=/package/riscv-gnu-toolchain/bin &&\

.PHONY: verify
verify: $(dv-targets-rtl)

.PHONY: verify-all-rtl
verify-all-rtl: $(dv-targets-rtl)

.PHONY: verify-all-gl
verify-all-gl: $(dv-targets-gl)

.PHONY: verify-all-gl-sdf
verify-all-gl-sdf: $(dv-targets-gl-sdf)

$(dv-targets-rtl): SIM=RTL
$(dv-targets-rtl): verify-%-rtl: $(dv_base_dependencies)
	$(docker_run_verify)

$(purdue-dv-targets-rtl): SIM=RTL
$(purdue-dv-targets-rtl): purdue-verify-%-rtl: check-caravel zicsr-fix nebula
	@$(custom_run_verify) || ( echo "Please check to ensure march=rv32i_zicsr not march=rv32i: mgmt_core_wrapper/verilog/dv/make/var.makefile"; exit 1 )

$(dv-targets-gl): SIM=GL
$(dv-targets-gl): verify-%-gl: $(dv_base_dependencies)
	$(docker_run_verify)

$(purdue-dv-targets-gl): SIM=GL
$(purdue-dv-targets-gl): purdue-verify-%-gl: check-caravel zicsr-fix nebula
	$(custom_run_verify)

$(dv-targets-gl-sdf): SIM=GL_SDF
$(dv-targets-gl-sdf): verify-%-gl-sdf: $(dv_base_dependencies)
	$(docker_run_verify)

$(purdue-dv-targets-gl-sdf): SIM=GL_SDF
$(purdue-dv-targets-gl-sdf): purdue-verify-%-gl-sdf: check-caravel zicsr-fix
	$(custom_run_verify)

make_what=setup $(blocks) $(dv-targets-rtl) $(dv-targets-gl) $(dv-targets-gl-sdf) $(clean-targets)
.PHONY: what
what:
	# $(make_what)

# Install LibreLane
.PHONY: librelane openlane librelane-% openlane2-venv openlane2-docker-container
openlane: librelane
librelane: librelane-venv
openlane2-venv: librelane-venv
openlane2-docker-container: librelane-docker-image
librelane-%:
	$(MAKE) -C openlane $@
	
# Alias to install with Ciel
.PHONY: pdk-with-volare
pdk-with-volare:
	@if [ ! -f "$(CARAVEL_ROOT)/Makefile" ]; then \
		$(MAKE) purdue-setup; \
	else \
		$(MAKE) -f "$(CARAVEL_ROOT)/Makefile" pdk-with-ciel \
			CARAVEL_ROOT="$(CARAVEL_ROOT)" \
			MPW_TAG="$(MPW_TAG)"; \
	fi

#### Not sure if the targets following are of any use

# Create symbolic links to caravel's main files
.PHONY: simlink
simlink: check-caravel
### Symbolic links relative path to $CARAVEL_ROOT
	$(eval MAKEFILE_PATH := $(shell realpath --relative-to=openlane $(CARAVEL_ROOT)/openlane/Makefile))
	$(eval PIN_CFG_PATH  := $(shell realpath --relative-to=openlane/user_project_wrapper $(CARAVEL_ROOT)/openlane/user_project_wrapper_empty/pin_order.cfg))
	mkdir -p openlane
	mkdir -p openlane/user_project_wrapper
	cd openlane &&\
	ln -sf $(MAKEFILE_PATH) Makefile
	cd openlane/user_project_wrapper &&\
	ln -sf $(PIN_CFG_PATH) pin_order.cfg

# Update Caravel
.PHONY: update_caravel
update_caravel: check-caravel
	cd $(CARAVEL_ROOT)/ && git checkout $(CARAVEL_TAG) && git pull

# Uninstall Caravel
.PHONY: uninstall
uninstall:
	rm -rf $(CARAVEL_ROOT)


# Install Pre-check
# Default installs to the user home directory, override by "export PRECHECK_ROOT=<precheck-installation-path>"
.PHONY: precheck
precheck:
	if [ -d "$(PRECHECK_ROOT)" ]; then\
		echo "Deleting exisiting $(PRECHECK_ROOT)" && \
		rm -rf $(PRECHECK_ROOT) && sleep 2;\
	fi
	@echo "Installing Precheck.."
	@git clone --depth=1 --branch $(MPW_TAG) https://github.com/chipfoundry/mpw_precheck.git $(PRECHECK_ROOT)
	@docker pull chipfoundry/mpw_precheck:latest

.PHONY: run-precheck
run-precheck: check-pdk check-precheck
	@if [ "$$DISABLE_LVS" = "1" ]; then\
		$(eval INPUT_DIRECTORY := $(shell pwd)) \
		cd $(PRECHECK_ROOT) && \
		docker run -it -v $(PRECHECK_ROOT):$(PRECHECK_ROOT) \
		-v $(INPUT_DIRECTORY):$(INPUT_DIRECTORY) \
		-v $(PDK_ROOT):$(PDK_ROOT) \
		-v $(HOME)/.ipm:$(HOME)/.ipm \
		-e INPUT_DIRECTORY=$(INPUT_DIRECTORY) \
		-e PDK_PATH=$(PDK_ROOT)/$(PDK) \
		-e PDK_ROOT=$(PDK_ROOT) \
		-e PDKPATH=$(PDKPATH) \
		-u $(shell id -u $(USER)):$(shell id -g $(USER)) \
		chipfoundry/mpw_precheck:latest bash -c "cd $(PRECHECK_ROOT) ; python3 mpw_precheck.py --input_directory $(INPUT_DIRECTORY) --pdk_path $(PDK_ROOT)/$(PDK) license makefile default documentation consistency gpio_defines xor magic_drc klayout_feol klayout_beol klayout_offgrid klayout_met_min_ca_density klayout_pin_label_purposes_overlapping_drawing klayout_zeroarea"; \
	else \
		$(eval INPUT_DIRECTORY := $(shell pwd)) \
		cd $(PRECHECK_ROOT) && \
		docker run -it -v $(PRECHECK_ROOT):$(PRECHECK_ROOT) \
		-v $(INPUT_DIRECTORY):$(INPUT_DIRECTORY) \
		-v $(PDK_ROOT):$(PDK_ROOT) \
		-v $(HOME)/.ipm:$(HOME)/.ipm \
		-e INPUT_DIRECTORY=$(INPUT_DIRECTORY) \
		-e PDK_PATH=$(PDK_ROOT)/$(PDK) \
		-e PDK_ROOT=$(PDK_ROOT) \
		-e PDKPATH=$(PDKPATH) \
		-u $(shell id -u $(USER)):$(shell id -g $(USER)) \
		chipfoundry/mpw_precheck:latest bash -c "cd $(PRECHECK_ROOT) ; python3 mpw_precheck.py --input_directory $(INPUT_DIRECTORY) --pdk_path $(PDK_ROOT)/$(PDK)"; \
	fi

.PHONY: enable-lvs-pdk
enable-lvs-pdk:
	@if [ ! -d "$(UPRJ_ROOT)/venv/bin/ciel" ]; then \
		$(MAKE) purdue-setup; \
	fi
	$(UPRJ_ROOT)/venv/bin/ciel enable $(OPEN_PDKS_COMMIT_LVS)

BLOCKS = $(shell cd lvs && find * -maxdepth 0 -type d)
LVS_BLOCKS = $(foreach block, $(BLOCKS), lvs-$(block))
$(LVS_BLOCKS): lvs-% : ./lvs/%/lvs_config.json check-pdk check-precheck
	@$(eval INPUT_DIRECTORY := $(shell pwd))
	@cd $(PRECHECK_ROOT) && \
	docker run -v $(PRECHECK_ROOT):$(PRECHECK_ROOT) \
	-v $(INPUT_DIRECTORY):$(INPUT_DIRECTORY) \
	-v $(PDK_ROOT):$(PDK_ROOT) \
	-u $(shell id -u $(USER)):$(shell id -g $(USER)) \
	chipfoundry/mpw_precheck:latest bash -c "export PYTHONPATH=$(PRECHECK_ROOT) ; cd $(PRECHECK_ROOT) ; python3 checks/lvs_check/lvs.py --pdk_path $(PDK_ROOT)/$(PDK) --design_directory $(INPUT_DIRECTORY) --output_directory $(INPUT_DIRECTORY)/lvs --design_name $* --config_file $(INPUT_DIRECTORY)/lvs/$*/lvs_config.json"

.PHONY: clean
clean:
	@find openlane/*/ -maxdepth 1 -type d -name runs -exec rm -rf {} + && \
	find verilog/rtl/team_projects/*/ -maxdepth 1 -type d -name build -exec rm -rf {} + && \
	cd ./verilog/dv/ && \
		$(MAKE) -j$(THREADS) clean

.PHONY: check-caravel
check-caravel:
	@if [ ! -f "$(CARAVEL_ROOT)/Makefile" ]; then \
		echo "Caravel Root: $(CARAVEL_ROOT) doesn't exist. Running purdue-setup."; \
		$(MAKE) purdue-setup || exit $$?; \
	fi
	@test -f "$(CARAVEL_ROOT)/Makefile" || \
		(echo "ERROR: Caravel installation failed."; exit 1)

check-precheck:
	@if [ ! -d "$(PRECHECK_ROOT)" ]; then \
		echo "Pre-check Root: "$(PRECHECK_ROOT)" doesn't exists, please export the correct path before running make. "; \
		exit 1; \
	fi

check-pdk:
	@if [ ! -d "$(PDK_ROOT)" ]; then \
		echo "PDK Root: "$(PDK_ROOT)" doesn't exists, please export the correct path before running make. "; \
		exit 1; \
	fi

# .PHONY: help
# help:
# 	cd $(CARAVEL_ROOT) && $(MAKE) help
# 	@$(MAKE) -pRrq -f $(lastword $(MAKEFILE_LIST)) : 2>/dev/null | awk -v RS= -F: '/^# File/,/^# Finished Make data base/ {if ($$1 !~ "^[#.]") {print $$1}}' | sort | egrep -v -e '^[^[:alnum:]]' -e '^$@$$'

.PHONY: check_dependencies
check_dependencies:
	@if [ ! -d "$(PWD)/dependencies" ]; then \
		mkdir $(PWD)/dependencies; \
	fi

timing-scripts-repo=https://github.com/chipfoundry/timing-scripts.git

$(TIMING_ROOT):
	@mkdir -p $(CUP_ROOT)/dependencies
	@git clone $(timing-scripts-repo) $(TIMING_ROOT)

.PHONY: setup-timing-scripts
setup-timing-scripts: $(TIMING_ROOT)
	@( cd $(TIMING_ROOT) && git pull )
	@#( cd $(TIMING_ROOT) && git fetch && git checkout $(MPW_TAG); )

.PHONY: install-caravel-cocotb
install-caravel-cocotb:
	rm -rf ./venv-cocotb
	$(PYTHON_BIN) -m venv ./venv-cocotb
	./venv-cocotb/bin/$(PYTHON_BIN) -m pip install --upgrade --no-cache-dir pip
	./venv-cocotb/bin/$(PYTHON_BIN) -m pip install --upgrade --no-cache-dir caravel-cocotb

.PHONY: setup-cocotb-env
setup-cocotb-env:
	@(python3 $(PROJECT_ROOT)/verilog/dv/setup-cocotb.py $(CARAVEL_ROOT) $(MCW_ROOT) $(PDK_ROOT) $(PDK) $(PROJECT_ROOT))

.PHONY: setup-cocotb
setup-cocotb: install-caravel-cocotb setup-cocotb-env simenv-cocotb

.PHONY: cocotb-verify-all-rtl
cocotb-verify-all-rtl: 
	@(cd $(PROJECT_ROOT)/verilog/dv/cocotb && $(PROJECT_ROOT)/venv-cocotb/bin/caravel_cocotb -tl user_proj_tests/user_proj_tests.yaml )
	
.PHONY: cocotb-verify-all-gl
cocotb-verify-all-gl:
	@(cd $(PROJECT_ROOT)/verilog/dv/cocotb && $(PROJECT_ROOT)/venv-cocotb/bin/caravel_cocotb -tl user_proj_tests/user_proj_tests_gl.yaml -sim GL)

$(cocotb-dv-targets-rtl): cocotb-verify-%-rtl: 
	@(cd $(PROJECT_ROOT)/verilog/dv/cocotb && $(PROJECT_ROOT)/venv-cocotb/bin/caravel_cocotb -t $*  )
	
$(cocotb-dv-targets-gl): cocotb-verify-%-gl:
	@(cd $(PROJECT_ROOT)/verilog/dv/cocotb && $(PROJECT_ROOT)/venv-cocotb/bin/caravel_cocotb -t $* -sim GL)

./verilog/gl/user_project_wrapper.v:
	$(error you don't have $@)

./env/spef-mapping.tcl:
	@echo "run the following:"
	@echo "make extract-parasitics"
	@echo "make create-spef-mapping"
	exit 1

.PHONY: create-spef-mapping
create-spef-mapping: ./verilog/gl/user_project_wrapper.v
	docker run \
		--rm \
		$(USER_ARGS) \
		-v $(PDK_ROOT):$(PDK_ROOT) \
		-v $(CUP_ROOT):$(CUP_ROOT) \
		-v $(CARAVEL_ROOT):$(CARAVEL_ROOT) \
		-v $(MCW_ROOT):$(MCW_ROOT) \
		-v $(TIMING_ROOT):$(TIMING_ROOT) \
		-w $(shell pwd) \
		chipfoundry/timing-scripts:latest \
		python3 $(TIMING_ROOT)/scripts/generate_spef_mapping.py \
			-i ./verilog/gl/user_project_wrapper.v \
			-o ./env/spef-mapping.tcl \
			--pdk-path $(PDK_ROOT)/$(PDK) \
			--macro-parent chip_core/mprj \
			--project-root "$(CUP_ROOT)"


.PHONY: extract-parasitics
extract-parasitics: ./verilog/gl/user_project_wrapper.v
	docker run \
		--rm \
		$(USER_ARGS) \
		-v $(PDK_ROOT):$(PDK_ROOT) \
		-v $(CUP_ROOT):$(CUP_ROOT) \
		-v $(CARAVEL_ROOT):$(CARAVEL_ROOT) \
		-v $(MCW_ROOT):$(MCW_ROOT) \
		-v $(TIMING_ROOT):$(TIMING_ROOT) \
		-w $(shell pwd) \
		chipfoundry/timing-scripts:latest \
		python3 $(TIMING_ROOT)/scripts/get_macros.py \
			-i ./verilog/gl/user_project_wrapper.v \
			-o ./tmp-macros-list \
			--project-root "$(CUP_ROOT)" \
			--pdk-path $(PDK_ROOT)/$(PDK)
	@cat ./tmp-macros-list | cut -d " " -f2 \
		| xargs -I % bash -c "$(MAKE) -C $(TIMING_ROOT) \
			-f $(TIMING_ROOT)/timing.mk rcx-% || echo 'Cannot extract %. Probably no def for this macro'"
	@$(MAKE) -C $(TIMING_ROOT) -f $(TIMING_ROOT)/timing.mk rcx-user_project_wrapper
	@cat ./tmp-macros-list
	@rm ./tmp-macros-list

.PHONY: caravel-sta
caravel-sta: ./env/spef-mapping.tcl
	@$(MAKE) -C $(TIMING_ROOT) -f $(TIMING_ROOT)/timing.mk caravel-timing-typ -j3
	@$(MAKE) -C $(TIMING_ROOT) -f $(TIMING_ROOT)/timing.mk caravel-timing-fast -j3
	@$(MAKE) -C $(TIMING_ROOT) -f $(TIMING_ROOT)/timing.mk caravel-timing-slow -j3
	@echo =============================================Summary=============================================
	@find $(PROJECT_ROOT)/signoff/caravel/openlane-signoff/timing/*/ -name "summary.log" | head -n1 \
		| xargs head -n5 | tail -n1
	@find $(PROJECT_ROOT)/signoff/caravel/openlane-signoff/timing/*/ -name "summary.log" \
		| xargs -I {} bash -c "head -n7 {} | tail -n1"
	@echo =================================================================================================
	@echo "You can find results for all corners in $(CUP_ROOT)/signoff/caravel/openlane-signoff/timing/"
	@echo "Check summary.log of a specific corner to point to reports with reg2reg violations"
	@echo "Cap and slew violations are inside summary.log file itself"

# LibreLane
blocks=$(shell cd $(PROJECT_ROOT)/openlane && find * -maxdepth 0 -type d)
.PHONY: $(blocks)
$(blocks): % :
	$(MAKE) uncompress
	$(MAKE) nebula
	if [ "$*" = "user_project_wrapper" ]; then \
		$(MAKE) -C openlane $* || true; \
	else \
		$(MAKE) -C openlane $*; \
	fi
	$(MAKE) gdsrender_$*_klayout

.PHONY: harden
harden: $(blocks)

clean-targets=$(blocks:%=clean-%)
.PHONY: $(clean-targets)
$(clean-targets): clean-% :
	rm -f ./verilog/gl/$*.v
	rm -f ./spef/$*.spef
	rm -f ./sdc/$*.sdc
	rm -f ./sdf/$*.sdf
	rm -f ./gds/$*.gds
	rm -f ./mag/$*.mag
	rm -f ./lef/$*.lef
	rm -f ./maglef/*.maglef


# Define individual drc-<block> targets
BLOCKS = $(shell cd gds && find . -maxdepth 1 -type f \( -name '*.gds' -o -name '*.gds.gz' \) -printf '%f\n' | sed -E 's/\.gds(\.gz)?$$//' | sort -u)
DRC_BLOCKS = $(foreach block, $(BLOCKS), drc-$(block))
$(DRC_BLOCKS): drc-% : gds/%.gds check-pdk check-precheck
	@mkdir -p drc/logs
	@mkdir -p drc/outputs/reports
	@$(eval INPUT_DIRECTORY := $(shell pwd))
	@echo "Running DRC check for $*..."
	@cd $(PRECHECK_ROOT) && \
	docker run -d -v $(PRECHECK_ROOT):$(PRECHECK_ROOT) \
	-v $(INPUT_DIRECTORY):$(INPUT_DIRECTORY) \
	-v $(PDK_ROOT):$(PDK_ROOT) \
	-u $(shell id -u $(USER)):$(shell id -g $(USER)) \
	chipfoundry/mpw_precheck:latest bash -c "export PYTHONPATH=$(PRECHECK_ROOT) ; cd $(PRECHECK_ROOT) ; python3 checks/drc_checks/klayout/klayout_gds_drc_check.py --pdk $(PDK) --gds_input_file_path $(INPUT_DIRECTORY)/gds/$*.gds --output_directory $(INPUT_DIRECTORY)/drc --feol --beol --off_grid"

#***************************************************************************
# Purdue-Only Targets Below
#***************************************************************************

.PHONY: venv
venv:
	@python3 -m venv venv
	@./venv/bin/pip install --upgrade pip
	@./venv/bin/pip install PyYAML
	@./venv/bin/pip install matplotlib
	@echo "\033[31mrun 'source venv/bin/activate' before running this target\033[0m"
	@exit 1

.PHONY: zicsr-fix
zicsr-fix:
	cd $(MCW_ROOT)/verilog/dv/make &&\
	sed -i.bak 's/rv32i /rv32i_zicsr /g' var.makefile

#Clone BusWrap Repo
.PHONY: bus-wrap-setup
bus-wrap-setup: check_dependencies
	@pip install svmodule &&\
	cd $(PWD)/dependencies &&\
	if [ ! -d "BusWrap" ]; then \
		git clone https://github.com/weyer7/BusWrap.git; \
		cd BusWrap; \
		git checkout a8fe654; \
	else \
		echo "\nBusWrap is already set up!\n"; \
	fi

#Generate Bus Wrap Verilog files for teams
.PHONY: bus-wrap-generate
bus-wrap-generate:
	cd $(PWD)/verilog/rtl &&\
	make generate

#Clone PLL calculator repo
.PHONY: pll-calc-setup
pll-calc-setup: check_dependencies
	cd $(PWD)/dependencies &&\
	if [ ! -d "caravel-pll-calculator" ]; then \
		git clone https://github.com/kbeckmann/caravel-pll-calculator.git; \
		cd caravel-pll-calculator; \
		git checkout 93e6223; \
	else \
		echo "\nPLL Calculator is already set up!\n"; \
	fi

.PHONY: caravel-pll-calc
caravel-pll-calc:
ifdef freq_MHz
	@$(PYTHON_VENV) $(PLL_CALC_ROOT)/caravel_pll.py generate --clkin 10 --clkout $(freq_MHz) --allow-deviation
else
	@$(PYTHON_VENV) $(PLL_CALC_ROOT)/caravel_pll.py list --clkin 10
endif

fpga-pll-calc:
ifdef freq_MHz
	@icepll -i 12 -o $(freq_MHz) -m
else
	echo "Please enter an output frequency"
endif

# Example target: sim-src-team_00-t00_flex_counter
# These testbenches must live within the dv/team_##/module_tests directory and will output there too
.PHONY: sim-src-%
sim-src-%: nebula
	@echo "\n------------"
	@echo "Team Folder: $(firstword $(subst -, ,$*))"
	@echo "Module Name: $(lastword $(subst -, ,$*))"
	@echo "------------\n"
	export USER_PROJECT_VERILOG=$(PWD)/verilog &&\
	cd $(PWD)/verilog/dv/$(firstword $(subst -, ,$*))/module_tests &&\
	make sim_$(lastword $(subst -, ,$*))_src

# Example target: sim-syn-team_00-t00_flex_counter
# These testbenches must live within the dv/team_##/module_tests directory and will output there too
.PHONY: sim-syn-%
sim-syn-%: nebula
	$(MAKE) syn-$*
	@echo "\n------------"
	@echo "Team Folder: $(firstword $(subst -, ,$*))"
	@echo "Module Name: $(lastword $(subst -, ,$*))"
	@echo "------------\n"
	export USER_PROJECT_VERILOG=$(PWD)/verilog &&\
	cd $(PWD)/verilog/dv/$(firstword $(subst -, ,$*))/module_tests &&\
	make sim_$(lastword $(subst -, ,$*))_syn


# Compilation and Simulation with Synopsys VCS
# The testbenches must live within the dv/team_##/module_tests directory and will output there too
# Example target: tbsim-source-team_00-t00_flex_counter
.PHONY: tbsim-source-%
tbsim-source-%: nebula
	@echo "\n------------"
	@echo "Team Folder: $(firstword $(subst -, ,$*))"
	@echo "Module Name: $(lastword $(subst -, ,$*))"
	@echo "------------\n"
	export USER_PROJECT_VERILOG=$(PWD)/verilog &&\
	export PDKPATH=$(PDKPATH) &&\
	export TEAM_NAME=$(firstword $(subst -, ,$*)) &&\
	cd $(PWD)/verilog/dv/$(firstword $(subst -, ,$*))/module_tests &&\
	make sim-source-$(lastword $(subst -, ,$*))



# Prototype design on iCE40 FPGA
# Example: make cram_team_00
.PHONY: cram_%
cram_%:
	@set -e; \
	V="$(UPRJ_ROOT)/verilog"; T="$$V/rtl/team_projects/$*"; \
	B="$$T/build"; F="$*_fpga_top"; S="$$T/$$F.sv"; \
	R="$$V/rtl/commercial_sram"; W="$$R/CF_SRAM_4096x32.v"; \
	mkdir -p "$$B"; \
	trap 'sed -i "s/sram_for_FPGA/CF_SRAM_1024x32_macro/g" "$$W"' EXIT; \
	echo "Preparing FPGA build for $*..."; \
	P=$$(awk '$$1=="`define" && $$2=="PLL" {print $$3; exit}' "$$S"); \
	awk '\
		$$1=="`define" && $$2=="PLL" {print "`define PLL"; next} \
		{print} \
	' "$$S" > "$$B/$$F.sv"; \
	P=$$(awk '$$1=="`define" && $$2=="PLL" {print $$3; exit}' "$$S"); \
	if [ -n "$$P" ]; then \
		O=$$($(MAKE) --no-print-directory fpga-pll-calc freq_MHz="$$P"); \
		G=$$(printf '%s\n' "$$O" | sed -n '/^\/\*\*/ , /^endmodule/p'); \
		[ -n "$$G" ] || { echo "ERROR: PLL generation failed"; exit 1; }; \
		sed -i '/^\/\*\*$$/,/^\*\/$$/d; /^module pll(/,/^endmodule/d' "$$S"; \
		printf '%s\n' "$$G" >> "$$S"; \
	else \
		echo "PLL disabled; using hardware clock."; \
	fi; \
	cp "$$W" "$$B/CF_SRAM_4096x32.v"; \
	sed -i 's/CF_SRAM_1024x32_macro/sram_for_FPGA/g' "$$W"; \
	FILES=$$(find "$$T" -maxdepth 1 -type f -name '*.sv' ! -name "$$F.sv" -printf '%p '); \
	echo "Running Yosys synthesis..."; \
	yosys -p "read_verilog -sv -noblackbox \
		$(UPRJ_ROOT)/fpga_support/ice40hx8k.sv \
		$$B/$$F.sv $$FILES $$T/src/*.sv \
		$$V/rtl/wishbone_manager/wishbone_manager.sv \
		$$R/ram_controller_wb.v $$B/CF_SRAM_4096x32.v \
		$$R/CF_SRAM_4096x32_inner.v $$R/sram_for_FPGA.v \
		$$V/rtl/wishbone_interconnect/*.sv; \
		synth_ice40 -top ice40hx8k; \
		write_json -noscopeinfo $$B/$$F.json"; \
	echo "Running nextpnr..."; \
	if [ -n "$$P" ]; then \
		nextpnr-ice40 --hx8k --package ct256 \
			--pcf "$(UPRJ_ROOT)/fpga_support/pinmap.pcf" \
			--asc "$$B/$$F.asc" --json "$$B/$$F.json" \
			--freq $$P; \
	else \
		nextpnr-ice40 --hx8k --package ct256 \
			--pcf "$(UPRJ_ROOT)/fpga_support/pinmap.pcf" \
			--asc "$$B/$$F.asc" --json "$$B/$$F.json" \
			--freq 12; \
	fi; \
	icepack "$$B/$$F.asc" "$$B/$$F.bin"; \
	iceprog -S "$$B/$$F.bin"; \
	echo "FPGA build complete: $*"


# Prototype design on iCE40 FPGA
# Example target: make flash_team_00
.PHONY: flash_%
flash_%:
	@set -e; \
	V="$(UPRJ_ROOT)/verilog"; T="$$V/rtl/team_projects/$*"; \
	B="$$T/build"; F="$*_fpga_top"; S="$$T/$$F.sv"; \
	R="$$V/rtl/commercial_sram"; W="$$R/CF_SRAM_4096x32.v"; \
	mkdir -p "$$B"; \
	trap 'sed -i "s/sram_for_FPGA/CF_SRAM_1024x32_macro/g" "$$W"' EXIT; \
	echo "Preparing FPGA build for $*..."; \
	P=$$(awk '$$1=="`define" && $$2=="PLL" {print $$3; exit}' "$$S"); \
	awk '\
		$$1=="`define" && $$2=="PLL" {print "`define PLL"; next} \
		{print} \
	' "$$S" > "$$B/$$F.sv"; \
	P=$$(awk '$$1=="`define" && $$2=="PLL" {print $$3; exit}' "$$S"); \
	if [ -n "$$P" ]; then \
		O=$$($(MAKE) --no-print-directory fpga-pll-calc freq_MHz="$$P"); \
		G=$$(printf '%s\n' "$$O" | sed -n '/^module pll(/,/^endmodule/p'); \
		[ -n "$$G" ] || { echo "ERROR: PLL generation failed"; exit 1; }; \
		sed -i '/^module pll(/,/^endmodule/d' "$$S"; \
		printf '%s\n' "$$G" >> "$$S"; \
	else \
		echo "PLL disabled; using hardware clock."; \
	fi; \
	cp "$$W" "$$B/CF_SRAM_4096x32.v"; \
	sed -i 's/CF_SRAM_1024x32_macro/sram_for_FPGA/g' "$$W"; \
	FILES=$$(find "$$T" -maxdepth 1 -type f -name '*.sv' ! -name "$$F.sv" -printf '%p '); \
	echo "Running Yosys synthesis..."; \
	yosys -p "read_verilog -sv -noblackbox \
		$(UPRJ_ROOT)/fpga_support/ice40hx8k.sv \
		$$B/$$F.sv $$FILES $$T/src/*.sv \
		$$V/rtl/wishbone_manager/wishbone_manager.sv \
		$$R/ram_controller_wb.v $$B/CF_SRAM_4096x32.v \
		$$R/CF_SRAM_4096x32_inner.v $$R/sram_for_FPGA.v \
		$$V/rtl/wishbone_interconnect/*.sv; \
		synth_ice40 -top ice40hx8k; \
		write_json -noscopeinfo $$B/$$F.json"; \
	echo "Running nextpnr..."; \
	if [ -n "$$P" ]; then \
		nextpnr-ice40 --hx8k --package ct256 \
			--pcf "$(UPRJ_ROOT)/fpga_support/pinmap.pcf" \
			--asc "$$B/$$F.asc" --json "$$B/$$F.json" \
			--freq $$P; \
	else \
		nextpnr-ice40 --hx8k --package ct256 \
			--pcf "$(UPRJ_ROOT)/fpga_support/pinmap.pcf" \
			--asc "$$B/$$F.asc" --json "$$B/$$F.json" \
			--freq 12; \
	fi; \
	icepack "$$B/$$F.asc" "$$B/$$F.bin"; \
	iceprog "$$B/$$F.bin"; \
	echo "FPGA build complete: $*"

# KLayout Command
klayout_cmd = \
	"klayout $(PROJECT_ROOT)/gds/$*.gds \
	-nn $(PDKPATH)/libs.tech/klayout/tech/$(PDK).lyt \
	-l $(PDKPATH)/libs.tech/klayout/tech/$(PDK).lyp"

save_image ?= 0
RENDER_DIR ?= $(PROJECT_ROOT)/renders
GDS_FILES  := $(wildcard $(PROJECT_ROOT)/gds/*.gds)

klayout_cmd = klayout $(PROJECT_ROOT)/gds/$*.gds \
	-nn $(PDKPATH)/libs.tech/klayout/tech/$(PDK).lyt \
	-l $(PDKPATH)/libs.tech/klayout/tech/$(PDK).lyp

ifeq ($(save_image),1)
	klayout_cmd += -rd output_file=$(RENDER_DIR)/$*.png -r scripts/klayout_script.py
endif

# Open GDSII of design in KLayout
# Example target: make gdsview_team_00_klayout
# May need to add X11 forwarding permissions with "xhost +si:localuser:$USER"
.PHONY: gdsview_%_klayout
gdsview_%_klayout:
	$(MAKE) uncompress
	@if echo "$(blocks)" | grep -qw "$*"; then \
		if [ -f "$(PROJECT_ROOT)/gds/$*.gds" ]; then \
			echo "Opening GDSII layout of $* in KLayout..."; \
			nix-shell --run "$(klayout_cmd)" --pure $(OPENLANE2_ROOT)/shell.nix; \
		else \
			if [ -n "$(wildcard $(PROJECT_ROOT)/gds/$*.gds.gz*)" ]; then \
				echo "Error: Design $* has a compressed GDSII file. Run \"make uncompress\" to extract the original file"; \
				false; \
			else \
				echo "Error: Design $* exists, but no GDSII file found"; \
				false; \
			fi; \
		fi; \
	else \
		echo "Error: Design $* does not exist"; \
		false; \
	fi

# Open GDSII of design in KLayout (edit mode)
# Example target: make gdsedit_team_00_klayout
# May need to add X11 forwarding permissions with "xhost +si:localuser:$USER"
.PHONY: gdsedit_%_klayout
gdsedit_%_klayout:
	$(MAKE) uncompress
	@if echo "$(blocks)" | grep -qw "$*"; then \
		if [ -f "$(PROJECT_ROOT)/gds/$*.gds" ]; then \
			echo "Opening GDSII layout of $* in KLayout..."; \
			nix-shell --run "$(klayout_cmd) -e" --pure $(OPENLANE2_ROOT)/shell.nix; \
		else \
			if [ -n "$(wildcard $(PROJECT_ROOT)/gds/$*.gds.gz*)" ]; then \
				echo "Error: Design $* has a compressed GDSII file. Run \"make uncompress\" to extract the original file"; \
				false; \
			else \
				echo "Error: Design $* exists, but no GDSII file found"; \
				false; \
			fi; \
		fi; \
	else \
		echo "Error: Design $* does not exist"; \
		false; \
	fi

# Render a single GDSII file to $(RENDER_DIR)/<block>.png and exit
.PHONY: gdsrender_%_klayout
gdsrender_%_klayout:
	$(MAKE) uncompress
	@if [ -f "$(PROJECT_ROOT)/gds/$*.gds" ]; then \
		mkdir -p "$(RENDER_DIR)"; \
		echo "Rendering $* -> $(RENDER_DIR)/$*.png..."; \
		nix-shell --pure $(OPENLANE2_ROOT)/shell.nix --run "klayout $(PROJECT_ROOT)/gds/$*.gds \
			-nn $(PDKPATH)/libs.tech/klayout/tech/$(PDK).lyt \
			-l $(PDKPATH)/libs.tech/klayout/tech/$(PDK).lyp \
			-rd output_file=$(RENDER_DIR)/$*.png \
			-rd auto_exit=1 \
			-r scripts/klayout_script.py"; \
	else \
		echo "Error: $(PROJECT_ROOT)/gds/$*.gds not found"; \
		false; \
	fi

# Batch-render all .gds files in $(PROJECT_ROOT)/gds/ to $(RENDER_DIR)/<name>.png
.PHONY: gdsrender_all_klayout
gdsrender_all_klayout:
	$(MAKE) uncompress
	@if [ -z "$(GDS_FILES)" ]; then \
		echo "Error: No .gds files found in $(PROJECT_ROOT)/gds, Have you ran "make uncompress"?"; \
		false; \
	fi
	@mkdir -p "$(RENDER_DIR)"
	@nix-shell --pure $(OPENLANE2_ROOT)/shell.nix --run '\
		for gds in $(GDS_FILES); do \
			name=$$(basename "$$gds" .gds); \
			echo "Rendering $$name -> $(RENDER_DIR)/$$name.png..."; \
			klayout "$$gds" \
				-nn $(PDKPATH)/libs.tech/klayout/tech/$(PDK).lyt \
				-l $(PDKPATH)/libs.tech/klayout/tech/$(PDK).lyp \
				-rd output_file="$(RENDER_DIR)/$$name.png" \
				-rd auto_exit=1 \
				-r scripts/klayout_script.py || exit 1; \
		done'


# Convert design HDL code from SystemVerilog to Verilog
.PHONY: sv2v_%
# Example target: make sv2v_team_00
sv2v_%:
	@mkdir -p verilog/rtl/team_projects/$*/converted_modules
	@sv2v \
		-I verilog/rtl/team_projects/$*/src \
		-w verilog/rtl/team_projects/$*/converted_modules/$*.v \
		$(wildcard verilog/rtl/team_projects/$*/src/*.sv) \
		$(wildcard verilog/rtl/team_projects/$*/src/*.v) \
# 		verilog/rtl/team_projects/$*/$*.sv
	@echo "Conversion complete: verilog/rtl/team_projects/$*/converted_modules/$*.v"


# Lint a module
.PHONY: vlint-%
# Example targets: make vlint-team_00 (for top level module), make vlint-team_00-t00_flex_counter (for submodule)
vlint-%:
	@export USER_PROJECT_VERILOG=$(UPRJ_ROOT)/verilog &&\
	export TEAM_DIR=$$USER_PROJECT_VERILOG/rtl/team_projects/$(firstword $(subst -, ,$*)) &&\
	export SRC_DIR=$$TEAM_DIR/src &&\
	if [ "$(firstword $(subst -, ,$*))" = "$(lastword $(subst -, ,$*))" ]; then \
		verilator --lint-only --timing -Wall -Wno-EOFNEWLINE -Wno-TIMESCALEMOD -y $$SRC_DIR \
		-y $$USER_PROJECT_VERILOG/rtl/wishbone_manager \
		-y $$USER_PROJECT_VERILOG/rtl/sram \
		$$TEAM_DIR/$(lastword $(subst -, ,$*)).sv; \
	else \
		verilator --lint-only --timing -Wall -Wno-EOFNEWLINE -Wno-TIMESCALEMOD -y $$SRC_DIR \
		-y $$USER_PROJECT_VERILOG/rtl/wishbone_manager \
		-y $$USER_PROJECT_VERILOG/rtl/sram \
		$$SRC_DIR/$(lastword $(subst -, ,$*)).sv; \
	fi

# Synthesize a module
.PHONY: syn-%
# Example targets: make syn-team_00 (for top level module), make syn-team_00-t00_flex_counter (for submodule)
syn-%:
	@export USER_PROJECT_VERILOG=$(UPRJ_ROOT)/verilog &&\
	export TEAM_DIR=$$USER_PROJECT_VERILOG/rtl/team_projects/$(firstword $(subst -, ,$*)) &&\
	export SRC_DIR=$$TEAM_DIR/src &&\
	export TOP_MODULE=$(lastword $(subst -, ,$*)) &&\
	export TEAM=$(firstword $(subst -, ,$*)) &&\
	export SYN_DIR=$$USER_PROJECT_VERILOG/gl/$$TEAM/ &&\
	mkdir -p $$USER_PROJECT_VERILOG/gl/$$TEAM &&\
	if [ "$(firstword $(subst -, ,$*))" = "$(lastword $(subst -, ,$*))" ]; then \
		yosys -d -p "read_verilog -sv -noblackbox $$SRC_DIR/*.sv $$TEAM_DIR/$$TOP_MODULE.sv; synth -top $$TEAM; \
		dfflibmap -liberty $(LIBERTY); abc -liberty $(LIBERTY); clean; write_verilog -noattr -noexpr -nohex -nodec -defparam $$SYN_DIR/$$TOP_MODULE.v;" > $$SYN_DIR/$$TOP_MODULE.log; \
	else \
		yosys -d -p "read_verilog -sv -noblackbox $$SRC_DIR/*; synth -top $$TOP_MODULE; \
		dfflibmap -liberty $(LIBERTY); abc -liberty $(LIBERTY); clean; write_verilog -noattr -noexpr -nohex -nodec -defparam $$SYN_DIR/$$TOP_MODULE.v;" > $$SYN_DIR/$$TOP_MODULE.log; \
	fi
	@echo -e "\nSynthesis complete!\n"

# Assemble RISC-V assembly (.asm) file into a list of instructions in a C header file
# Useful for CPU teams so they can load RISC-V instructions into RAM
assemble_%:
	@if [ -z "$(DETECTED_GCC_PATH)" ]; then \
        echo "\033[0;31m========================================================================\033[0m"; \
        echo "\033[0;31mERROR: RISC-V toolchain (riscv64-unknown-elf-gcc) not found!\033[0m"; \
        echo "Checked: /bin, /usr/bin, /package/riscv-gnu-toolchain/bin, and system PATH."; \
        echo "If running locally, please install it using: 'sudo apt install gcc-riscv64-unknown-elf'"; \
        echo "\033[0;31m========================================================================\033[0m"; \
        exit 1; \
    fi; \
	@export GCC_PREFIX=$(DETECTED_GCC_PREFIX) &&\
	export GCC_PATH=$(DETECTED_GCC_PATH) &&\
	cd verilog/dv && make assy2hex_$*


# Use this if you wish to view your design's congestion
congestion_gui:
	nix-shell --run "openroad -exit -no_splash -gui -metrics $(PWD)/openlane/tmp.json" --pure $(OPENLANE2_ROOT)/shell.nix
	
# Thanks to ChatGPT and Aidan Jacobsen for the following target
# Examples:
# "make init_team_00": Creates the required files for team_00 if they don't exist
# "make init_team_00 pristine=1": Deletes and recreates the files for team_00
pristine ?= 0
.PHONY: init_team_%
init_team_%:
	@team_number=$(subst init_team_,,$@); \
	echo "Attempting to initialize team_$$team_number"; \
	pristine="$(pristine)"; \
	# Check for --pristine argument \
	if echo "$$pristine" | grep -q -- '1'; then \
		pristine=1; \
		$(MAKE) delete team_$* ALLOW_DELETE=1; \
	fi; \
	# Validate team number format \
	if ! echo "$$team_number" | grep -qE '^[0-9][0-9]$$'; then \
		echo "\033[31mERROR\033[0m: The target must be of the format init_team_## with a 2-digit number."; \
		exit 1; \
	fi; \
	# If pristine is set and the directory exists, delete it \
	if [ $$pristine -eq 1 ] && [ -d "./verilog/rtl/team_projects/team_$$team_number" ]; then \
		echo "Deleting existing directory ./verilog/rtl/team_projects/team_$$team_number"; \
		rm -rf ./verilog/rtl/team_projects/team_$$team_number; \
	fi; \
	# If pristine is set and the directory exists, delete it \
	if [ $$pristine -eq 1 ] && [ -d "./verilog/dv/team_$$team_number" ]; then \
		echo "Deleting existing directory ./verilog/dv/team_$$team_number"; \
		rm -rf ./verilog/dv/team_$$team_number; \
	fi; \
	# If pristine is set and the directory exists, delete it \
	if [ $$pristine -eq 1 ] && [ -d "./openlane/team_$$team_number" ]; then \
		echo "Deleting existing directory ./openlane/team_$$team_number"; \
		rm -rf ./openlane/team_$$team_number; \
	fi; \
	# If the directory doesn't exist, create it and copy files \
	if [ ! -d "./verilog/rtl/team_projects/team_$$team_number" ]; then \
		if [ ! -d "./verilog/dv/team_$$team_number" ]; then \
			if [ ! -d "./openlane/team_$$team_number" ]; then \
				echo "Creating directory ./verilog/rtl/team_projects/team_$$team_number"; \
				mkdir -p ./verilog/rtl/team_projects/team_$$team_number; \
				echo "Creating directory ./verilog/rtl/team_projects/team_$$team_number/src"; \
				mkdir -p ./verilog/rtl/team_projects/team_$$team_number/src; \
				echo "Creating Makefile"; \
				sed "s/##/$$team_number/g" ./template_files/Makefile_rtl > ./verilog/rtl/team_projects/team_$$team_number/Makefile; \
				echo "Creating team_$$team_number.sv"; \
				sed "s/##/$$team_number/g" ./template_files/team.sv > ./verilog/rtl/team_projects/team_$$team_number/team_$$team_number.sv; \
				echo "Creating team_$$team_number"'_Wrapper.sv'; \
				sed "s/##/$$team_number/g" ./template_files/team_Wrapper.sv > "./verilog/rtl/team_projects/team_$$team_number/team_$$team_number"'_Wrapper.sv'; \
				echo "Creating team_$$team_number"'_fpga_top.sv'; \
				sed "s/##/$$team_number/g" ./template_files/fpga_top.sv > "./verilog/rtl/team_projects/team_$$team_number/team_$$team_number"'_fpga_top.sv'; \
				echo "Creating team_$$team_number.yml"; \
				sed "s/##/$$team_number/g" ./template_files/team.yml > ./verilog/rtl/team_projects/team_$$team_number/team_$$team_number.yml; \
				echo "Creating includes"; \
				sed "s/##/$$team_number/g" ./template_files/includes > ./verilog/rtl/team_projects/team_$$team_number/includes; \
				echo "Creating directory ./verilog/dv/team_$$team_number"; \
				mkdir -p ./verilog/dv/team_$$team_number; \
				echo "Creating directory ./verilog/dv/team_$$team_number/module_tests"; \
				mkdir -p ./verilog/dv/team_$$team_number/module_tests; \
				echo "Creating ./verilog/dv/team_$$team_number/Makefile"; \
				sed "s/##/$$team_number/g" ./template_files/Makefile_dv > ./verilog/dv/team_$$team_number/Makefile; \
				echo "Creating ./verilog/dv/team_$$team_number/module_tests/Makefile"; \
				sed "s/##/$$team_number/g" ./template_files/Makefile_dv_module > ./verilog/dv/team_$$team_number/module_tests/Makefile; \
				echo "Creating ./verilog/dv/team_$$team_number/team_$$team_number"'_tb.v'; \
				sed "s/##/$$team_number/g" ./template_files/team_tb.v > "./verilog/dv/team_$$team_number/team_$$team_number"'_tb.v'; \
				echo "Creating ./verilog/dv/team_$$team_number/team_$$team_number.c"; \
				sed "s/##/$$team_number/g" ./template_files/team.c > ./verilog/dv/team_$$team_number/team_$$team_number.c; \
				echo "Creating ./verilog/dv/team_$$team_number/team_$${team_number}_pico.c"; \
				sed "s/##/$$team_number/g" ./template_files/team_pico.c > ./verilog/dv/team_$$team_number/team_$${team_number}_pico.c; \
				echo "Creating directory ./openlane/team_$$team_number"; \
				mkdir -p ./openlane/team_$$team_number; \
				echo "Creating ./openlane/team_$$team_number/config.json"; \
				sed "s/##/$$team_number/g" ./template_files/config.json > ./openlane/team_$$team_number/config.json; \
				echo "Creating directory ./docs/team_$$team_number"; \
				mkdir -p ./docs/team_$$team_number; \
				echo "Creating ./docs/team_$$team_number/README.md"; \
				sed "s/TEAM_ID/$$team_number/g" ./template_files/team_docs.md > ./docs/team_$$team_number/README.md; \
				echo "\033[32mSUCCESS\033[0m: Initialization complete for team_$$team_number"; \
			else \
				echo "\033[31mERROR\033[0m: Directory ./opnelane/team_$$team_number already exists."; \
				exit 1; \
			fi \
		else \
			echo "\033[31mERROR\033[0m: Directory ./verilog/dv/team_$$team_number already exists."; \
			exit 1; \
		fi \
	else \
		echo "\033[31mERROR\033[0m: Directory ./verilog/rtl/team_projects/team_$$team_number already exists."; \
		exit 1; \
	fi


ALLOW_DELETE ?= 0
.PHONY: delete_team_%
delete_team_%:
	@team_number=$(subst delete_team_,,$@); \
	if ! echo "$$team_number" | grep -qE '^[0-9][0-9]$$'; then \
		echo "\033[31mERROR\033[0m: Target must be format delete_team_## with a 2-digit number."; \
		exit 1; \
	fi; \
	if [ "$(ALLOW_DELETE)" != "1" ]; then \
		echo "\033[31mERROR\033[0m: Deleting team directories is locked to prevent accidental data loss."; \
		echo "To proceed, run: \033[33mmake delete_team_$$team_number ALLOW_DELETE=1\033[0m"; \
		exit 1; \
	fi; \
	echo "Deleting directories for team_$$team_number..."; \
	rm -rf ./verilog/rtl/team_projects/team_$$team_number; \
	rm -rf ./verilog/dv/team_$$team_number; \
	rm -rf ./verilog/gl/team_$$team_number; \
	rm -rf ./openlane/team_$$team_number; \
	rm -rf ./docs/team_$$team_number; \
	rm -rf ./signoff/team_$$team_number; \
	echo "\033[32mSUCCESS\033[0m: Deleted all directories for team_$$team_number." \
	echo "Deleting hardening artifacts for team_$$team_number..."; \
	rm ./def/team_$$team_number.def; \
	rm ./gds/team_$$team_number.gds*; \
	rm ./lef/team_$$team_number.lef; \
	rm ./lib/team_$$team_number.lib; \
	rm ./mag/team_$$team_number.mag; \
	rm ./sdc/team_$$team_number.sdc; \
	rm ./spef/team_$$team_number.spef; \
	rm ./spef/multicorner/team_$$team_number.*.spef; \
	rm ./spi/lvs/team_$$team_number.spice; \
	rm ./verilog/gl/team_$$team_number.v; \
	rm ./renders/team_$$team_number.png; \
	echo "\033[32mSUCCESS\033[0m: Deleted all hardening artifacts for team_$$team_number."

# Configure team files
.PHONY: nebula-team
nebula-team: check-venv check_naming
	$(PYTHON_VENV) ./scripts/team_includes_generation.py
	$(PYTHON_VENV) ./scripts/team_config_json_generation.py

# Create NEBULA top level files
#use place_macros.py --from-cfg to manually place subteam macros from user_project_wrapper/macro.cfg
#40MHz default clock
clk_per_ns ?= 25
.PHONY: nebula
nebula: check-venv bus-wrap-generate nebula-team
	$(PYTHON_VENV) ./scripts/nebula_generation.py
	$(PYTHON_VENV) ./scripts/includes_generation.py
	$(PYTHON_VENV) ./scripts/config_generation.py --clk_per_ns $(clk_per_ns)
	$(PYTHON_VENV) ./scripts/place_macros.py --spacing 220 --grid 5 --halo 50 --density 0.1 --margin 100 --margin-south 200 --chip-width 2920 --chip-height 3520 --iterations 100
# 	$(PYTHON_VENV) ./scripts/place_macros.py --from-cfg
	$(PYTHON_VENV) ./scripts/update_docs.py
	
.PHONY: check_naming
check_naming: check-venv
	python3 .github/scripts/module_naming_test.py

.PHONY: check_files
check_files: check-venv
	python3 .github/scripts/check_new_files.py

.PHONY: purdue-check
purdue-check: check_files check_naming

write_enable ?= 0
.PHONY: update-naming
update-naming: check-venv
#   update includes first (new includes will be commented)
	$(PYTHON_VENV) ./scripts/team_includes_generation.py
ifeq ($(write_enable),1)
	$(PYTHON_VENV) scripts/team_rename.py
else
	$(PYTHON_VENV) scripts/team_rename.py --dry-run
endif

# Bring-up targets (not yet working with WSL)

# Perform complete flash of team firmware
# Example: make purdue-flash-team_00
.PHONY: purdue-flash-%
purdue-flash-%: check-venv
	cp verilog/dv/$*/$*.c caravel_bringup/purdue-config/load.c
	cp verilog/dv/$*/$*_pico.c caravel_bringup/purdue-config/pico_caravel/pico_teamXX.c
	sed -i 's/#include <stub.c>/#include <stub.h>/g' caravel_bringup/purdue-config/load.c
	cd caravel_bringup/purdue-config && $(MAKE) flash-team

# Flash heartbeat test program to caravel
.PHONY: flash-heartbeat
flash-heartbeat: check-venv
	cp docs/chip_bring-up/bring-up_heartbeat.c caravel_bringup/purdue-config/load.c
	cp docs/chip_bring-up/bring-up_heartbeat_pico.c caravel_bringup/purdue-config/pico_caravel/pico_teamXX.c
	cd caravel_bringup/purdue-config && $(MAKE) flash-team