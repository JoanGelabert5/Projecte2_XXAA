SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.DEFAULT_GOAL := help
# Les operacions sobre la mateixa infraestructura s'executen en sèrie.
.NOTPARALLEL:

ENV ?= all
PYTHON ?= python3
ifeq ($(ENV),all)
ENVS := dev prod
else ifeq ($(ENV),dev)
ENVS := dev
else ifeq ($(ENV),prod)
ENVS := prod
else
$(error ENV ha de ser dev, prod o all)
endif

SERVICES := web nginx postgresql redis minio prometheus grafana loki alloy cadvisor alertmanager mailpit socket_proxy nginx_exporter
DESTROY_TARGETS := $(addprefix -target=module.,$(SERVICES))

.PHONY: help smtp-setup setup init plan up up-dev up-prod stop start down status seed credentials unit validate test test-ha test-persistence test-alert test-monitoring test-nginx package

help:
	@echo 'make up | up-dev | up-prod | status | stop | start | validate | unit | test'
	@echo 'make setup | init | plan | seed | credentials | smtp-setup | down | package'
	@echo 'make test-ha | test-persistence | test-alert | test-monitoring | test-nginx'
	@echo 'ENV=dev | prod | all (per defecte: all). Primera arrencada: make setup, després make up.'
	@echo 'Després de make stop, usa make start.'

# Python només prepara secrets, mostra credencials i passa secrets al seed.
setup seed credentials smtp-setup:
	$(PYTHON) scripts/lab.py $@ $(ENV)

init:
	@for env in $(ENVS); do \
		echo "Inicialització: $$env"; \
		terraform -chdir=infra/environments/$$env init -input=false; \
	done

plan:
	@for env in $(ENVS); do \
		echo "Pla: $$env"; \
		terraform -chdir=infra/environments/$$env init -input=false; \
		terraform -chdir=infra/environments/$$env plan -input=false; \
	done

up:
	@for env in $(ENVS); do \
		echo "Desplegament: $$env"; \
		terraform -chdir=infra/environments/$$env init -input=false; \
		terraform -chdir=infra/environments/$$env apply -input=false -auto-approve; \
	done

up-dev:
	$(MAKE) up ENV=dev

up-prod:
	$(MAKE) up ENV=prod

status:
	@for env in $(ENVS); do \
		docker --host unix:///var/run/docker.sock ps -a --filter label=xxaa.project=practica2 --filter label=xxaa.environment=$$env \
			--format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'; \
	done

stop start:
	@for env in $(ENVS); do \
		names=$$(docker --host unix:///var/run/docker.sock ps -a --filter label=xxaa.project=practica2 \
			--filter label=xxaa.environment=$$env --format '{{.Names}}'); \
		if [ -n "$$names" ]; then docker --host unix:///var/run/docker.sock $@ $$names; fi; \
	done

down:
	@for env in $(ENVS); do \
		terraform -chdir=infra/environments/$$env destroy -auto-approve -input=false $(DESTROY_TARGETS); \
		echo "$$env: contenidors retirats; es conserven volums, xarxes, imatges i estat Terraform."; \
	done

unit:
	@for env in $(ENVS); do \
		docker --host unix:///var/run/docker.sock run --rm xxaa2-web:$$env python -m unittest discover -s tests -v; \
	done

validate:
	terraform fmt -check -recursive infra
	@for env in $(ENVS); do \
		terraform -chdir=infra/environments/$$env validate; \
	done

test:
	$(PYTHON) scripts/verify.py smoke
test-ha:
	$(PYTHON) scripts/verify.py ha
test-persistence:
	$(PYTHON) scripts/verify.py persistence
test-alert:
	$(PYTHON) scripts/verify.py alert
test-nginx:
	$(PYTHON) scripts/verify.py nginx
test-monitoring:
	$(PYTHON) scripts/verify.py monitoring
package:
	$(PYTHON) scripts/package.py
