WB_DIRECTORY := $(shell pwd)

#Extract the folder name (e.g. team_1_proj)
WB_DIRECTORY_NAME := $(notdir $(WB_DIRECTORY))

#If the yml does not exist in this directory, this generates it from the team_1_proj.sv file
.PHONY: generate_wb_yaml
generate_wb_yaml:
	@if [ ! -f $(WB_DIRECTORY_NAME).yml ]; then \
		python3 $(BUS_WRAP_ROOT)/scripts/v2yaml.py $(WB_DIRECTORY_NAME).sv $(WB_DIRECTORY_NAME) > $(WB_DIRECTORY_NAME).yml; \
    fi


#Patched target to correctly generate 32-bit register offsets
.PHONY: generate_wb_wrapper
generate_wb_wrapper:
	@if [ ! -f $(WB_DIRECTORY_NAME)_WB.sv ]; then \
		python3 $(BUS_WRAP_ROOT)/scripts/bus_wrap.py $(WB_DIRECTORY_NAME).yml -wb \
		| sed -E 's/(`timescale\s+1ns\/1ps)/\/\/ \1/g' \
		| sed -E 's/`define\t+WB_AW\t+16/`define\t\t\tWB_AW\t\t32/g' \
		| sed -E 's/`WB_AW'\''h([0-9A-Fa-f]{4})\b/`WB_AW'\''h3200\1/g' \
		| sed -E 's/(`include\s+"wb_wrapper\.vh")/\/\/ \1/g' > $(WB_DIRECTORY_NAME)_WB.sv; \
	fi
	