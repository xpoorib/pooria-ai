POR ?= por
PYTHON ?= python3

.PHONY: check examples test

check:
	$(POR) check src/AI.por tests/provider_contract.por

examples:
	$(POR) check examples/chat.por examples/local_rag.por

test: check examples
	POR_BIN="$(POR)" $(PYTHON) tests/provider_contract.py
