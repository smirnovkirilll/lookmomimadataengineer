export PWD := $(CURDIR)
# local entry points; ci calls the scripts in .github/scripts directly.
# Everything about the site lives in env files outside the repo: one common to
# all public sites, one of the site, named after its repo directory. So this
# file is the same in the repo of every site built this way
ENV_DIR ?= $(HOME)/.config/public_sites
SITE_NAME ?= $(notdir $(CURDIR))
ENV_FILES := $(ENV_DIR)/common.env $(ENV_DIR)/$(SITE_NAME).env

$(foreach f,$(ENV_FILES),$(if $(wildcard $(f)),,$(error $(f) not found)))

# sourced by the shell, not included by make: make would keep quotes as part
# of a value and expand any $ in it. Common first: the site's file overrides it
load = set -a && $(foreach f,$(ENV_FILES),. "$(f)" &&) set +a

# the build lands where pages puts it: under the host's root, on the site's
# subpath
out = /tmp/$${PAGES_HOST:?}/$${PAGES_PATH:?}

.PHONY: build serve upload rollback

build:
	$(load) && .github/scripts/build.sh "$(out)"

# the site as pages serves it. Local data is added here only: the build
# leaves it out, in production it comes from object storage
serve: build
	$(load) \
	&& { [ ! -d "$${LOCAL_DATA_DIR:?}" ] || { mkdir -p "$(out)/data" && cp -R "$$LOCAL_DATA_DIR/." "$(out)/data/"; }; } \
	&& echo "http://localhost:$${SERVE_PORT:?}/$$PAGES_PATH/" \
	&& python3 -m http.server "$$SERVE_PORT" -d "/tmp/$$PAGES_HOST"

upload:
	$(if $(FILE),,$(error usage: make upload FILE=path/to/file.json))
	$(load) && .github/scripts/upload_data.sh "$(FILE)"

rollback:
	$(if $(DAY),,$(error usage: make rollback DAY=yyyy_mm_dd))
	$(load) && .github/scripts/upload_data.sh --rollback $(DAY)
