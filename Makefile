SHELL := /bin/bash
ENV ?= all
PYTHON ?= python3
.DEFAULT_GOAL := help
.PHONY: help setup init plan up up-dev up-prod stop start down status seed configure-mail credentials unit validate test test-ha test-persistence test-alert test-monitoring package
help:
	@echo 'make up | up-dev | up-prod | status | stop | start | validate | unit | test'
	@echo 'make test-ha | test-persistence | test-alert | test-monitoring | configure-mail | credentials | package'
setup init plan up stop start down status seed credentials unit:
	$(PYTHON) scripts/lab.py $@ $(ENV)
up-dev:
	$(PYTHON) scripts/lab.py up dev
up-prod:
	$(PYTHON) scripts/lab.py up prod
configure-mail:
	$(PYTHON) scripts/lab.py gmail
validate:
	terraform fmt -check -recursive infra
	terraform -chdir=infra/environments/dev validate
	terraform -chdir=infra/environments/prod validate
test:
	$(PYTHON) scripts/verify.py smoke
test-ha:
	$(PYTHON) scripts/verify.py ha
test-persistence:
	$(PYTHON) scripts/verify.py persistence
test-alert:
	$(PYTHON) scripts/verify.py alert
test-monitoring:
	$(PYTHON) scripts/verify.py monitoring
package:
	$(PYTHON) scripts/package.py
