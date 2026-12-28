POR ?= por
PYTHON ?= python3

.PHONY: check examples test

check:
	$(POR) check src/AI.pooria tests/provider_contract.pooria

examples:
	$(POR) check examples/chat.pooria examples/local_rag.pooria

test: check examples
	POR_BIN="$(POR)" $(PYTHON) tests/provider_contract.py
