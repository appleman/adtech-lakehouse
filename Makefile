.PHONY: preflight namespaces install uninstall validate validate-1 validate-2 validate-3 port-forward port-forward-stop cdc-code cdc-batch
preflight:
	kubectl config current-context
	kubectl get nodes -o wide
	kubectl get storageclass
namespaces:
	kubectl apply -k gitops/base/namespaces
validate-1:
	bash scripts/validate/phase1.sh
port-forward:
	scripts/port-forward.sh start
port-forward-stop:
	scripts/port-forward.sh stop
cdc-code:
	kubectl -n source create configmap cdc-generator-code --from-file=src/cdc-generator/generator.py --dry-run=client -o yaml | kubectl apply -f -
cdc-batch: cdc-code
	kubectl -n source delete job cdc-generator-batch --ignore-not-found
	sed 's/cdc-generator-seed/cdc-generator-batch/; s/value: ""/value: "--batch --size 500"/' gitops/apps/postgres-source/generator-job.yaml | kubectl apply -f -
install:
	scripts/install.sh all
uninstall:
	scripts/uninstall.sh --yes
validate-2:
	bash scripts/validate/phase2.sh
validate-3:
	bash scripts/validate/phase3.sh
validate: validate-1 validate-2 validate-3
