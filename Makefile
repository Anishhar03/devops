TF_DIR := infra/terraform
SSH_KEY ?= ~/.ssh/id_rsa

.PHONY: validate tf-init tf-plan tf-apply deploy smoke logs destroy

validate:
	bash scripts/check_local.sh

tf-init:
	terraform -chdir=$(TF_DIR) init

tf-plan:
	terraform -chdir=$(TF_DIR) plan

tf-apply:
	terraform -chdir=$(TF_DIR) apply

deploy:
	bash scripts/deploy.sh $(SSH_KEY)

smoke:
	bash scripts/smoke_test.sh

logs:
	bash scripts/logs.sh $(SSH_KEY)

destroy:
	terraform -chdir=$(TF_DIR) destroy

